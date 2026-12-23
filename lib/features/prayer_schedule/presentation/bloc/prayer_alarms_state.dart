import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/load_prayer_alarms_board_usecase.dart';

/// Immutable UI state of the six alarms: the saved [board] plus the edits that
/// are not saved yet.
class PrayerAlarmsState {
  const PrayerAlarmsState({
    this.board,
    this.pending = const <Prayer, PrayerAlarm>{},
    this.loadFailure,
    this.actionFailure,
  });

  final PrayerAlarmsBoard? board;
  final Map<Prayer, PrayerAlarm> pending;
  final Failure? loadFailure;
  final Failure? actionFailure;

  /// The saved alarms with pending edits applied; empty before the first load.
  List<PrayerAlarm> get alarms => <PrayerAlarm>[
    for (final PrayerAlarm a in board?.alarms ?? const <PrayerAlarm>[])
      pending[a.prayer] ?? a,
  ];

  PrayerAlarm alarmOf(Prayer prayer) =>
      alarms.firstWhere((PrayerAlarm a) => a.prayer == prayer);

  PrayerAlarmsState copyWith({
    PrayerAlarmsBoard? board,
    Map<Prayer, PrayerAlarm>? pending,
    Failure? Function()? loadFailure,
    Failure? Function()? actionFailure,
  }) => PrayerAlarmsState(
    board: board ?? this.board,
    pending: pending ?? this.pending,
    loadFailure: loadFailure == null ? this.loadFailure : loadFailure(),
    actionFailure: actionFailure == null ? this.actionFailure : actionFailure(),
  );
}
