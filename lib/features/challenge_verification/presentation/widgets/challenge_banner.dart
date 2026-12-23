import 'package:fajr_alarm/core/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

/// Status message shown above a challenge.
class ChallengeBanner extends StatelessWidget {
  const ChallengeBanner({
    super.key,
    required this.message,
    required this.accentColor,
  });

  final String message;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final tokens = FajrDesignTokens.of(context);
    return Container(
      margin: const EdgeInsetsDirectional.only(bottom: 12),
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 14,
        vertical: 12,
      ),
      decoration: BoxDecoration(
        color: tokens.surfaceElevated,
        borderRadius: BorderRadius.circular(tokens.radiusControl),
        border: Border.all(color: accentColor.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: accentColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: tokens.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
