import 'package:fajr_alarm/core/theme/app_theme.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_timing.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/bloc/prayer_alarms_cubit.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/bloc/prayer_alarms_edits.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/alarm_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Relative-to-adhan or fixed-time controls.
class TimeRowBody extends StatelessWidget {
  const TimeRowBody({
    super.key,
    required this.alarm,
    required this.ringAt,
    this.warning,
  });

  final PrayerAlarm alarm;
  final DateTime? ringAt;
  final Widget? warning;

  @override
  Widget build(BuildContext context) {
    final AlarmText text = AlarmText.of(context);
    final PrayerAlarmsCubit cubit = context.read<PrayerAlarmsCubit>();
    final Prayer prayer = alarm.prayer;
    final AlarmTiming timing = alarm.timing;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: <ButtonSegment<bool>>[
            ButtonSegment<bool>(
              value: false,
              label: Text(text.l10n.sheetByAdhan),
            ),
            ButtonSegment<bool>(value: true, label: Text(text.l10n.ruleFixed)),
          ],
          selected: <bool>{timing is FixedTime},
          onSelectionChanged: (Set<bool> selection) {
            if (!selection.first) {
              cubit.useAdhanTiming(prayer);
              return;
            }
            final DateTime start = ringAt ?? DateTime(0);
            cubit.useFixedTime(prayer, hour: start.hour, minute: start.minute);
          },
        ),
        const SizedBox(height: 12),
        ...switch (timing) {
          RelativeToAdhan(:final direction, :final minutes) => <Widget>[
            SegmentedButton<AdhanOffsetDirection>(
              showSelectedIcon: false,
              segments: <ButtonSegment<AdhanOffsetDirection>>[
                ButtonSegment<AdhanOffsetDirection>(
                  value: AdhanOffsetDirection.before,
                  label: Text(text.l10n.sheetOffsetBefore),
                ),
                ButtonSegment<AdhanOffsetDirection>(
                  value: AdhanOffsetDirection.at,
                  label: Text(text.l10n.sheetOffsetAt),
                ),
                ButtonSegment<AdhanOffsetDirection>(
                  value: AdhanOffsetDirection.after,
                  label: Text(text.l10n.sheetOffsetAfter),
                ),
              ],
              selected: <AdhanOffsetDirection>{direction},
              onSelectionChanged: (Set<AdhanOffsetDirection> selection) =>
                  cubit.setDirection(prayer, selection.first),
            ),
            if (direction != AdhanOffsetDirection.at) ...<Widget>[
              const SizedBox(height: 12),
              _OffsetStepper(prayer: prayer, minutes: minutes),
            ],
          ],
          FixedTime(:final hour, :final minute) => <Widget>[
            _FixedTimeButton(prayer: prayer, hour: hour, minute: minute),
          ],
        },
        if (warning != null) ...<Widget>[const SizedBox(height: 12), warning!],
      ],
    );
  }
}

class _OffsetStepper extends StatelessWidget {
  const _OffsetStepper({required this.prayer, required this.minutes});

  final Prayer prayer;
  final int minutes;

  @override
  Widget build(BuildContext context) {
    final AlarmText text = AlarmText.of(context);
    final PrayerAlarmsCubit cubit = context.read<PrayerAlarmsCubit>();
    final FajrDesignTokens tokens = FajrDesignTokens.of(context);
    final ButtonStyle style = IconButton.styleFrom(
      minimumSize: const Size(48, 48),
      side: BorderSide(color: tokens.textMuted),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(tokens.radiusControl),
      ),
    );
    return Row(
      children: <Widget>[
        IconButton(
          key: const Key('sheet_offset_less'),
          style: style,
          tooltip: text.l10n.sheetOffsetLess,
          onPressed: () => cubit.stepOffset(prayer, up: false),
          icon: const Icon(Icons.remove),
        ),
        Expanded(
          child: Text(
            text.digits(text.l10n.sheetOffsetMinutes(minutes)),
            textAlign: TextAlign.center,
            style: AppTheme.tabular(Theme.of(context).textTheme.titleMedium),
          ),
        ),
        IconButton(
          key: const Key('sheet_offset_more'),
          style: style,
          tooltip: text.l10n.sheetOffsetMore,
          onPressed: () => cubit.stepOffset(prayer, up: true),
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}

class _FixedTimeButton extends StatelessWidget {
  const _FixedTimeButton({
    required this.prayer,
    required this.hour,
    required this.minute,
  });

  final Prayer prayer;
  final int hour;
  final int minute;

  @override
  Widget build(BuildContext context) {
    final AlarmText text = AlarmText.of(context);
    final PrayerAlarmsCubit cubit = context.read<PrayerAlarmsCubit>();
    final String value = text.time(DateTime(2000, 1, 1, hour, minute));
    return Semantics(
      container: true,
      excludeSemantics: true,
      button: true,
      focusable: true,
      label: '${text.l10n.sheetAlarmTime}, $value',
      onTap: () => _pick(context, cubit),
      child: OutlinedButton.icon(
        key: const Key('sheet_fixed_time_button'),
        onPressed: () => _pick(context, cubit),
        icon: const Icon(Icons.access_time),
        label: Text(
          value,
          style: AppTheme.tabular(Theme.of(context).textTheme.titleLarge),
        ),
      ),
    );
  }

  Future<void> _pick(BuildContext context, PrayerAlarmsCubit cubit) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: hour, minute: minute),
    );
    if (picked != null) {
      cubit.useFixedTime(prayer, hour: picked.hour, minute: picked.minute);
    }
  }
}
