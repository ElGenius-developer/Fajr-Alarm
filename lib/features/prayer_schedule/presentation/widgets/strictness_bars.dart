import 'package:fajr_alarm/core/theme/app_theme.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/alarm_text.dart';
import 'package:material_ui/material_ui.dart';

/// One, two or three filled bars, so strictness never depends on colour alone.
class StrictnessBars extends StatelessWidget {
  const StrictnessBars(this.strictness, {super.key, this.muted = false});

  static const List<double> _heights = <double>[6, 10, 14];

  final AlarmStrictness strictness;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final FajrDesignTokens tokens = FajrDesignTokens.of(context);
    final int filled = switch (strictness) {
      AlarmStrictness.light => 1,
      AlarmStrictness.medium => 2,
      AlarmStrictness.strict => 3,
    };
    final Color color = muted
        ? tokens.textSecondary
        : switch (strictness) {
            AlarmStrictness.light => tokens.emeraldSignal,
            AlarmStrictness.medium => tokens.dawnAccent,
            AlarmStrictness.strict => tokens.clayError,
          };
    return Semantics(
      label: AlarmText.of(context).strictness(strictness),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          for (int i = 0; i < _heights.length; i++)
            Container(
              key: ValueKey<String>(
                i < filled ? 'strictness_bar_on_$i' : 'strictness_bar_off_$i',
              ),
              width: 4,
              height: _heights[i],
              margin: const EdgeInsetsDirectional.only(end: 2),
              decoration: BoxDecoration(
                color: i < filled ? color : tokens.borderSubtle,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
        ],
      ),
    );
  }
}
