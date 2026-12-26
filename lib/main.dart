import 'dart:async';

import 'package:fajr_alarm/features/alarm_ringing/domain/usecases/settle_finished_alarms_usecase.dart';
import 'package:fajr_alarm/core/di/injection.dart';
import 'package:fajr_alarm/core/l10n/app_localization_delegates.dart';
import 'package:fajr_alarm/core/l10n/generated/app_localizations.dart';
import 'package:fajr_alarm/core/router/app_router.dart';
import 'package:fajr_alarm/core/router/light_check_alarm_inbox.dart';
import 'package:fajr_alarm/core/theme/app_theme.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_trigger.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/alarm_platform_repository.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/sync_prayer_alarms_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/settle_missed_occurrences_usecase.dart';
import 'package:fajr_alarm/features/settings_and_streak/presentation/cubit/settings_cubit.dart';
import 'package:fajr_alarm/features/settings_and_streak/presentation/cubit/settings_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initDependencies();
  runApp(const FajrAlarmApp());
}

/// Root application widget with RTL/LTR localization and Material 3 theming.
class FajrAlarmApp extends StatefulWidget {
  const FajrAlarmApp({super.key, this.router});

  final GoRouter? router;

  @override
  State<FajrAlarmApp> createState() => _FajrAlarmAppState();
}

class _FajrAlarmAppState extends State<FajrAlarmApp>
    with WidgetsBindingObserver {
  late final GoRouter _router = widget.router ?? createAppRouter();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (sl.isRegistered<AlarmPlatformRepository>()) {
      sl<AlarmPlatformRepository>().listenForAlarmTriggers(_openAlarmRinging);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_onAppForeground());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_onAppForeground());
    }
  }

  Future<void> _onAppForeground() async {
    final bool ringingOpened = await _consumePendingAlarmTrigger();
    if (sl.isRegistered<SettleFinishedAlarmsUseCase>()) {
      await sl<SettleFinishedAlarmsUseCase>()();
    }
    await _settleMissedOccurrences(alarmJustTriggered: ringingOpened);
    await _syncAlarms();
  }

  Future<void> _syncAlarms() async {
    if (!mounted || !sl.isRegistered<SyncPrayerAlarmsUseCase>()) {
      return;
    }
    await sl<SyncPrayerAlarmsUseCase>()();
  }

  /// Returns true when a pending real (non dry-run) alarm trigger was opened.
  Future<bool> _consumePendingAlarmTrigger() async {
    if (!mounted || !sl.isRegistered<AlarmPlatformRepository>()) {
      return false;
    }
    final result = await sl<AlarmPlatformRepository>()
        .consumePendingAlarmTrigger();
    if (!mounted) {
      return false;
    }
    final AlarmTrigger? trigger = result.fold((_) => null, (t) => t);
    // Alarms that rang while the app was closed merge now (FR-9.5).
    if (trigger == null) {
      return showDueAlarms(_router);
    }
    await showOrDeferAlarm(_router, trigger);
    return !trigger.isDryRun;
  }

  Future<void> _settleMissedOccurrences({
    required bool alarmJustTriggered,
  }) async {
    if (!mounted || !sl.isRegistered<SettleMissedOccurrencesUseCase>()) {
      return;
    }
    final Uri location = _router.routeInformationProvider.value.uri;
    final bool isAlarmActive =
        alarmJustTriggered ||
        (sl.isRegistered<LightCheckAlarmInbox>() &&
            sl<LightCheckAlarmInbox>().isCheckingRealAlarm) ||
        (location.path == AppRoutes.alarmRinging ||
                location.path == AppRoutes.challenge) &&
            location.queryParameters['dryRun'] != 'true';
    final result = await sl<SettleMissedOccurrencesUseCase>()(
      now: DateTime.now(),
      isAlarmActive: isAlarmActive,
    );
    final int settled = result.getOrElse((_) => 0);
    if (settled > 0 && mounted && sl.isRegistered<SettingsCubit>()) {
      await sl<SettingsCubit>().load();
    }
  }

  void _openAlarmRinging(AlarmTrigger trigger) {
    if (mounted) {
      unawaited(showOrDeferAlarm(_router, trigger));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (sl.isRegistered<AlarmPlatformRepository>()) {
      sl<AlarmPlatformRepository>().listenForAlarmTriggers(null);
    }
    if (widget.router == null) {
      _router.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<SettingsCubit>.value(
      value: sl<SettingsCubit>()..load(),
      child: BlocBuilder<SettingsCubit, SettingsState>(
        buildWhen: (SettingsState previous, SettingsState current) =>
            previous.settings.locale != current.settings.locale ||
            previous.settings.themeMode != current.settings.themeMode ||
            previous.settings.designStyle != current.settings.designStyle,
        builder: (BuildContext context, SettingsState state) {
          final style = AppDesignStyle.fromKey(state.settings.designStyle);
          final isArabic = state.settings.locale == 'ar';
          return MaterialApp.router(
            locale: Locale(state.settings.locale),
            onGenerateTitle: (BuildContext context) =>
                AppLocalizations.of(context)!.appTitle,
            theme: AppTheme.light(style, isArabic),
            darkTheme: AppTheme.dark(style, isArabic),
            themeMode: AppTheme.parseThemeMode(state.settings.themeMode),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: _router,
          );
        },
      ),
    );
  }
}
