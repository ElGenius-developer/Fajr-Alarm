import 'package:fajr_alarm/core/l10n/generated/app_localizations.dart';
import 'package:fajr_alarm/core/theme/app_theme.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/tilt_angle_reading.dart';
import 'package:material_ui/material_ui.dart';

class TiltStatusIndicator extends StatelessWidget {
  const TiltStatusIndicator({
    super.key,
    required this.l10n,
    required this.reading,
    this.forMath = false,
  });

  final AppLocalizations l10n;
  final TiltAngleReading? reading;
  final bool forMath;

  @override
  Widget build(BuildContext context) {
    final tokens = FajrDesignTokens.of(context);
    final TiltAngleReading? current = reading;
    final bool valid =
        current != null &&
        (forMath ? current.isWithinMathRange : current.isWithinStandingRange);
    final double minPitch = forMath
        ? TiltAngleReading.minValidMathPitchDegrees
        : TiltAngleReading.minValidPitchDegrees;
    final double pitch = current?.pitchDegrees ?? 0.0;
    final String degrees = pitch.toStringAsFixed(0);
    final double distance = pitch < minPitch
        ? (minPitch - pitch)
        : (pitch > TiltAngleReading.maxValidPitchDegrees
              ? (pitch - TiltAngleReading.maxValidPitchDegrees)
              : 0.0);
    final double progress = valid
        ? 1.0
        : (1.0 - (distance / 65.0)).clamp(0.0, 1.0);
    final Color signalColor = valid ? tokens.emeraldSignal : tokens.clayError;

    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 14,
        vertical: 12,
      ),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(tokens.radiusControl),
        border: Border.all(color: tokens.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                valid ? Icons.check_circle : Icons.screen_rotation,
                size: 18,
                color: signalColor,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  valid
                      ? l10n.challengeTiltValid(degrees)
                      : forMath
                      ? l10n.challengeMathTiltInvalid(degrees)
                      : l10n.challengeTiltInvalid(degrees),
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: tokens.textPrimary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 5,
              color: valid ? tokens.emeraldSignal : tokens.dawnAccent,
              backgroundColor: tokens.surfaceElevated,
            ),
          ),
        ],
      ),
    );
  }
}
