import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/alarm_occurrence.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/completion_method.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/repositories/alarm_outcome_recorder.dart';

/// Local calendar days of non-Fajr history that are kept, today included.
const int prayerHistoryDays = 30;

DateTime prayerHistoryStart(DateTime now) {
  final today = localCalendarDay(now);
  return DateTime(today.year, today.month, today.day - (prayerHistoryDays - 1));
}

/// One scheduled or finished alarm of a non-Fajr prayer.
final class PrayerResult {
  const PrayerResult({
    required this.prayer,
    required this.scheduledAt,
    this.strictness,
    this.outcome,
    this.recordedAt,
    this.method,
  });

  final Prayer prayer;
  final DateTime scheduledAt;

  /// Null when the result arrived for an alarm that was never seen scheduled.
  final AlarmStrictness? strictness;

  /// Null while no result is known.
  final AlarmOutcome? outcome;
  final DateTime? recordedAt;

  /// Null unless completed by a known method.
  final CompletionMethod? method;

  bool get isPending => outcome == null;

  // Minute precision, because the platform may hand the time back truncated.
  // Not the calendar day: an Isha after midnight shares a day with the next one.
  String get key =>
      '${prayer.name}|'
      '${scheduledAt.millisecondsSinceEpoch ~/ Duration.millisecondsPerMinute}';

  bool isOlderThanHistory(DateTime now) =>
      localCalendarDay(scheduledAt).isBefore(prayerHistoryStart(now));

  /// A stronger result replaces a weaker one; repeats change nothing.
  PrayerResult withOutcome(
    AlarmOutcome next,
    DateTime at, {
    CompletionMethod? method,
  }) {
    final lightMiss =
        next == AlarmOutcome.missed && strictness == AlarmStrictness.light;
    final current = outcome;
    if (lightMiss || (current != null && _rank(next) <= _rank(current))) {
      return this;
    }
    return PrayerResult(
      prayer: prayer,
      scheduledAt: scheduledAt,
      strictness: strictness,
      outcome: next,
      recordedAt: at,
      method: method,
    );
  }

  static int _rank(AlarmOutcome outcome) => switch (outcome) {
    AlarmOutcome.missed => 0,
    AlarmOutcome.stopped => 1,
    AlarmOutcome.overridden => 2,
    AlarmOutcome.completed => 3,
  };

  @override
  bool operator ==(Object other) =>
      other is PrayerResult &&
      other.prayer == prayer &&
      other.scheduledAt == scheduledAt &&
      other.strictness == strictness &&
      other.outcome == outcome &&
      other.recordedAt == recordedAt &&
      other.method == method;

  @override
  int get hashCode =>
      Object.hash(prayer, scheduledAt, strictness, outcome, recordedAt, method);

  @override
  String toString() =>
      'PrayerResult($prayer, $scheduledAt, $strictness, $outcome, $method)';
}
