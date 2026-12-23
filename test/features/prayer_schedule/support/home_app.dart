import 'package:fajr_alarm/core/l10n/app_localization_delegates.dart';
import 'package:fajr_alarm/core/l10n/generated/app_localizations.dart';
import 'package:fajr_alarm/core/theme/app_theme.dart';
import 'package:fajr_alarm/features/prayer_schedule/data/repositories/no_active_alarm_source.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/active_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/repositories/active_alarm_source.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/bloc/prayer_alarms_cubit.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/pages/home_page.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'alarms_harness.dart';

class FakeActiveAlarmSource implements ActiveAlarmSource {
  FakeActiveAlarmSource(this.alarm);

  final ActiveAlarm? alarm;

  @override
  Stream<ActiveAlarm?> watch() => Stream<ActiveAlarm?>.value(alarm);
}

extension HomeTester on WidgetTester {
  Future<PrayerAlarmsCubit> pumpHome(
    AlarmsHarness harness, {
    Locale locale = const Locale('en'),
    ActiveAlarmSource activeAlarms = const NoActiveAlarmSource(),
    DateTime Function()? now,
    Size size = const Size(375, 812),
    double textScale = 1,
    EdgeInsets safeArea = EdgeInsets.zero,
  }) async {
    view.devicePixelRatio = 1;
    view.physicalSize = size;
    view.padding = FakeViewPadding(top: safeArea.top, bottom: safeArea.bottom);
    view.viewPadding = FakeViewPadding(
      top: safeArea.top,
      bottom: safeArea.bottom,
    );
    platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(view.reset);
    addTearDown(platformDispatcher.clearTextScaleFactorTestValue);

    final PrayerAlarmsCubit cubit = harness.cubit();
    await cubit.load();
    await pumpWidget(
      MaterialApp(
        locale: locale,
        theme: AppTheme.dark(AppDesignStyle.horizon, true),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BlocProvider<PrayerAlarmsCubit>.value(
          value: cubit,
          child: HomePage(
            activeAlarms: activeAlarms,
            now: now ?? () => harness.now,
          ),
        ),
      ),
    );
    await pumpAndSettle();
    return cubit;
  }

  Future<void> openSheet(String prayer) async {
    final Finder row = find.byKey(Key('home_alarm_row_$prayer'));
    await ensureVisible(row);
    await pumpAndSettle();
    await tap(row);
    await pumpAndSettle();
  }

  Future<void> tapInSheet(Finder finder) async {
    await ensureVisible(finder);
    await pumpAndSettle();
    await tap(finder);
    await pumpAndSettle();
  }

  Future<void> closeSheet() async {
    await tapAt(const Offset(10, 10));
    await pumpAndSettle();
  }
}
