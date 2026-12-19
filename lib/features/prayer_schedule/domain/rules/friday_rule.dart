import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';

/// Whether the alarm of [prayer] should ring on [date].
///
/// Jumuah rings only on Fridays. Dhuhr stays silent on a Friday while Jumuah
/// is enabled, so the two never ring for the same prayer. Does not look at the
/// prayer's own enabled flag.
bool alarmRingsOn({
  required Prayer prayer,
  required DateTime date,
  required bool isJumuahEnabled,
}) {
  final bool isFriday = date.weekday == DateTime.friday;
  return switch (prayer) {
    Prayer.jumuah => isFriday,
    Prayer.dhuhr => !(isFriday && isJumuahEnabled),
    _ => true,
  };
}
