import 'dart:async';

import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/load_prayer_alarms_board_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/plan_alarm_occurrences_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/preview_prayer_alarms_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/update_prayer_alarm_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/bloc/prayer_alarms_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Holds the six alarms and saves edits to them.
///
/// Every save re-syncs the platform alarms, so quick successive edits are
/// gathered for [saveDelay] and saved once. [flush] saves at once; closing the
/// cubit flushes too, so no edit is dropped.
class PrayerAlarmsCubit extends Cubit<PrayerAlarmsState> {
  PrayerAlarmsCubit({
    required this._loadBoard,
    required this._updateAlarm,
    DateTime Function()? now,
    this.saveDelay = const Duration(milliseconds: 700),
    this._preview = const PreviewPrayerAlarmsUseCase(),
  }) : _now = now ?? DateTime.now,
       super(const PrayerAlarmsState());

  final LoadPrayerAlarmsBoardUseCase _loadBoard;
  final UpdatePrayerAlarmUseCase _updateAlarm;
  final DateTime Function() _now;
  final Duration saveDelay;
  final PreviewPrayerAlarmsUseCase _preview;

  Timer? _timer;
  Future<void> _saving = Future<void>.value();

  Future<void> load() async {
    await flush();
    if (isClosed) return;
    emit(state.copyWith(loadFailure: () => null));
    final result = await _loadBoard(now: _now());
    if (isClosed) return;
    result.fold(
      (Failure failure) => emit(state.copyWith(loadFailure: () => failure)),
      (PrayerAlarmsBoard board) => emit(
        state.copyWith(board: board, actionFailure: () => board.warning),
      ),
    );
  }

  /// Shows [alarm] at once and saves it after [saveDelay] without edits.
  /// A Fajr edit inside the Pre-Fajr Lock Window is refused.
  void edit(PrayerAlarm alarm) {
    final board = state.board;
    if (board == null || isClosed) return;
    if (alarm.prayer == Prayer.fajr && board.isFajrLocked) {
      report(
        const Failure.lockWindow(message: 'Fajr is locked before its alarm.'),
      );
      return;
    }
    emit(
      state.copyWith(
        pending: <Prayer, PrayerAlarm>{...state.pending, alarm.prayer: alarm},
        actionFailure: () => null,
      ),
    );
    _timer?.cancel();
    _timer = Timer(saveDelay, () => unawaited(flush()));
  }

  void report(Failure failure) {
    if (!isClosed) emit(state.copyWith(actionFailure: () => failure));
  }

  AlarmPreview previewOf(Prayer prayer) {
    final board = state.board;
    if (board == null) return const AlarmPreview();
    return _preview(
      alarm: state.alarmOf(prayer),
      alarms: state.alarms,
      schedules: board.schedules,
      now: _now(),
    );
  }

  PlannedAlarmOccurrence? get nextAlarm {
    final board = state.board;
    if (board == null) return null;
    return _preview.next(
      alarms: state.alarms,
      schedules: board.schedules,
      now: _now(),
      vacation: board.vacation,
    );
  }

  /// Enabled alarms ringing too close to [prayer]'s; none while it is off.
  List<Prayer> closeTo(Prayer prayer) {
    final board = state.board;
    if (board == null) return const <Prayer>[];
    return _preview.closeTo(
      prayer: prayer,
      alarms: state.alarms,
      schedules: board.schedules,
      now: _now(),
    );
  }

  Future<void> setEnabled(Prayer prayer, {required bool isEnabled}) {
    if (state.board == null) return Future<void>.value();
    edit(state.alarmOf(prayer).withEnabled(isEnabled: isEnabled));
    return flush();
  }

  /// Saves every pending edit now.
  Future<void> flush() {
    _timer?.cancel();
    return _saving = _saving.then((_) => _savePending());
  }

  void clearFailure() {
    if (!isClosed) emit(state.copyWith(actionFailure: () => null));
  }

  Future<void> _savePending() async {
    for (final PrayerAlarm alarm in List<PrayerAlarm>.of(
      state.pending.values,
    )) {
      final bool isUnchanged = state.board?.alarms.contains(alarm) ?? false;
      Failure? failure;
      PrayerAlarmsBoard? board;
      if (!isUnchanged) {
        final saved = await _updateAlarm(alarm: alarm, now: _now());
        failure = saved.getLeft().toNullable();
        board = (await _loadBoard(now: _now(), sync: false)).toNullable();
      }
      if (isClosed) continue;
      emit(
        state.copyWith(
          board: board,
          pending: <Prayer, PrayerAlarm>{
            for (final MapEntry<Prayer, PrayerAlarm> e in state.pending.entries)
              if (!identical(e.value, alarm)) e.key: e.value,
          },
          actionFailure: failure == null ? null : () => failure,
        ),
      );
    }
  }

  @override
  Future<void> close() async {
    _timer?.cancel();
    if (state.pending.isNotEmpty) await flush();
    return super.close();
  }
}
