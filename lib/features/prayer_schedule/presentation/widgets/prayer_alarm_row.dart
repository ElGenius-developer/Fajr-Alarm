import 'package:fajr_alarm/core/theme/app_theme.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/alarm_text.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/prayer_switch.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/strictness_bars.dart';
import 'package:material_ui/material_ui.dart';

/// One alarm in the list: tapping it opens its settings, the switch turns it
/// on or off.
class PrayerAlarmRow extends StatelessWidget {
  const PrayerAlarmRow({
    super.key,
    required this.alarm,
    required this.ringAt,
    required this.isSilentOnFridays,
    required this.onOpen,
    required this.onToggle,
  });

  static const double _largeTextScale = 1.3;

  final PrayerAlarm alarm;
  final DateTime? ringAt;
  final bool isSilentOnFridays;
  final VoidCallback onOpen;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final AlarmText text = AlarmText.of(context);
    final FajrDesignTokens tokens = FajrDesignTokens.of(context);
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Color main = alarm.isEnabled
        ? tokens.textPrimary
        : tokens.textSecondary;
    final String name = text.prayer(alarm.prayer);
    final String rule = isSilentOnFridays
        ? '${text.rule(alarm.timing)}\n${text.l10n.homeSilentFridays}'
        : text.rule(alarm.timing);
    final String time = text.time(ringAt);
    final String strictness = text.strictness(alarm.strictness);
    final bool isLargeText =
        MediaQuery.textScalerOf(context).scale(10) > 10 * _largeTextScale;

    final Widget title = _Title(name: name, rule: rule, color: main);
    final Widget level = Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        StrictnessBars(alarm.strictness, muted: !alarm.isEnabled),
        const SizedBox(width: 4),
        Text(strictness, style: textTheme.bodySmall),
      ],
    );
    final Widget clock = Text(
      time,
      textAlign: TextAlign.end,
      style: AppTheme.tabular(textTheme.titleMedium).copyWith(color: main),
    );

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 0, 8, 0),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Semantics(
              container: true,
              excludeSemantics: true,
              button: true,
              focusable: true,
              label: '${text.l10n.alarmTitle(name)}, $rule, $strictness, $time',
              onTap: onOpen,
              child: InkWell(
                key: Key('home_alarm_row_${alarm.prayer.name}'),
                onTap: onOpen,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: isLargeText
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            title,
                            Wrap(
                              spacing: 12,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: <Widget>[level, clock],
                            ),
                          ],
                        )
                      : Row(
                          children: <Widget>[
                            Expanded(child: title),
                            const SizedBox(width: 6),
                            ConstrainedBox(
                              constraints: const BoxConstraints(minWidth: 62),
                              child: level,
                            ),
                            const SizedBox(width: 6),
                            ConstrainedBox(
                              constraints: const BoxConstraints(minWidth: 74),
                              child: clock,
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          PrayerSwitch(
            key: Key('home_alarm_switch_${alarm.prayer.name}'),
            value: alarm.isEnabled,
            label: text.l10n.alarmSwitchLabel(name),
            onChanged: onToggle,
          ),
        ],
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title({required this.name, required this.rule, required this.color});

  final String name;
  final String rule;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          name,
          style: textTheme.titleMedium?.copyWith(
            color: color,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(rule, style: textTheme.bodySmall),
      ],
    );
  }
}
