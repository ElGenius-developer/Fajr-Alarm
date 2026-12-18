# Multi-alarm scheduling (6 prayers) on AlarmKit and Android

Research for issue #29. Question: how do we schedule up to 6 recurring prayer alarms at once (Fajr, Dhuhr, Asr, Maghrib, Isha, Jumu'ah on Fridays) on iOS 26+ AlarmKit and Android 10+ `setAlarmClock`, can AlarmKit express "medium" and "light" strictness, and what are the hard limits?

Legend: **[doc]** = stated in primary docs (linked), **[src]** = read from AOSP source, **[code]** = what this repo does today, **[inferred]** = my conclusion, not stated by the vendor, **[measure]** = must be tested on a device.

## Short answer

| Question | Answer |
|---|---|
| Can we schedule 6 prayers at once? | Yes on both. Each alarm needs its own identity: a UUID per alarm on AlarmKit, a distinct `requestCode` per prayer on Android. |
| Recurring? | Neither platform gives a daily repeat at a moving clock time. Prayer times shift every day, so schedule one-shot alarms for the next N days and top them up. |
| AlarmKit "light" (plain stop)? | Yes. The system always gives a Stop button. |
| AlarmKit "medium" (challenge required, no relentless re-ring)? | Not enforceable. AlarmKit cannot block Stop. "Required" can only be simulated by a short, capped re-ring that the challenge cancels. |
| Hard limits | AlarmKit: a limit exists (`maximumLimitReached`) but Apple publishes no number. Android: 500 pending alarms per app (AOSP default). |

## 1. iOS 26+ AlarmKit

### What the docs say
- `AlarmManager.schedule(id:configuration:)` takes a caller-chosen `UUID`; `cancel(id:)` deletes even a repeating alarm; `stop(id:)` on a repeating alarm reschedules it to the next occurrence, on a one-shot it deletes it. [doc: [schedule](https://developer.apple.com/documentation/alarmkit/alarmmanager/schedule(id:configuration:)), [stop](https://developer.apple.com/documentation/alarmkit/alarmmanager/stop(id:)), [cancel](https://developer.apple.com/documentation/alarmkit/alarmmanager/cancel(id:))]
- Two schedule kinds: `.fixed(Date)` (one-shot at an absolute time) and `.relative(time, repeats: .never | .weekly([Weekday]))` (clock time in the device time zone). There is no daily/monthly cadence other than weekly weekday lists. [doc: [Schedule](https://developer.apple.com/documentation/alarmkit/alarm/schedule-swift.enum), [Relative](https://developer.apple.com/documentation/alarmkit/alarm/schedule-swift.enum/relative), [Recurrence](https://developer.apple.com/documentation/alarmkit/alarm/schedule-swift.enum/relative/recurrence)]
- Alarms fire through silent mode and Focus. [doc: [WWDC25 session 230](https://developer.apple.com/videos/play/wwdc2025/230/)]
- Authorization is per app (`NSAlarmKitUsageDescription` required in Info.plist; without it nothing can be scheduled). [doc: [sample project](https://developer.apple.com/documentation/alarmkit/scheduling-an-alarm-with-alarmkit)]
- `AlarmManager.alarms` only returns alarms still in the daemon; a fired one-shot is deleted. To know what fired, keep your own store. [doc: [alarms](https://developer.apple.com/documentation/alarmkit/alarmmanager/alarms)]
- `AlarmError.maximumLimitReached`: "A maximum number of alarms is already scheduled." No number is given. [doc: [maximumLimitReached](https://developer.apple.com/documentation/alarmkit/alarmmanager/alarmerror/maximumlimitreached)]
- `secondaryIntent` runs only after first unlock. [doc: [AlarmConfiguration](https://developer.apple.com/documentation/alarmkit/alarmmanager/alarmconfiguration)]

### What this repo does today [code: `ios/Runner/AlarmKitManager.swift`]
- One Fajr "cascade" = 12 one-shot `.fixed` alarms (T0, T0+5m, then every 1m to T0+15m), each with its own `UUID`, tracked in `UserDefaults` (`FajrAlarmRecord`).
- `stopIntent` (`RearmFajrAlarmIntent`) re-arms a new alarm 60 s later; `secondaryIntent` (`OpenFajrChallengeIntent`) opens the challenge.
- `scheduleAlarm` takes one `scheduledAtEpochMillis` and one `isDryRun`; there is no prayer identity in the record, the channel call, or the replace policy (`recordsToReplace` filters only by `isDryRun` and "not started yet").

### Scheduling 6 prayers
- Use `.fixed` one-shots, one per prayer per day. A weekly `.relative` alarm cannot follow prayer times that move daily. [inferred from Recurrence docs]
- Jumu'ah: a separate prayer id that exists only on Fridays (and replaces Dhuhr that day, if that is the product rule). A weekly `.relative(.friday)` alarm would drift as the real time changes; use a fixed one-shot like the others.
- Add `prayerId` and `day` to `FajrAlarmRecord`. `recordsToReplace` must replace only records of the same prayer, otherwise rescheduling Dhuhr cancels Fajr.
- Rolling window: schedule today and the next 1-2 days, top up on every app launch and on every `onAlarmTriggered`. If the user never opens the app, alarms run out (no background wake is guaranteed). [inferred]
- Pass `prayerId` through `AlarmMetadata` or the App Intent parameters so `stopIntent`/`secondaryIntent` know which prayer's cascade to re-arm. `FajrAlarmMetadata` is empty today. [code]

### The count problem [measure]
The cascade uses 12 alarms per prayer. 6 prayers x 12 = 72 alarms for one day, 144-216 for a 2-3 day window. Apple publishes no limit, so:
1. Measure the real ceiling on a device (schedule until `maximumLimitReached`), and handle that error explicitly. Do not assume a number from forum posts.
2. Likely design: full cascade only for the next ringing prayer; for later prayers schedule just T0 (and the extra cascade alarms when the previous prayer is done). This keeps the live count small. [inferred]

### Strictness levels on AlarmKit
- **Light (plain stop)**: supported out of the box. "The system provides a stop button automatically." [doc: [Alert](https://developer.apple.com/documentation/alarmkit/alarmpresentation/alert-swift.struct)] Schedule one alarm, no `stopIntent` re-arm, no challenge button. The app only needs the authorization.
- **Medium (challenge required, no relentless re-ring)**: AlarmKit has no "cannot dismiss" mode. Stop always works, and `stopIntent` can only run code, not veto the stop. [doc: same Alert page; `stopButton` initializer is deprecated] So "required" can only mean "if you stop without completing the challenge, it rings again". Options:
  - M1: same re-arm mechanism as the relentless level, but capped (for example 2-3 follow-ups at T0+5m, +10m) and each follow-up is cancelled when the challenge completes. Fewer alarms, same enforcement style, just shorter. Recommended. [inferred]
  - M2: single alarm plus the secondary "Open Challenge" button; no re-ring. That is really "light with a shortcut", not enforcement. [inferred]
- **Relentless (today)**: the existing cascade + re-arm. Note AlarmKit cannot make it truly unstoppable either; Stop on a locked phone works, the re-arm is the only pressure. [code]
- On iOS 26.1+ the Alert initializer without `stopButton` is used; on 26.0 the deprecated one. Keep both branches. [code]

## 2. Android 10+ (`setAlarmClock`)

### What the docs say
- `setAlarmClock` fires in Doze, the system never adjusts its delivery time, and it is the most critical alarm class. [doc: [Alarms overview](https://developer.android.com/develop/background-work/services/alarms), [AlarmManager.setAlarmClock](https://developer.android.com/reference/android/app/AlarmManager#setAlarmClock(android.app.AlarmManager.AlarmClockInfo,%20android.app.PendingIntent))]
- Alarms are cleared on reboot; to survive it, register for `RECEIVE_BOOT_COMPLETED` and reschedule. [doc: [reboot section](https://developer.android.com/develop/background-work/services/alarms/schedule#boot)]
- `PendingIntent` identity: two intents that differ only in extras give the same `PendingIntent`. To keep several alive at once, change something `Intent.filterEquals` looks at (action, data URI, component, categories) or use a different `requestCode`. [doc: [PendingIntent](https://developer.android.com/reference/android/app/PendingIntent)]
- If the user revokes `SCHEDULE_EXACT_ALARM`, all `setAlarmClock` alarms are deleted; the system broadcasts `ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED` when granted again so the app can reschedule. [doc: [AlarmManager](https://developer.android.com/reference/android/app/AlarmManager)] (this repo declares `USE_EXACT_ALARM`, granted automatically; `SCHEDULE_EXACT_ALARM` only up to SDK 32.) [code: `AndroidManifest.xml`]
- `getNextAlarmClock()` and the system clock UI show only the next alarm. [doc: same AlarmManager page]

### Limit [src]
AOSP `AlarmManagerService`: `DEFAULT_MAX_ALARMS_PER_UID = 500`, and a device config cannot lower it. Six prayers x a few days (even with 12-step cascades) stays far below that. Source: [AlarmManagerService.java](https://android.googlesource.com/platform/frameworks/base/+/refs/heads/main/apex/jobscheduler/service/java/com/android/server/alarm/AlarmManagerService.java). OEM builds may differ [measure].

### What this repo does today [code]
| File | Current behaviour | Problem for 6 prayers |
|---|---|---|
| `AlarmReceiver.kt` | `REQUEST_CODE_ALARM = 1001`, `1002` show, `1003` snooze. `scheduleExactAlarm` uses `FLAG_UPDATE_CURRENT` | Scheduling Dhuhr with 1001 silently replaces Fajr. |
| `AlarmStorage.kt` | Single `scheduled_at` / `is_dry_run` key pair in `deviceProtectedStorage` | Stores one alarm; a second overwrites the first. |
| `DirectBootReceiver.kt` | On `LOCKED_BOOT_COMPLETED`/`BOOT_COMPLETED` reloads one alarm (+ one snooze) and re-registers it; deliberately does not start the foreground service from boot | Only restores one alarm. |
| `AlarmForegroundService.kt` | `mediaPlayback` FGS, one `NOTIFICATION_ID`, one `REQUEST_CODE_FULL_SCREEN = 4002` | Fine for non-overlapping prayers (hours apart) but the notification/full-screen intent do not say which prayer rang. |
| `MainActivity.kt` | `scheduleAlarm` -> `scheduleExactAlarm(time, isDryRun)` | No prayer parameter. |
| `alarm_platform_data_source.dart` | `scheduleAlarm({scheduledAt, isDryRun})`, `cancelAllAlarms`, `cancelNextFajrAlarm` | Channel API has no prayer id; names are Fajr-specific. |

### Recommended Android design [inferred]
- Request code per prayer: for example `base + prayer.index` (reserve a block such as 1100-1199 for triggers, and a separate block for snooze per prayer). Keep the `showIntent` code shared, it is only the clock-UI shortcut.
- Put the `prayerId` in the Intent extras (for the receiver) and in the request code (for identity). Extras alone do not separate PendingIntents. [doc: PendingIntent]
- `AlarmStorage`: store a map `prayerId -> {scheduledAt, isDryRun}` (one JSON string, or per-prayer keys) in `deviceProtectedStorage`. Same for snooze state per prayer.
- `DirectBootReceiver`: loop over all stored prayers. Past-due ones (the device was off at prayer time) should ring in ~1 s only if within a grace window, otherwise drop them; today a past-due single alarm always rings. Decide the window. [inferred]
- Add receivers for `ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED`, and consider `TIMEZONE_CHANGED`/`TIME_SET` and `MY_PACKAGE_REPLACED` to rebuild the window. These last three come from general Android knowledge and were not verified in this research. [measure]
- Rolling window as on iOS: after each ring, compute the next day's prayer times and schedule them; also on app launch.
- Strictness on Android is all app-side (full-screen activity, `startLockTask`, volume enforcement), so light/medium/relentless is just a flag passed in the intent. No platform blocker.

## 3. Hard limits summary

| | iOS AlarmKit | Android `setAlarmClock` |
|---|---|---|
| Max concurrent | Exists (`maximumLimitReached`), number not published [doc] -> measure | 500 per app [src] |
| Repeat | Weekly weekday list only [doc] | None (one-shot; reschedule yourself) |
| Survives reboot | Yes, system-owned [inferred: daemon store, not stated in the docs read] | No, reschedule from boot receiver [doc] |
| Can block dismiss | No, Stop always present [doc] | App-controlled |
| Per-app permission | `NSAlarmKitUsageDescription` + user authorization [doc] | `USE_EXACT_ALARM` (auto) [code/doc] |
| iOS version | 26.0+ (26.1 changes the Alert initializer) [code] | 10+ (minSdk 29) |
| Clock shows | system alarm UI | only the next alarm [doc] |

## 4. Open items to measure before implementation
1. AlarmKit alarm ceiling on a real device and the exact error path (iOS).
2. Whether a past-due AlarmKit `.fixed` date is rejected or fires immediately (the 12-alarm cascade implies this matters for late scheduling).
3. Does an AlarmKit alarm survive a reboot and a force-quit in practice (the docs read here do not say; the current app relies on it).
4. Android OEM behaviour with several `setAlarmClock` alarms and the battery-restricted app state.

## 5. Suggested ticket split (no code changed here)
1. Domain: `Prayer` enum + per-prayer schedule entity and use case (pure Dart).
2. Channel API: add `prayerId` to `scheduleAlarm`/cancel calls; keep `cancelAllAlarms`.
3. Android: per-prayer request codes, `AlarmStorage` map, `DirectBootReceiver` loop, per-prayer notification text.
4. iOS: `prayerId` in records and metadata, per-prayer replace policy, capped cascade, `maximumLimitReached` handling.
5. Strictness levels (light/medium/relentless) as a setting mapped to cascade length on iOS and to flags on Android.
