import 'package:fajr_alarm/core/theme/app_theme.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/active_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/alarm_text.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/countdown_text.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/strictness_bars.dart';
import 'package:material_ui/material_ui.dart';

/// Top card for the ringing or snoozed alarm.
class ActiveAlarmCard extends StatelessWidget {
  const ActiveAlarmCard({super.key, required this.alarm, required this.now});

  final ActiveAlarm alarm;
  final DateTime Function() now;

  @override
  Widget build(BuildContext context) {
    final AlarmText text = AlarmText.of(context);
    final FajrDesignTokens tokens = FajrDesignTokens.of(context);
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool isSnoozed = alarm.phase == ActiveAlarmPhase.snoozed;
    final String name = text.prayers(alarm.prayers);
    final DateTime? endsAt = alarm.countdownEndsAt;
    final VoidCallback? onStart = alarm.onStartChallenge;
    final VoidCallback? onStop = alarm.onStop;

    return Container(
      padding: const EdgeInsetsDirectional.all(18),
      decoration: BoxDecoration(
        color: tokens.surfaceElevated,
        borderRadius: BorderRadius.circular(tokens.radiusCard),
        border: Border.all(color: tokens.dawnAccent),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    isSnoozed ? Icons.snooze : Icons.alarm,
                    size: 18,
                    color: tokens.dawnAccent,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      isSnoozed
                          ? text.l10n.activeAlarmSnoozed(name)
                          : text.l10n.activeAlarmRinging(name),
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              MergeSemantics(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    StrictnessBars(alarm.strictness),
                    const SizedBox(width: 4),
                    ExcludeSemantics(
                      child: Text(
                        text.strictness(alarm.strictness),
                        style: textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (endsAt != null) ...<Widget>[
            const SizedBox(height: 10),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              children: <Widget>[
                CountdownText(
                  endsAt: endsAt,
                  now: now,
                  style: textTheme.displayMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  text.l10n.activeAlarmCountdownHint,
                  style: textTheme.bodyMedium,
                ),
              ],
            ),
          ],
          if (onStart != null) ...<Widget>[
            const SizedBox(height: 14),
            FilledButton(
              key: const Key('home_start_challenge_button'),
              onPressed: onStart,
              child: Text(
                text.l10n.activeAlarmStartChallenge,
                textAlign: TextAlign.center,
              ),
            ),
          ],
          if (onStop != null) ...<Widget>[
            const SizedBox(height: 14),
            FilledButton.tonal(
              key: const Key('home_stop_alarm_button'),
              onPressed: onStop,
              child: Text(text.l10n.alarmStopButton),
            ),
          ],
          if (isSnoozed && alarm.isLightCheckEnough) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              text.l10n.activeAlarmLightCheckHint,
              style: textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}
