import Foundation

/// One AlarmKit alarm of a cascade. An occurrence is every record sharing
/// (prayer, cascadeStart).
struct FajrAlarmRecord: Equatable {
  let id: UUID
  let fireAt: Date
  let cascadeStart: Date
  let isDryRun: Bool
  let prayer: String
  let strictness: String

  init(
    id: UUID,
    fireAt: Date,
    cascadeStart: Date,
    isDryRun: Bool,
    prayer: String = PrayerNames.defaultPrayer,
    strictness: String = PrayerNames.defaultStrictness
  ) {
    self.id = id
    self.fireAt = fireAt
    self.cascadeStart = cascadeStart
    self.isDryRun = isDryRun
    self.prayer = prayer
    self.strictness = strictness
  }

  /// Records saved by v1.0 have no prayer/strictness keys: they are Fajr/strict.
  init?(dictionary: [String: Any]) {
    guard
      let rawId = dictionary["id"] as? String,
      let id = UUID(uuidString: rawId),
      let fireAt = dictionary["fireAt"] as? Double,
      let cascadeStart = dictionary["cascadeStart"] as? Double
    else {
      return nil
    }
    self.init(
      id: id,
      fireAt: Date(timeIntervalSince1970: fireAt),
      cascadeStart: Date(timeIntervalSince1970: cascadeStart),
      isDryRun: dictionary["isDryRun"] as? Bool ?? false,
      prayer: dictionary["prayer"] as? String ?? PrayerNames.defaultPrayer,
      strictness: dictionary["strictness"] as? String ?? PrayerNames.defaultStrictness
    )
  }

  var dictionary: [String: Any] {
    [
      "id": id.uuidString,
      "fireAt": fireAt.timeIntervalSince1970,
      "cascadeStart": cascadeStart.timeIntervalSince1970,
      "isDryRun": isDryRun,
      "prayer": prayer,
      "strictness": strictness,
    ]
  }

  var occurrence: AlarmOccurrenceKey {
    AlarmOccurrenceKey(prayer: prayer, cascadeStart: cascadeStart)
  }
}

struct AlarmOccurrenceKey: Hashable {
  let prayer: String
  let epochMillis: Int64

  init(prayer: String, cascadeStart: Date) {
    self.prayer = prayer
    self.epochMillis = Int64((cascadeStart.timeIntervalSince1970 * 1000).rounded())
  }

  init(prayer: String, epochMillis: Int64) {
    self.prayer = prayer
    self.epochMillis = epochMillis
  }

  var storageKey: String { "\(prayer)|\(epochMillis)" }
}
