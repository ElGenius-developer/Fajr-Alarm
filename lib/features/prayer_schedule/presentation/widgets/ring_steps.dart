import 'package:fajr_alarm/core/theme/app_theme.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/alarm_text.dart';
import 'package:material_ui/material_ui.dart';

/// "What will happen": the rings of an alarm at [ringAt], by strictness.
class RingSteps extends StatelessWidget {
  const RingSteps({super.key, required this.strictness, required this.ringAt});

  static const Duration _ringGap = Duration(minutes: 5);

  final AlarmStrictness strictness;
  final DateTime? ringAt;

  @override
  Widget build(BuildContext context) {
    final AlarmText text = AlarmText.of(context);
    final FajrDesignTokens tokens = FajrDesignTokens.of(context);
    final String first = text.time(ringAt);
    final String second = text.time(ringAt?.add(_ringGap));
    final String third = text.time(ringAt?.add(_ringGap * 2));
    final List<String> steps = switch (strictness) {
      AlarmStrictness.light => <String>[text.l10n.stepLight(first)],
      AlarmStrictness.medium => <String>[
        text.l10n.stepMediumFirst(first),
        text.l10n.stepMediumSecond(second),
        text.l10n.stepMediumThird(third),
      ],
      AlarmStrictness.strict => <String>[
        text.l10n.stepStrictFirst(first),
        text.l10n.stepStrictRepeat(second),
        text.l10n.stepStrictEnd,
      ],
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(
            text.l10n.sheetStepsTitle,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(height: 10),
        for (final String step in steps)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsetsDirectional.only(top: 6, end: 10),
                  child: Icon(Icons.circle, size: 9, color: tokens.dawnAccent),
                ),
                Expanded(
                  child: Text(
                    step,
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: tokens.textPrimary),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
