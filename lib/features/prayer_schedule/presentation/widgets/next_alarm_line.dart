import 'package:fajr_alarm/core/theme/app_theme.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/plan_alarm_occurrences_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/alarm_text.dart';
import 'package:material_ui/material_ui.dart';

/// Which alarm rings next, with the weekday when it is not today.
class NextAlarmLine extends StatelessWidget {
  const NextAlarmLine({super.key, required this.next, required this.now});

  final PlannedAlarmOccurrence? next;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final AlarmText text = AlarmText.of(context);
    final TextTheme textTheme = Theme.of(context).textTheme;
    final PlannedAlarmOccurrence? alarm = next;
    if (alarm == null) {
      return Text(text.l10n.homeNoAlarmOn, style: textTheme.bodyMedium);
    }
    final DateTime at = alarm.scheduledAt;
    final bool isToday = DateUtils.isSameDay(at, now);
    final String when = isToday
        ? text.time(at)
        : '${text.weekday(at)} ${text.time(at)}';
    return MergeSemantics(
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 8,
        children: <Widget>[
          Text(text.l10n.homeNextAlarm, style: textTheme.bodyMedium),
          Text(
            '${text.prayer(alarm.prayer)} · $when',
            style: AppTheme.tabular(textTheme.titleSmall),
          ),
        ],
      ),
    );
  }
}
