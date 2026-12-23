import 'dart:async';

import 'package:fajr_alarm/core/theme/app_theme.dart';
import 'package:fajr_alarm/core/theme/appearance_sheet.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/active_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/repositories/active_alarm_source.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/bloc/prayer_alarms_cubit.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/bloc/prayer_alarms_state.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/active_alarm_card.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/alarm_failure_message.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/alarm_sheet.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/alarm_text.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/next_alarm_line.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/prayer_alarm_row.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// The active alarm, the next one, then the six prayer alarms.
class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.activeAlarms,
    this.onOpenSettings,
    this.now = DateTime.now,
  });

  final ActiveAlarmSource activeAlarms;
  final VoidCallback? onOpenSettings;
  final DateTime Function() now;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final Stream<ActiveAlarm?> _activeAlarm = widget.activeAlarms.watch();
  late final AppLifecycleListener _lifecycle;
  bool _isSheetOpen = false;

  @override
  void initState() {
    super.initState();
    final PrayerAlarmsCubit cubit = context.read<PrayerAlarmsCubit>();
    _lifecycle = AppLifecycleListener(
      onInactive: () => unawaited(cubit.flush()),
      onResume: () => unawaited(cubit.load()),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _openSheet(Prayer prayer) async {
    final PrayerAlarmsCubit cubit = context.read<PrayerAlarmsCubit>();
    cubit.clearFailure();
    _isSheetOpen = true;
    await showAlarmSheet(context, prayer);
    _isSheetOpen = false;
    cubit.clearFailure();
    await cubit.flush();
  }

  @override
  Widget build(BuildContext context) {
    final AlarmText text = AlarmText.of(context);
    return Scaffold(
      body: BlocConsumer<PrayerAlarmsCubit, PrayerAlarmsState>(
        listenWhen: (PrayerAlarmsState previous, PrayerAlarmsState current) =>
            current.actionFailure != null &&
            current.actionFailure != previous.actionFailure,
        listener: (BuildContext context, PrayerAlarmsState state) {
          final failure = state.actionFailure;
          // The open sheet shows the message itself.
          if (_isSheetOpen || failure == null) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(alarmFailureMessage(text, failure))),
          );
          context.read<PrayerAlarmsCubit>().clearFailure();
        },
        builder: (BuildContext context, PrayerAlarmsState state) {
          if (state.board != null) {
            return _Body(
              state: state,
              activeAlarm: _activeAlarm,
              now: widget.now,
              onOpenSettings: widget.onOpenSettings,
              onOpenAlarm: _openSheet,
            );
          }
          return _Unloaded(
            hasFailed: state.loadFailure != null,
            onOpenSettings: widget.onOpenSettings,
          );
        },
      ),
    );
  }
}

/// Keeps the header reachable while loading and after a failed load.
class _Unloaded extends StatelessWidget {
  const _Unloaded({required this.hasFailed, required this.onOpenSettings});

  final bool hasFailed;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final AlarmText text = AlarmText.of(context);
    return SafeArea(
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 0),
            child: _Header(onOpenSettings: onOpenSettings),
          ),
          Expanded(
            child: Center(
              child: hasFailed
                  ? SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: <Widget>[
                          Text(
                            text.l10n.commonErrorGeneric,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: () =>
                                context.read<PrayerAlarmsCubit>().load(),
                            child: Text(text.l10n.commonRetry),
                          ),
                        ],
                      ),
                    )
                  : const CircularProgressIndicator(),
            ),
          ),
        ],
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.state,
    required this.activeAlarm,
    required this.now,
    required this.onOpenSettings,
    required this.onOpenAlarm,
  });

  static const double _maxWidth = 560;

  final PrayerAlarmsState state;
  final Stream<ActiveAlarm?> activeAlarm;
  final DateTime Function() now;
  final VoidCallback? onOpenSettings;
  final ValueChanged<Prayer> onOpenAlarm;

  @override
  Widget build(BuildContext context) {
    final PrayerAlarmsCubit cubit = context.read<PrayerAlarmsCubit>();
    final FajrDesignTokens tokens = FajrDesignTokens.of(context);
    final bool isJumuahOn = state.alarmOf(Prayer.jumuah).isEnabled;

    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxWidth),
          child: ListView(
            padding: EdgeInsetsDirectional.fromSTEB(
              16,
              12,
              16,
              24 + MediaQuery.paddingOf(context).bottom,
            ),
            children: <Widget>[
              _Header(onOpenSettings: onOpenSettings),
              const SizedBox(height: 16),
              StreamBuilder<ActiveAlarm?>(
                stream: activeAlarm,
                builder:
                    (BuildContext context, AsyncSnapshot<ActiveAlarm?> data) {
                      final ActiveAlarm? alarm = data.data;
                      if (alarm == null) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: ActiveAlarmCard(alarm: alarm, now: now),
                      );
                    },
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: NextAlarmLine(next: cubit.nextAlarm, now: now()),
              ),
              const SizedBox(height: 12),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: <Widget>[
                    for (final Prayer prayer in prayerDisplayOrder) ...<Widget>[
                      if (prayer != prayerDisplayOrder.first)
                        Divider(color: tokens.borderSubtle, height: 1),
                      PrayerAlarmRow(
                        alarm: state.alarmOf(prayer),
                        ringAt: cubit.previewOf(prayer).ringAt,
                        isSilentOnFridays: prayer == Prayer.dhuhr && isJumuahOn,
                        onOpen: () => onOpenAlarm(prayer),
                        onToggle: (bool on) =>
                            cubit.setEnabled(prayer, isEnabled: on),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onOpenSettings});

  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final AlarmText text = AlarmText.of(context);
    final FajrDesignTokens tokens = FajrDesignTokens.of(context);
    final ButtonStyle style = IconButton.styleFrom(
      minimumSize: const Size(48, 48),
      backgroundColor: tokens.surface,
      foregroundColor: tokens.textSecondary,
      side: BorderSide(color: tokens.borderSubtle),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(tokens.radiusControl),
      ),
    );
    return Row(
      children: <Widget>[
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              text.l10n.homeTitle,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ),
        IconButton(
          key: const Key('home_open_appearance_button'),
          style: style,
          tooltip: text.l10n.appearanceTitle,
          onPressed: () => showAppearanceSheet(context),
          icon: const Icon(Icons.palette_outlined),
        ),
        if (onOpenSettings != null) ...<Widget>[
          const SizedBox(width: 8),
          IconButton(
            key: const Key('home_open_settings_button'),
            style: style,
            tooltip: text.l10n.navSettings,
            onPressed: onOpenSettings,
            icon: const Icon(Icons.tune_rounded),
          ),
        ],
      ],
    );
  }
}
