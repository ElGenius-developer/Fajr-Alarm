import Foundation

/// UserDefaults-backed record of every AlarmKit alarm we registered.
/// AlarmKit forgets fired one-shot alarms, so this is the only memory of what
/// belongs to which occurrence. Mutations are synchronous and run on the main
/// actor, so none interleaves with another.
enum AlarmRecordStore {
  static let legacyCascadeIdsKey = "fajr_alarm_cascade_ids"
  private static let recordsKey = "fajr_alarm_cascade_records"
  private static let globalGenerationKey = "fajr_alarm_cascade_generation"
  private static let occurrenceGenerationsKey = "fajr_alarm_occurrence_generations"

  static func loadRecords() -> [FajrAlarmRecord] {
    let raw = UserDefaults.standard.array(forKey: recordsKey) as? [[String: Any]] ?? []
    return raw.compactMap(FajrAlarmRecord.init(dictionary:))
  }

  static func saveRecords(_ records: [FajrAlarmRecord]) {
    UserDefaults.standard.set(records.map(\.dictionary), forKey: recordsKey)
  }

  /// Reloads first: a re-arm intent may have saved a record during an await.
  static func append(_ record: FajrAlarmRecord) {
    saveRecords(loadRecords() + [record])
  }

  static func remove(ids: Set<UUID>) {
    saveRecords(loadRecords().filter { !ids.contains($0.id) })
  }

  static func clearRecords() {
    UserDefaults.standard.removeObject(forKey: recordsKey)
    UserDefaults.standard.removeObject(forKey: occurrenceGenerationsKey)
  }

  /// Bumped by a full reset: any schedule still in flight must undo itself.
  static var globalGeneration: Int {
    UserDefaults.standard.integer(forKey: globalGenerationKey)
  }

  static func bumpGlobalGeneration() {
    UserDefaults.standard.set(globalGeneration + 1, forKey: globalGenerationKey)
  }

  /// Bumped when one occurrence ends, so only that occurrence's in-flight
  /// re-arm undoes itself and other prayers' re-arms survive.
  static func generation(of occurrence: AlarmOccurrenceKey) -> Int {
    occurrenceGenerations()[occurrence.storageKey] ?? 0
  }

  static func bumpGeneration(of occurrences: Set<AlarmOccurrenceKey>) {
    var generations = occurrenceGenerations()
    for occurrence in occurrences {
      generations[occurrence.storageKey, default: 0] += 1
    }
    UserDefaults.standard.set(
      FajrCascadePolicy.liveGenerations(generations, now: Date()),
      forKey: occurrenceGenerationsKey
    )
  }

  private static func occurrenceGenerations() -> [String: Int] {
    UserDefaults.standard.dictionary(forKey: occurrenceGenerationsKey) as? [String: Int] ?? [:]
  }
}
