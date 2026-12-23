import Foundation

#if canImport(AlarmKit)
import AlarmKit
import AppIntents
import SwiftUI

/// Thin wrapper over `AlarmManager`; holds no decisions.
@available(iOS 26.0, *)
enum AlarmKitScheduler {
  static func isArabicPreferredLanguage() -> Bool {
    Locale.preferredLanguages.first?.hasPrefix("ar") == true
  }

  private static func challengeButtonTitle() -> String {
    isArabicPreferredLanguage() ? "بدء التحدي" : "Open Challenge"
  }

  private static func snoozeButtonTitle() -> String {
    isArabicPreferredLanguage() ? "غفوة" : "Snooze"
  }

  private static func stopButtonTitle() -> String {
    isArabicPreferredLanguage() ? "إيقاف" : "Stop"
  }

  static func schedule(_ record: FajrAlarmRecord) async throws {
    let title = LocalizedStringResource(
      stringLiteral: PrayerNames.alarmTitle(
        prayer: record.prayer,
        isDryRun: record.isDryRun,
        arabic: isArabicPreferredLanguage()
      )
    )
    let isLight = record.strictness == "light"
    let challengeButton = AlarmButton(
      text: LocalizedStringResource(
        stringLiteral: isLight ? snoozeButtonTitle() : challengeButtonTitle()),
      textColor: .white,
      systemImageName: isLight ? "zzz" : "camera.viewfinder"
    )
    let secondary: any LiveActivityIntent =
      isLight
      ? SnoozeRingIntent(prayer: record.prayer, cascadeStart: record.cascadeStart)
      : OpenFajrChallengeIntent(
        prayer: record.prayer,
        strictness: record.strictness,
        cascadeStart: record.cascadeStart
      )
    let alert: AlarmPresentation.Alert
    if #available(iOS 26.1, *) {
      alert = AlarmPresentation.Alert(
        title: title,
        secondaryButton: challengeButton,
        secondaryButtonBehavior: .custom
      )
    } else {
      alert = AlarmPresentation.Alert(
        title: title,
        stopButton: AlarmButton(
          text: LocalizedStringResource(stringLiteral: stopButtonTitle()),
          textColor: .white,
          systemImageName: "stop.circle"
        ),
        secondaryButton: challengeButton,
        secondaryButtonBehavior: .custom
      )
    }
    let metadata = FajrAlarmMetadata(
      prayer: record.prayer,
      strictness: record.strictness,
      cascadeStart: record.cascadeStart.timeIntervalSince1970
    )
    let config = AlarmManager.AlarmConfiguration(
      schedule: .fixed(record.fireAt),
      attributes: AlarmAttributes<FajrAlarmMetadata>(
        presentation: AlarmPresentation(alert: alert),
        metadata: metadata,
        tintColor: .green
      ),
      stopIntent: RearmFajrAlarmIntent(
        prayer: record.prayer,
        strictness: record.strictness,
        cascadeStart: record.cascadeStart
      ),
      secondaryIntent: secondary
    )
    _ = try await AlarmManager.shared.schedule(id: record.id, configuration: config)
  }

  static func cancel(ids: [UUID]) {
    for id in ids {
      try? AlarmManager.shared.stop(id: id)
      try? AlarmManager.shared.cancel(id: id)
    }
  }

  /// Alarms scheduled before records existed carry no start time to judge them by.
  static func cancelLegacyCascade() {
    let legacy = UserDefaults.standard.stringArray(forKey: AlarmRecordStore.legacyCascadeIdsKey) ?? []
    cancel(ids: legacy.compactMap(UUID.init(uuidString:)))
    UserDefaults.standard.removeObject(forKey: AlarmRecordStore.legacyCascadeIdsKey)
  }

  static func isMaximumLimitReached(_ error: Error) -> Bool {
    if let alarmError = error as? AlarmManager.AlarmError, case .maximumLimitReached = alarmError {
      return true
    }
    return false
  }
}
#endif
