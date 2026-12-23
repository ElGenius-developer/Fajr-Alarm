import 'dart:async';

import 'package:camera/camera.dart';
import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/core/l10n/generated/app_localizations.dart';
import 'package:fajr_alarm/core/l10n/localized_digits.dart';
import 'package:fajr_alarm/core/theme/app_theme.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/light_measurement.dart';
import 'package:fajr_alarm/features/challenge_verification/presentation/cubit/light_check_cubit.dart';
import 'package:fajr_alarm/features/challenge_verification/presentation/cubit/light_check_state.dart';
import 'package:fajr_alarm/features/challenge_verification/presentation/widgets/challenge_banner.dart';
import 'package:fajr_alarm/features/challenge_verification/presentation/widgets/viewfinder_brackets_painter.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Body of the Light Check. Needs a [LightCheckCubit] above it, and starts it
/// as soon as it is shown.
class LightCheckView extends StatefulWidget {
  const LightCheckView({
    super.key,
    required this.onPassed,
    required this.onFullChallenge,
    this.showMeasurements = false,
  });

  final VoidCallback onPassed;
  final VoidCallback onFullChallenge;

  /// Shows the measured values, for tuning with the Dry-Run Alarm.
  final bool showMeasurements;

  @override
  State<LightCheckView> createState() => _LightCheckViewState();
}

class _LightCheckViewState extends State<LightCheckView> {
  @override
  void initState() {
    super.initState();
    unawaited(context.read<LightCheckCubit>().start());
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<LightCheckCubit, LightCheckState>(
      listenWhen: (LightCheckState previous, LightCheckState current) =>
          current is LightCheckPassed && previous is! LightCheckPassed,
      listener: (BuildContext context, LightCheckState state) =>
          widget.onPassed(),
      builder: (BuildContext context, LightCheckState state) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsetsDirectional.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(child: _content(context, state)),
                ..._actions(context, state),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _content(BuildContext context, LightCheckState state) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final FajrDesignTokens tokens = FajrDesignTokens.of(context);
    final ThemeData theme = Theme.of(context);
    final LightMeasurement? measurement = switch (state) {
      LightCheckPassed(:final measurement) => measurement,
      LightCheckFailed(:final measurement) => measurement,
      _ => null,
    };

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // On top so large text cannot push the result below the fold.
              Semantics(liveRegion: true, child: _status(context, state)),
              Text(l10n.lightCheckTitle, style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(
                l10n.lightCheckInstruction,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: tokens.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: (constraints.maxHeight * 0.55).clamp(160, 420),
                child: const _Preview(),
              ),
              const SizedBox(height: 12),
              if (widget.showMeasurements && measurement != null)
                _Measurements(measurement: measurement),
            ],
          ),
        );
      },
    );
  }

  Widget _status(BuildContext context, LightCheckState state) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final FajrDesignTokens tokens = FajrDesignTokens.of(context);
    return switch (state) {
      LightCheckInitial() => const SizedBox.shrink(),
      LightCheckMeasuring() => ChallengeBanner(
        message: l10n.lightCheckMeasuring,
        accentColor: tokens.dawnAccent,
      ),
      LightCheckPassed() => ChallengeBanner(
        message: l10n.lightCheckPassed,
        accentColor: tokens.emeraldSignal,
      ),
      LightCheckFailed(:final isRinging) => ChallengeBanner(
        message: isRinging
            ? l10n.lightCheckFailedWhileRinging
            : l10n.lightCheckFailed,
        accentColor: tokens.clayError,
      ),
      LightCheckUnavailable(:final failure) => ChallengeBanner(
        message: failure is PermissionFailure
            ? l10n.lightCheckPermissionDenied
            : l10n.lightCheckCameraUnavailable,
        accentColor: tokens.clayError,
      ),
    };
  }

  List<Widget> _actions(BuildContext context, LightCheckState state) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    const Size minimumSize = Size(64, 50);
    return <Widget>[
      if (state.canRetry) ...[
        const SizedBox(height: 8),
        FilledButton.icon(
          key: const Key('light_check_retry_button'),
          onPressed: () => unawaited(context.read<LightCheckCubit>().start()),
          icon: const Icon(Icons.refresh),
          label: Text(l10n.commonRetry),
        ),
      ],
      if (state.offersFullChallenge) ...[
        const SizedBox(height: 8),
        OutlinedButton(
          key: const Key('light_check_full_challenge_button'),
          style: OutlinedButton.styleFrom(minimumSize: minimumSize),
          onPressed: widget.onFullChallenge,
          child: Text(l10n.lightCheckFullChallenge),
        ),
      ],
    ];
  }
}

class _Preview extends StatelessWidget {
  const _Preview();

  @override
  Widget build(BuildContext context) {
    final FajrDesignTokens tokens = FajrDesignTokens.of(context);
    final LightCheckCubit cubit = context.read<LightCheckCubit>();
    return Semantics(
      label: AppLocalizations.of(context)!.lightCheckPreviewLabel,
      image: true,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: tokens.surface,
          borderRadius: BorderRadius.circular(tokens.radiusCard),
          border: Border.all(color: tokens.borderSubtle),
        ),
        child: CustomPaint(
          foregroundPainter: ViewfinderBracketsPainter(
            bracketColor: tokens.dawnAccent.withValues(alpha: 0.72),
          ),
          child: switch (cubit.preview) {
            null => _placeholder(context),
            final preview => ValueListenableBuilder<CameraController?>(
              valueListenable: preview,
              builder: (BuildContext context, CameraController? camera, _) =>
                  camera == null
                  ? _placeholder(context)
                  : Center(child: CameraPreview(camera)),
            ),
          },
        ),
      ),
    );
  }

  /// Shown while there is no camera picture: before it starts and after the
  /// check released it.
  Widget _placeholder(BuildContext context) => Center(
    child: Icon(
      Icons.lightbulb_outline_rounded,
      size: 48,
      color: FajrDesignTokens.of(context).textMuted,
    ),
  );
}

class _Measurements extends StatelessWidget {
  const _Measurements({required this.measurement});

  final LightMeasurement measurement;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final String language = Localizations.localeOf(context).languageCode;
    final thresholds = context.read<LightCheckCubit>().thresholds;
    String digits(num value) => localizeDigits('${value.floor()}', language);
    // Rounded down so a value just under a limit never reads as reaching it.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          l10n.lightCheckMedianValue(
            digits(measurement.medianLuma),
            digits(thresholds.minMedianLuma),
          ),
        ),
        Text(
          l10n.lightCheckLitShareValue(
            digits(measurement.litCellShare * 100),
            digits((thresholds.minLitCellShare * 100).round()),
          ),
        ),
      ],
    );
  }
}
