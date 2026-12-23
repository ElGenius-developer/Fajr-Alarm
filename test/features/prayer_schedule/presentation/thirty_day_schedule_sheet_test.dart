import 'package:fajr_alarm/core/l10n/app_localization_delegates.dart';
import 'package:fajr_alarm/core/l10n/generated/app_localizations.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/calculate_30_day_schedule_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/get_next_fajr_alarm_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/is_within_pre_fajr_lock_window_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/load_prayer_schedule_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/reschedule_tomorrow_fajr_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/update_fajr_alarm_config_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/bloc/prayer_schedule_cubit.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/thirty_day_schedule_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_prayer_schedule_repository.dart';

PrayerScheduleCubit _cubit(FakePrayerScheduleRepository repository) {
  final calculate = Calculate30DayScheduleUseCase(repository);
  const next = GetNextFajrAlarmUseCase();
  const lock = IsWithinPreFajrLockWindowUseCase();
  return PrayerScheduleCubit(
    loadSchedule: LoadPrayerScheduleUseCase(
      repository: repository,
      calculate30DaySchedule: calculate,
      getNextFajrAlarm: next,
      isWithinLockWindow: lock,
    ),
    updateConfig: UpdateFajrAlarmConfigUseCase(
      repository: repository,
      calculate30DaySchedule: calculate,
      getNextFajrAlarm: next,
      isWithinLockWindow: lock,
    ),
    rescheduleTomorrow: RescheduleTomorrowFajrUseCase(
      repository: repository,
      calculate30DaySchedule: calculate,
      getNextFajrAlarm: next,
    ),
  );
}

void main() {
  testWidgets('lists sunrise and Fajr for the coming days', (tester) async {
    final repository = FakePrayerScheduleRepository();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showThirtyDayScheduleSheet(
              context,
              createCubit: () => _cubit(repository),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Sunrise:'), findsWidgets);
    expect(find.textContaining('Fajr '), findsWidgets);
    expect(repository.cache, hasLength(30));
  });
}
