import Foundation

enum PrayerNames {
  static let defaultPrayer = "fajr"
  static let defaultStrictness = "strict"

  private static let arabic: [String: String] = [
    "fajr": "الفجر",
    "dhuhr": "الظهر",
    "asr": "العصر",
    "maghrib": "المغرب",
    "isha": "العشاء",
    "jumuah": "الجمعة",
  ]

  private static let english: [String: String] = [
    "fajr": "Fajr",
    "dhuhr": "Dhuhr",
    "asr": "Asr",
    "maghrib": "Maghrib",
    "isha": "Isha",
    "jumuah": "Jumuah",
  ]

  static let knownIds: Set<String> = Set(arabic.keys)
  static let knownStrictness: Set<String> = ["strict", "medium", "light"]

  static func isKnown(_ prayer: String) -> Bool {
    knownIds.contains(prayer)
  }

  static func displayName(_ prayer: String, arabic useArabic: Bool) -> String {
    let table = useArabic ? arabic : english
    return table[prayer] ?? table[defaultPrayer] ?? prayer
  }

  static func alarmTitle(prayer: String, isDryRun: Bool, arabic useArabic: Bool) -> String {
    let name = displayName(prayer, arabic: useArabic)
    if useArabic {
      return isDryRun ? "منبه \(name) التجريبي" : "منبه صلاة \(name)"
    }
    return isDryRun ? "\(name) Dry-Run Alarm" : "\(name) Prayer Alarm"
  }
}
