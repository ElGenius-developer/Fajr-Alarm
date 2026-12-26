import 'dart:async';

import 'package:fajr_alarm/core/di/injection.dart';
import 'package:fajr_alarm/core/l10n/generated/app_localizations.dart';
import 'package:fajr_alarm/core/router/alarm_merger.dart';
import 'package:fajr_alarm/core/router/app_router.dart';
import 'package:fajr_alarm/core/router/light_check_alarm_inbox.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/active_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_status.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_trigger.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/due_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/strictness_rules.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/active_alarm_repository.dart';
import 'package:fajr_alarm/features/alarm_ringing/presentation/bloc/alarm_ringing_bloc.dart';
import 'package:fajr_alarm/features/alarm_ringing/presentation/bloc/alarm_ringing_event.dart';
import 'package:fajr_alarm/features/alarm_ringing/presentation/bloc/alarm_ringing_state.dart';
import 'package:fajr_alarm/features/alarm_ringing/presentation/deferred_alarm_triggers.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/challenge_mode.dart';
import 'package:fajr_alarm/features/challenge_verification/presentation/cubit/light_check_cubit.dart';
import 'package:fajr_alarm/features/challenge_verification/presentation/widgets/light_check_view.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/entities/completion_method.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

CompletionMethod completionMethodOf(ChallengeMode mode) => switch (mode) {
  ChallengeMode.photoVision => CompletionMethod.photo,
  ChallengeMode.bathroomBarcode => CompletionMethod.barcode,
  ChallengeMode.standingMath => CompletionMethod.math,
};

/// The home card's "start the challenge": a Light Check while the alarm is
/// snoozed, the full challenge once it rings.
void startChallengeFromHome(
  AlarmNavigator navigator,
  ActiveOccurrence active, {
  DateTime Function() now = DateTime.now,
}) {
  // The card is refreshed by polling, so its snooze may already be over.
  final bool isSnoozed =
      active.state == ActiveAlarmState.snoozed &&
      (active.nextRingAt?.isAfter(now()) ?? true);
  final String challenge = challengeLocation(active);
  if (!isSnoozed || !active.strictness.hasChallenge) {
    navigator.go?.call(challenge);
    return;
  }
  navigator.push?.call(
    Uri.parse(challenge).replace(path: AppRoutes.lightCheck).toString(),
  );
}

/// The Light Check of one snoozed occurrence, described by [location].
class EarlyChallenge extends StatefulWidget {
  const EarlyChallenge({super.key, required this.location, this.ringingScreen});

  final Uri location;

  /// The bloc of the ringing screen underneath, when opened from there.
  final AlarmRingingBloc? ringingScreen;

  @override
  State<EarlyChallenge> createState() => _EarlyChallengeState();
}

class _EarlyChallengeState extends State<EarlyChallenge> {
  late AlarmTrigger _alarm = alarmOfLocation(widget.location);
  late final LightCheckCubit _cubit = sl<LightCheckCubit>();
  late GoRouter _router;
  final List<AlarmTrigger> _held = <AlarmTrigger>[];
  StreamSubscription<ActiveOccurrence?>? _nativeState;
  StreamSubscription<AlarmRingingState>? _screenState;
  bool _passed = false;
  bool _ended = false;
  bool _handedOver = false;

  @override
  void initState() {
    super.initState();
    if (sl.isRegistered<LightCheckAlarmInbox>()) {
      sl<LightCheckAlarmInbox>().open(_alarm, _keep);
    }
    final DueOccurrence? checking = _alarm.occurrence;
    if (checking != null && !_alarm.isDryRun) {
      unawaited(alarmMerger?.claimLead(checking));
    }
    _watchForRinging();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _router = GoRouter.of(context);
  }

  void _keep(AlarmTrigger trigger) {
    _held.add(trigger);
    if (isSameAlarm(trigger, _alarm)) {
      unawaited(_heardOwnAlarm());
    } else if (_ended) {
      // Nothing left to do here, so another alarm need not wait for "Done".
      unawaited(_leaveEnded());
    } else if (!_passed && !_alarm.covers(trigger)) {
      unawaited(_takeIn(trigger));
    }
  }

  /// Native code also sends the trigger when members change, which is not a
  /// ring.
  Future<void> _heardOwnAlarm() async {
    final DueOccurrence? checking = _alarm.occurrence;
    final bool isSnoozed =
        checking != null &&
        !_alarm.isDryRun &&
        (await alarmMerger?.alarms.isSnoozed(checking) ?? false);
    if (mounted && !isSnoozed) _cubit.alarmStartedRinging();
  }

  /// An alarm arriving during the check merges into it, unless it outranks it.
  Future<void> _takeIn(AlarmTrigger trigger) async {
    final AlarmMerger? merger = alarmMerger;
    final DueOccurrence? checking = _alarm.occurrence;
    if (merger == null || checking == null) return;
    if (trigger.isDryRun || _alarm.isDryRun) return;
    await merger.inOrder(() async {
      if (!mounted || _passed) return;
      final AlarmTrigger group = await merger.merge(
        trigger,
        openChallenge: checking,
      );
      if (group.covers(trigger) && isSameAlarm(group, _alarm)) {
        _alarm = _alarm.withMerged(group.merged);
      }
    });
  }

  /// [widget.location] for [path], naming every alarm merged by now.
  String _locationAt(String path) => widget.location
      .replace(
        path: path,
        queryParameters: <String, String>{
          ...widget.location.queryParameters,
          ...Uri.parse('?${mergedQuery(_alarm.merged)}').queryParameters,
        },
      )
      .toString();

  void _watchForRinging() {
    final AlarmRingingBloc? screen = widget.ringingScreen;
    if (screen != null) {
      void follow(AlarmRingingState state) {
        if (state.entity.status == AlarmStatus.ringingRelentless) {
          _cubit.alarmStartedRinging();
        }
      }

      follow(screen.state);
      _screenState = screen.stream.listen(follow);
    }
    if (!sl.isRegistered<ActiveAlarmRepository>()) return;
    // A "ringing" snapshot read before the snooze took effect can arrive late,
    // so it only counts after "snoozed" was seen, here or on the home card that
    // opened this.
    bool wasSnoozed = screen == null;
    _nativeState = sl<ActiveAlarmRepository>().watch().listen((active) {
      if (active == null ||
          active.prayer != _alarm.prayer ||
          active.scheduledAt != _alarm.scheduledAt) {
        return;
      }
      if (active.state == ActiveAlarmState.snoozed) {
        wasSnoozed = true;
      } else if (active.state == ActiveAlarmState.ringing && wasSnoozed) {
        _cubit.alarmStartedRinging();
      }
    });
  }

  Future<void> _complete() async {
    setState(() => _passed = true);
    // Stops the screen underneath from ringing again while this ends.
    widget.ringingScreen?.add(const AlarmRingingEvent.challengeStarted());
    final int? startedAtMs = int.tryParse(
      widget.location.queryParameters['startedAt'] ?? '',
    );
    // In order, so an alarm still being merged is part of what ends.
    await inAlarmOrder(() async {
      _alarm = await finalizeChallengeCompletion(
        isDryRun: _alarm.isDryRun,
        startedAt: startedAtMs == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(startedAtMs),
        prayer: _alarm.prayer,
        scheduledAt: _alarm.scheduledAt,
        strictness: _alarm.strictness,
        merged: _alarm.merged,
        method: CompletionMethod.light,
      );
      if (!mounted) return;
      // A dry run stays, so its measured values can be read.
      if (_alarm.isDryRun) {
        setState(() => _ended = true);
      } else {
        await _leaveEnded();
      }
    });
  }

  Future<void> _leaveEnded() =>
      _handOver(() => locationAfterAlarm(ended: _alarm));

  Future<void> _openFullChallenge() => _handOver(() async {
    // The photo challenge opens the camera, so it must be free first.
    await _cubit.close();
    return _locationAt(AppRoutes.challenge);
  });

  /// Leaves for [destination]. Rings of this occurrence are dropped, since it
  /// is ended or being answered; other alarms stay queued.
  Future<void> _handOver(Future<String> Function() destination) async {
    final DeferredAlarmTriggers? deferred =
        sl.isRegistered<DeferredAlarmTriggers>()
        ? sl<DeferredAlarmTriggers>()
        : null;
    _takeOtherAlarms().forEach((trigger) => deferred?.add(trigger));
    final String location = await destination();
    if (!mounted || _handedOver) return;
    _handedOver = true;
    _closeInbox();
    _router.go(location);
    // Whatever arrived while the destination was being worked out.
    for (final AlarmTrigger trigger in _takeOtherAlarms()) {
      unawaited(showOrDeferAlarm(_router, trigger));
    }
  }

  List<AlarmTrigger> _takeOtherAlarms() {
    final List<AlarmTrigger> others = <AlarmTrigger>[
      for (final AlarmTrigger trigger in _held)
        if (!_alarm.covers(trigger)) trigger,
    ];
    _held.clear();
    return others;
  }

  void _closeInbox() {
    if (sl.isRegistered<LightCheckAlarmInbox>()) {
      sl<LightCheckAlarmInbox>().close();
    }
  }

  @override
  void dispose() {
    if (!_handedOver) _closeInbox();
    unawaited(_nativeState?.cancel());
    unawaited(_screenState?.cancel());
    unawaited(_cubit.close());
    if (!_handedOver && !_passed) {
      // Left unfinished: what arrived meanwhile is shown as it would have been.
      final GoRouter router = _router;
      final List<AlarmTrigger> held = List<AlarmTrigger>.of(_held);
      scheduleMicrotask(() {
        for (final AlarmTrigger trigger in held) {
          unawaited(showOrDeferAlarm(router, trigger));
        }
      });
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    return PopScope(
      canPop: !_passed,
      child: Scaffold(
        appBar: AppBar(automaticallyImplyLeading: !_passed),
        body: BlocProvider<LightCheckCubit>.value(
          value: _cubit,
          child: LightCheckView(
            showMeasurements: _alarm.isDryRun,
            onPassed: () => unawaited(_complete()),
            onFullChallenge: () => unawaited(_openFullChallenge()),
          ),
        ),
        bottomNavigationBar: _ended
            ? SafeArea(
                child: Padding(
                  padding: const EdgeInsetsDirectional.all(16),
                  child: FilledButton(
                    key: const Key('light_check_done_button'),
                    onPressed: () => unawaited(_leaveEnded()),
                    child: Text(l10n.commonDone),
                  ),
                ),
              )
            : null,
      ),
    );
  }
}
