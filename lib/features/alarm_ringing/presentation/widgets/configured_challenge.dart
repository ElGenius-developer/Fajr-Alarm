import 'package:fajr_alarm/features/challenge_verification/presentation/cubit/challenge_cubit.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_challenge.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/repositories/prayer_alarm_repository.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Provides a [ChallengeCubit] already in the mode [prayer]'s alarm asks for,
/// so the camera only opens when it is needed.
class ConfiguredChallenge extends StatefulWidget {
  const ConfiguredChallenge({
    super.key,
    required this.createCubit,
    required this.prayer,
    required this.child,
    this.alarms,
  });

  final ChallengeCubit Function() createCubit;
  final Prayer prayer;
  final PrayerAlarmRepository? alarms;
  final Widget child;

  @override
  State<ConfiguredChallenge> createState() => _ConfiguredChallengeState();
}

class _ConfiguredChallengeState extends State<ConfiguredChallenge> {
  late final ChallengeCubit _cubit = widget.createCubit();
  late bool _ready = widget.alarms == null;

  @override
  void initState() {
    super.initState();
    final PrayerAlarmRepository? alarms = widget.alarms;
    if (alarms != null) {
      _apply(alarms);
    }
  }

  Future<void> _apply(PrayerAlarmRepository alarms) async {
    final result = await alarms.getAlarms();
    final AlarmChallenge? challenge = result.fold(
      (_) => null,
      (all) => all
          .where((alarm) => alarm.prayer == widget.prayer)
          .firstOrNull
          ?.challenge,
    );
    if (challenge != null) {
      await _cubit.startWith(
        challenge,
        photoIsPrimary: widget.prayer == Prayer.fajr,
      );
    }
    if (mounted) {
      setState(() => _ready = true);
    }
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _ready
      ? BlocProvider<ChallengeCubit>.value(value: _cubit, child: widget.child)
      : const Scaffold(body: Center(child: CircularProgressIndicator()));
}
