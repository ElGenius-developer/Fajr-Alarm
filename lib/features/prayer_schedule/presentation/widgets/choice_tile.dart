import 'package:fajr_alarm/core/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

/// One exclusive choice with a short explanation.
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.title,
    required this.hint,
    required this.isSelected,
    required this.onTap,
    this.trailing,
  });

  final String title;
  final String hint;
  final bool isSelected;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final FajrDesignTokens tokens = FajrDesignTokens.of(context);
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 8),
      child: Semantics(
        container: true,
        excludeSemantics: true,
        focusable: true,
        checked: isSelected,
        inMutuallyExclusiveGroup: true,
        label: '$title, $hint',
        onTap: onTap,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(tokens.radiusControl),
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: isSelected ? tokens.surfaceElevated : null,
              borderRadius: BorderRadius.circular(tokens.radiusControl),
              border: Border.all(
                color: isSelected ? tokens.dawnAccent : tokens.borderSubtle,
              ),
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  isSelected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  color: isSelected ? tokens.dawnAccent : tokens.textSecondary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(title, style: textTheme.titleSmall),
                      Text(hint, style: textTheme.bodySmall),
                    ],
                  ),
                ),
                if (trailing != null) ...<Widget>[
                  const SizedBox(width: 8),
                  trailing!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
