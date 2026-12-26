# Fajr-Alarm

An open-source, serverless, **Local-First / BYOK** Flutter alarm app for the prayer times. It is built first to get you up for Fajr, and adds an optional alarm for each of Dhuhr, Asr, Maghrib, Isha and Jumu'ah. The Fajr alarm requires **Proof-of-Action**: a live standing photo of your feet on a prayer rug, verified with your own Google Gemini API key, with offline barcode and standing math fallbacks. The other alarms have a strictness level you choose.

> **Target Platforms (`v1.1`):** Android 10+ (`minSdk 29`, `targetSdk 35`) and iOS 26+ (`AlarmKit`). `iOS 15–25` is not supported.

---

## Screenshots

### Onboarding Flow (Arabic Dark & English Light)

| Location Setup | Permissions Gate | BYOK Gemini Key & Consent | Bathroom Barcode |
| :---: | :---: | :---: | :---: |
| ![Onboarding Location Dark AR](docs/screenshots/01-onboarding-location-dark-ar.png) | ![Onboarding Permissions Dark AR](docs/screenshots/02-onboarding-permissions-dark-ar.png) | ![Onboarding Privacy Key Light EN](docs/screenshots/03-onboarding-privacy-key-light-en.png) | ![Onboarding Barcode Dark AR](docs/screenshots/04-onboarding-barcode-dark-ar.png) |

### Core Screens (Home, Relentless Alarm, Proof-of-Action & Settings)

| Home Screen (AR Dark) | Home Screen (EN Light) | Alarm Settings (AR Dark) | Alarm Ringing (AR Dark) |
| :---: | :---: | :---: | :---: |
| ![Home Dark AR](docs/screenshots/05-home-dark-ar.png) | ![Home Light EN](docs/screenshots/06-home-light-en.png) | ![Alarm Settings Dark AR](docs/screenshots/13-alarm-settings-dark-ar.png) | ![Alarm Ringing Dark AR](docs/screenshots/07-alarm-ringing-dark-ar.png) |

### Challenges & Statistics

| Rug Photo (AR Dark) | Rug Photo (EN Light) | Standing Math (AR Dark) | Settings & Streak (AR Dark) | Settings & Streak (EN Light) |
| :---: | :---: | :---: | :---: | :---: |
| ![Challenge Camera Dark AR](docs/screenshots/08-challenge-camera-dark-ar.png) | ![Challenge Camera Light EN](docs/screenshots/09-challenge-camera-light-en.png) | ![Standing Math Dark AR](docs/screenshots/10-challenge-math-dark-ar.png) | ![Settings and Streak Dark AR](docs/screenshots/11-settings-and-streak-dark-ar.png) | ![Settings and Streak Light EN](docs/screenshots/12-settings-and-streak-light-en.png) |

---

## Interactive Architecture Map (Floorplan)

Explore the entire codebase visually — all 142 source & test files, 12 modules, 2 end-to-end flows, and a 5-stop guided onboarding tour:

- **Standalone Interactive Map (Offline HTML):** Open [`docs/architecture-map.html`](docs/architecture-map.html) in any browser (download/clone and open locally).
- **Live Floorplan Server (with Ask bar):**
  ```bash
  node floorplan/serve.mjs
  ```

```mermaid
flowchart TB
    subgraph Flutter["Flutter Client (Feature-Based Clean Architecture)"]
        Core["Core Infrastructure<br/>get_it · go_router · Failure · l10n (ar/en)"]
        Onboarding["Onboarding<br/>Permissions · BYOK Key · Barcode"]
        Schedule["Prayer Schedule<br/>30-Day Adhan · Six Alarms · 7-Day Scheduling"]
        Alarm["Alarm Ringing<br/>Strictness Levels · Merged Alarms"]
        Challenge["Challenge Verification<br/>Rug Photo · Barcode · Math · Light Check"]
        Settings["Settings & Streak<br/>Streak · Statistics · Vacation · Dry-Run"]
    end

    subgraph Native["Native OS Alarm Engines"]
        Android["Android Engine (Kotlin)<br/>setAlarmClock · ForegroundService · DirectBoot"]
        iOS["iOS 26+ Engine (Swift)<br/>AlarmKit Relentless Cascade"]
    end

    subgraph Storage["Storage & External APIs"]
        Hive["Hive CE & SecureStorage<br/>Schedule Cache · BYOK Gemini Key"]
        DirectBoot["Android deviceProtectedStorage<br/>LOCKED_BOOT_COMPLETED State"]
        Gemini["Gemini Vision API<br/>generativelanguage.googleapis.com"]
    end

    Onboarding --> Hive
    Schedule --> Hive
    Settings --> Hive
    Alarm -->|MethodChannel| Android
    Alarm -->|MethodChannel| iOS
    Android --> DirectBoot
    Challenge -->|RAM-only Photo <500ms| Gemini
    Alarm --> Challenge
    Challenge --> Settings
```

---

## Key Features & Engineering Guarantees

- **Six Prayer Alarms:** Fajr, Dhuhr, Asr, Maghrib, Isha and Jumu'ah. Each can be turned on or off and set relative to the adhan (5 to 60 minutes before or after, or at it) or to a fixed time. When the Jumu'ah alarm is on, the Dhuhr alarm does not ring on Friday.
- **Strictness per Alarm:** Fajr is always strict. The other alarms can be strict, medium or light.

  | | Strict | Medium | Light |
  |---|---|---|---|
  | **Ends with** | The challenge or emergency override | The challenge, or the end of the third ring | A stop button |
  | **Snooze (5 min)** | Once | Twice | No limit |
  | **If ignored** | Rings every minute until the challenge is done (iPhone: for the first 15 minutes) | At most 3 rings, then recorded as missed | Falls silent after 5 minutes (Android) |
  | **Volume enforcement and screen pinning (Android)** | Yes | No | No |

- **Challenge per Alarm:** Strict and medium alarms use the rug photo, the barcode or math. Fajr uses the photo (default) or the barcode. Light alarms have no challenge.
- **Proof-of-Action Verification:**
  - **Photo:** A live standing photo of your feet on a prayer rug, verified with your Gemini API key (`generativelanguage.googleapis.com`) and gated by a `sensors_plus` tilt check.
  - **Barcode:** Scan a registered bathroom product (`camera` with ZXing on Android, Apple Vision on iOS).
  - **Standing math:** Three addition or subtraction questions on two-digit numbers, answered while standing. It is also the last offline fallback when no barcode is registered or the camera fails.
- **Light Check During Snooze:** To end a snoozed alarm early, an offline camera check that you are in a lit place is enough. A single lamp or screen does not pass.
- **Merged Alarms:** An alarm that falls due while another is ringing or snoozed joins it, and one challenge ends both.
- **Statistics & Vacation Mode:** Fajr keeps its streak, completion rate and average time to wake. Other strict and medium alarms show how many were completed in the last 30 days. Vacation Mode pauses every alarm for a set number of days.
- **Relentless Alarm Engines:**
  - **Android:** `USE_EXACT_ALARM` + `setAlarmClock()`, `FullScreenIntent`, `ForegroundService` (`mediaPlayback`), `LOCKED_BOOT_COMPLETED` via `DirectBootReceiver`, `AudioManager.STREAM_ALARM` volume enforcement + `onKeyDown` hardware-button interception, and `startLockTask()`.
  - **iOS 26+:** Native Swift channel driving `AlarmKit` (`Relentless AlarmKit Cascade` + `LiveActivityIntent`).
- **Privacy & Zero Secrets:**
  - Serverless and local-first: no developer backend and no telemetry.
  - The Gemini API key is stored only in `FlutterSecureStorage`.
  - Captured verification photos stay in RAM and are purged immediately (`< 500ms`).
- **Bilingual & RTL-First:** Full Arabic (`ar`) and English (`en`) localization via `.arb` files (`AppLocalizations`) with RTL-safe widgets.

### Limits to Know

- Alarms are scheduled 7 days ahead. The schedule renews when you open the app or complete an alarm, so open it at least once a week.
- On iPhone, iOS 26 or later is required. The system decides how long each ring lasts. Two overlapping alarms merge once the app is open; while it is closed they can ring one after the other.
- The photo challenge needs your own Gemini API key and an internet connection. On Google's free tier, photos you send may be used to improve Google products and may be reviewed by people. The app asks for your consent before saving the key.

---

## Architecture

The codebase follows **Feature-Based Clean Architecture** with strict layer boundaries:

```text
lib/
├── core/                         # DI (get_it), theme, go_router, Failure union, l10n, monotonic clock
└── features/
    └── <feature>/
        ├── domain/
        │   ├── entities/         # Immutable pure Dart entities (zero Flutter/storage/network imports)
        │   ├── repositories/     # Abstract repository contracts
        │   └── usecases/         # Single-responsibility use cases returning Either<Failure, T>
        ├── data/
        │   ├── datasources/      # Hive CE, FlutterSecureStorage, Dio, Sensors, Platform Channels
        │   ├── models/           # Freezed / json_serializable DTOs mapped to domain entities
        │   └── repositories/     # Repository implementations & caching coordination
        └── presentation/
            ├── bloc/ | cubit/    # flutter_bloc state machines & immutable Freezed states
            ├── pages/            # Route screens
            └── widgets/          # Reusable const UI components
```

### Feature Modules

| Module | Responsibility | Key Entry Points |
|---|---|---|
| **Core** | DI (`get_it`), `Failure` union, `go_router`, theme, `ar`/`en` l10n | [`injection.dart`](lib/core/di/injection.dart), [`app_router.dart`](lib/core/router/app_router.dart) |
| **Onboarding** | Permissions gate, location, BYOK Gemini key + consent, barcode setup | [`onboarding_cubit.dart`](lib/features/onboarding/presentation/bloc/onboarding_cubit.dart) |
| **Prayer Schedule** | 30-day offline `adhan` prayer times, Hive cache, six prayer alarms, 7-day scheduling, pre-Fajr lock window | [`prayer_schedule_cubit.dart`](lib/features/prayer_schedule/presentation/bloc/prayer_schedule_cubit.dart) |
| **Alarm Ringing** | Alarm state machine, strictness levels, merged alarms, snooze/complete/emergency override | [`alarm_ringing_bloc.dart`](lib/features/alarm_ringing/presentation/bloc/alarm_ringing_bloc.dart) |
| **Challenge Verification** | Gemini Vision rug photo, tilt sensor, offline barcode/math challenges, light check | [`challenge_cubit.dart`](lib/features/challenge_verification/presentation/cubit/challenge_cubit.dart) |
| **Settings & Streak** | Preferences, Fajr streak, statistics of other prayers, vacation mode, emergency quota, dry-run | [`settings_cubit.dart`](lib/features/settings_and_streak/presentation/cubit/settings_cubit.dart) |
| **Native Android** | Exact alarms, `ForegroundService`, `DirectBootReceiver`, `AlarmStorage` | [`AlarmForegroundService.kt`](android/app/src/main/kotlin/com/elgenius/fajralarm/fajr_alarm/AlarmForegroundService.kt) |
| **Native iOS 26+** | `AlarmKit` Relentless Cascade & `LiveActivityIntent` bridge | [`AlarmKitManager.swift`](ios/Runner/AlarmKitManager.swift) |

---

## Developer Onboarding & Quick Start

### Prerequisites

- **Flutter / Dart SDK:** Dart `^3.13.4` (see [`pubspec.yaml`](pubspec.yaml))
- **Tooling (for codebase navigation & scripts):** `python3`, `node`, `jq`, and optionally `graphify`

### 1. Install Dependencies & Run Codegen

```bash
flutter pub get
flutter gen-l10n
dart run build_runner build --delete-conflicting-outputs
```

### 2. Run Static Analysis & Tests

```bash
# Formatting & static analysis (zero warnings/infos required)
dart format --set-exit-if-changed .
dart analyze --fatal-infos

# Run unit, BLoC, and widget tests with coverage
flutter test --coverage
```

### 3. Navigate the Codebase Fast (Search Ladder)

Before grepping across the repo, walk this ladder in order:

1. **Conceptual Map:** Read [`docs/TOPIC_INDEX.md`](docs/TOPIC_INDEX.md) to jump straight to domain entry points.
2. **Exact Symbol Lookup:** Query the generated symbol index:
   ```bash
   jq '.AlarmRingingBloc' docs/SYMBOLS.json
   ```
3. **References & Definitions:** Use the Dart Language Server (`flutter_dart-mcp-server` / IDE LSP).
4. **Structural Graph:** Query `graphify` (e.g. `graphify affected "PrayerScheduleRepository" --depth 2` or `graphify explain "AlarmKitManager.swift"`).
5. **Visual Map:** Open [`docs/architecture-map.html`](docs/architecture-map.html) for the interactive Floorplan.

---

## Documentation & Governance

- **Canonical Spec:** [`docs/SRS-Fajr-alarm.md`](docs/SRS-Fajr-alarm.md)
- **Project Constitution:** [`.claude/CONSTITUTION.md`](.claude/CONSTITUTION.md)
- **AI Agent Guidelines:** [`CLAUDE.md`](CLAUDE.md) · [`AGENTS.md`](AGENTS.md)
- **Domain & Issue Docs:** [`docs/agents/domain.md`](docs/agents/domain.md) · [`docs/agents/issue-tracker.md`](docs/agents/issue-tracker.md)
- **Topic Index:** [`docs/TOPIC_INDEX.md`](docs/TOPIC_INDEX.md)

---

## Contributing

1. **Branch & PR Only:** Never push directly to `main` (enforced by `.claude/hooks/block-push-to-main.sh`).
2. **Test-Driven Development:** Maintain **80%+** test coverage across domain, BLoC/Cubit, and repository layers.
3. **Localization:** Never hardcode user-visible strings; add all copy to both `ar` and `en` `.arb` files and verify RTL layout.
4. **Commit Format:** Use conventional commits (`feat:`, `fix:`, `refactor:`, `docs:`, `test:`, `chore:`).

---

## License

Licensed under the [MIT License](LICENSE).
