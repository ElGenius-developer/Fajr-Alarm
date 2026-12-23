import 'package:fajr_alarm/core/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

/// On/off switch with a 51x31 track inside a touch area of at least 48, whose
/// off state keeps an outline readable on every theme.
class PrayerSwitch extends StatelessWidget {
  const PrayerSwitch({
    super.key,
    required this.value,
    required this.label,
    required this.onChanged,
  });

  static const Size touchSize = Size(56, 48);

  static Color offOutline(FajrDesignTokens tokens) => tokens.textSecondary;

  final bool value;
  final String label;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final FajrDesignTokens tokens = FajrDesignTokens.of(context);
    return Semantics(
      container: true,
      excludeSemantics: true,
      focusable: true,
      toggled: value,
      label: label,
      onTap: () => onChanged(!value),
      child: InkResponse(
        onTap: () => onChanged(!value),
        radius: touchSize.width / 2,
        child: SizedBox.fromSize(
          size: touchSize,
          child: Center(
            child: Container(
              width: 51,
              height: 31,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: value ? tokens.dawnAccent : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: value ? tokens.dawnAccent : offOutline(tokens),
                  width: 1.5,
                ),
              ),
              child: Align(
                alignment: value
                    ? AlignmentDirectional.centerEnd
                    : AlignmentDirectional.centerStart,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: value ? tokens.canvas : tokens.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
