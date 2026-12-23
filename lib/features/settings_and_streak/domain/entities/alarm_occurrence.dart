import 'package:fajr_alarm/features/settings_and_streak/domain/entities/completion_method.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'alarm_occurrence.freezed.dart';

const String fajrPrayerId = 'fajr';

enum OccurrenceStatus { pending, completed, overridden, missed }

/// One real alarm that was actually scheduled for a prayer on a calendar day.
@freezed
abstract class AlarmOccurrence with _$AlarmOccurrence {
  const AlarmOccurrence._();

  const factory AlarmOccurrence({
    required String prayerId,
    required DateTime scheduledAt,
    @Default(OccurrenceStatus.pending) OccurrenceStatus status,
    CompletionMethod? method,
  }) = _AlarmOccurrence;

  /// At most one occurrence exists per prayer per local calendar day.
  String get key {
    final local = scheduledAt.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '$prayerId|${local.year}-$month-$day';
  }

  bool get isPending => status == OccurrenceStatus.pending;
}

/// Midnight of [moment]'s local calendar day; compares days without 24h maths.
DateTime localCalendarDay(DateTime moment) {
  final local = moment.toLocal();
  return DateTime(local.year, local.month, local.day);
}
