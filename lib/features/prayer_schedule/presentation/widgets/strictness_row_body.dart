import 'package:fajr_alarm/core/theme/app_theme.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/bloc/prayer_alarms_cubit.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/bloc/prayer_alarms_edits.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/alarm_text.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/choice_tile.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/strictness_bars.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// The three strictness levels, or why Fajr has no choice.
class StrictnessRowBody extends StatelessWidget {
  const StrictnessRowBody({super.key, required this.alarm});

  static const List<AlarmStrictness> _levels = <AlarmStrictness>[
    AlarmStrictness.light,
    AlarmStrictness.medium,
    AlarmStrictness.strict,
  ];

  final PrayerAlarm alarm;

  @override
  Widget build(BuildContext context) {
    final AlarmText text = AlarmText.of(context);
    if (alarm.prayer == Prayer.fajr) {
      final FajrDesignTokens tokens = FajrDesignTokens.of(context);
      return Container(
        padding: const EdgeInsetsDirectional.all(12),
        decoration: BoxDecoration(
          color: tokens.surfaceElevated,
          borderRadius: BorderRadius.circular(tokens.radiusControl),
        ),
        child: Row(
          children: <Widget>[
            const ExcludeSemantics(
              child: StrictnessBars(AlarmStrictness.strict),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(text.l10n.sheetFajrAlwaysStrict)),
          ],
        ),
      );
    }
    final PrayerAlarmsCubit cubit = context.read<PrayerAlarmsCubit>();
    return Column(
      children: <Widget>[
        for (final AlarmStrictness level in _levels)
          ChoiceTile(
            key: Key('sheet_strictness_${level.name}'),
            title: text.strictness(level),
            hint: switch (level) {
              AlarmStrictness.light => text.l10n.strictnessLightHint,
              AlarmStrictness.medium => text.l10n.strictnessMediumHint,
              AlarmStrictness.strict => text.l10n.strictnessStrictHint,
            },
            isSelected: alarm.strictness == level,
            onTap: () => cubit.setStrictness(alarm.prayer, level),
            trailing: StrictnessBars(level),
          ),
      ],
    );
  }
}
