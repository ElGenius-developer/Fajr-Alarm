import 'package:fajr_alarm/core/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

/// A sheet row that shows its current choice and opens to change it.
class ExpandableSheetRow extends StatelessWidget {
  const ExpandableSheetRow({
    super.key,
    required this.title,
    required this.summary,
    required this.isExpanded,
    required this.onTap,
    required this.child,
    this.leadingSummary,
  });

  final String title;
  final String summary;
  final Widget? leadingSummary;
  final bool isExpanded;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final FajrDesignTokens tokens = FajrDesignTokens.of(context);
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Divider(color: tokens.borderSubtle, height: 1),
        Semantics(
          container: true,
          excludeSemantics: true,
          button: true,
          focusable: true,
          expanded: isExpanded,
          label: '$title, $summary',
          onTap: onTap,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: <Widget>[
                    Text(title, style: textTheme.bodyMedium),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: <Widget>[
                          ?leadingSummary,
                          Flexible(
                            child: Text(
                              summary,
                              textAlign: TextAlign.end,
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      isExpanded
                          ? Icons.keyboard_arrow_up
                          : Icons.keyboard_arrow_down,
                      color: tokens.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (isExpanded)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: 16),
            child: child,
          ),
      ],
    );
  }
}
