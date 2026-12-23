import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/core/theme/app_theme.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_schedule.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/bloc/prayer_schedule_cubit.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/bloc/prayer_schedule_state.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/alarm_failure_message.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/alarm_text.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/notice_box.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the 30-day list of Fajr and sunrise times.
Future<void> showThirtyDayScheduleSheet(
  BuildContext context, {
  required PrayerScheduleCubit Function() createCubit,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => BlocProvider<PrayerScheduleCubit>(
      create: (_) => createCubit()..loadSchedule(),
      child: const _ScheduleSheet(),
    ),
  );
}

class _ScheduleSheet extends StatelessWidget {
  const _ScheduleSheet();

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      minChildSize: 0.45,
      maxChildSize: 0.95,
      builder: (_, ScrollController controller) {
        return BlocBuilder<PrayerScheduleCubit, PrayerScheduleState>(
          builder: (BuildContext context, PrayerScheduleState state) {
            final AlarmText text = AlarmText.of(context);
            return switch (state) {
              PrayerScheduleInitial() || PrayerScheduleLoading() =>
                const Center(child: CircularProgressIndicator()),
              PrayerScheduleError(:final failure) => _ScheduleError(failure),
              PrayerScheduleLoaded() => ListView(
                controller: controller,
                padding: EdgeInsetsDirectional.fromSTEB(
                  20,
                  0,
                  20,
                  24 + MediaQuery.viewPaddingOf(context).bottom,
                ),
                children: <Widget>[
                  Text(
                    text.digits(text.l10n.schedule30DayTitle),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  if (state.actionFailure != null)
                    NoticeBox(
                      icon: Icons.error_outline,
                      text: alarmFailureMessage(text, state.actionFailure!),
                    ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      key: const Key('schedule_recalculate_button'),
                      onPressed: state.isWithinLockWindow
                          ? null
                          : () => context
                                .read<PrayerScheduleCubit>()
                                .updateConfig(state.config),
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: Text(
                        text.digits(text.l10n.scheduleRecalculateButton),
                      ),
                    ),
                  ),
                  if (state.schedules.isEmpty)
                    Text(
                      text.digits(text.l10n.scheduleEmptyState),
                      textAlign: TextAlign.center,
                    ),
                  for (final PrayerSchedule day in state.schedules)
                    _DayRow(day),
                ],
              ),
            };
          },
        );
      },
    );
  }
}

class _ScheduleError extends StatelessWidget {
  const _ScheduleError(this.failure);

  final Failure failure;

  @override
  Widget build(BuildContext context) {
    final AlarmText text = AlarmText.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              alarmFailureMessage(text, failure),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () =>
                  context.read<PrayerScheduleCubit>().loadSchedule(),
              child: Text(text.l10n.commonRetry),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow(this.day);

  final PrayerSchedule day;

  @override
  Widget build(BuildContext context) {
    final AlarmText text = AlarmText.of(context);
    final FajrDesignTokens tokens = FajrDesignTokens.of(context);
    final TextTheme textTheme = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: tokens.borderSubtle)),
        ),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          children: <Widget>[
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  text.digits(
                    DateFormat.MMMd(text.languageCode).format(day.date),
                  ),
                  style: textTheme.bodyLarge,
                ),
                Text(
                  '${text.l10n.scheduleSunriseLabel}: '
                  '${text.time(day.sunriseTime)}',
                  style: AppTheme.tabular(textTheme.bodySmall),
                ),
              ],
            ),
            Text(
              '${text.l10n.prayerFajr} ${text.time(day.fajrTime)}',
              style: AppTheme.tabular(textTheme.titleMedium),
            ),
          ],
        ),
      ),
    );
  }
}
