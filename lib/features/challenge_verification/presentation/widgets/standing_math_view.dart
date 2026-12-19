import 'package:fajr_alarm/core/l10n/generated/app_localizations.dart';
import 'package:fajr_alarm/core/l10n/localized_digits.dart';
import 'package:fajr_alarm/core/theme/app_theme.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/math_problem.dart';
import 'package:fajr_alarm/features/challenge_verification/presentation/cubit/challenge_cubit.dart';
import 'package:fajr_alarm/features/challenge_verification/presentation/cubit/challenge_state.dart';
import 'package:fajr_alarm/features/challenge_verification/presentation/widgets/tilt_status_indicator.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

const double _keyHeight = 60;
const double _keyGap = 8;

/// Standing Math Challenge: three carry/borrow problems answered on an
/// in-app number pad, so no system keyboard or paste is involved.
class StandingMathView extends StatelessWidget {
  const StandingMathView({super.key, required this.state});

  final ChallengeState state;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final String languageCode = Localizations.localeOf(context).languageCode;
    final MathProblem? problem = state.mathProblem;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            l10n.challengeMathTitle,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(l10n.challengeMathInstruction),
          const SizedBox(height: 12),
          TiltStatusIndicator(
            l10n: l10n,
            reading: state.tiltReading,
            forMath: true,
          ),
          const SizedBox(height: 12),
          _ProgressRow(
            solved: state.mathSolvedCount,
            label: l10n.challengeMathProgress(
              (state.mathSolvedCount + 1).clamp(
                1,
                ChallengeCubit.requiredMathProblems,
              ),
              ChallengeCubit.requiredMathProblems,
            ),
          ),
          const SizedBox(height: 12),
          if (problem != null)
            _ProblemCard(
              problem: problem,
              languageCode: languageCode,
              l10n: l10n,
            ),
          const SizedBox(height: 12),
          _AnswerDisplay(
            digits: state.mathAnswerDigits,
            languageCode: languageCode,
            l10n: l10n,
          ),
          const SizedBox(height: 12),
          _NumberPad(
            languageCode: languageCode,
            l10n: l10n,
            canConfirm:
                state.mathAnswerDigits.isNotEmpty &&
                state.status != ChallengeStatus.verifying,
            canEdit: state.status != ChallengeStatus.verifying,
          ),
        ],
      ),
    );
  }
}

class _ProgressRow extends StatelessWidget {
  const _ProgressRow({required this.solved, required this.label});

  final int solved;
  final String label;

  @override
  Widget build(BuildContext context) {
    final FajrDesignTokens tokens = FajrDesignTokens.of(context);
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelLarge
                ?.copyWith(color: tokens.textSecondary),
          ),
        ),
        ExcludeSemantics(
          child: Row(
            children: <Widget>[
              for (int i = 0; i < ChallengeCubit.requiredMathProblems; i++)
                Container(
                  width: 10,
                  height: 10,
                  margin: const EdgeInsetsDirectional.only(start: 6),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < solved
                        ? tokens.emeraldSignal
                        : tokens.surfaceElevated,
                    border: Border.all(color: tokens.borderSubtle),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProblemCard extends StatelessWidget {
  const _ProblemCard({
    required this.problem,
    required this.languageCode,
    required this.l10n,
  });

  final MathProblem problem;
  final String languageCode;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final FajrDesignTokens tokens = FajrDesignTokens.of(context);
    final String left = localizeDigits('${problem.left}', languageCode);
    final String right = localizeDigits('${problem.right}', languageCode);
    final bool isAddition = problem.operation == MathOperation.add;
    final String spoken = isAddition
        ? l10n.challengeMathProblemAddSemantics(left, right)
        : l10n.challengeMathProblemSubtractSemantics(left, right);

    final TextStyle style = AppTheme.tabular(
      Theme.of(context).textTheme.displaySmall,
    ).copyWith(color: tokens.textPrimary);

    return Semantics(
      container: true,
      label: spoken,
      child: ExcludeSemantics(
        child: Container(
          key: const Key('challenge_math_problem'),
          padding: const EdgeInsetsDirectional.symmetric(vertical: 18),
          decoration: BoxDecoration(
            color: tokens.surface,
            borderRadius: BorderRadius.circular(tokens.radiusCard),
            border: Border.all(color: tokens.borderSubtle),
          ),
          // Separate texts in a forced LTR row: one string would let the
          // bidi algorithm put the second Arabic-Indic number on the left.
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(left, style: style),
                    Text(isAddition ? '  +  ' : '  −  ', style: style),
                    Text(right, style: style),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AnswerDisplay extends StatelessWidget {
  const _AnswerDisplay({
    required this.digits,
    required this.languageCode,
    required this.l10n,
  });

  final String digits;
  final String languageCode;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final FajrDesignTokens tokens = FajrDesignTokens.of(context);
    final String shown = localizeDigits(digits, languageCode);
    return Semantics(
      container: true,
      liveRegion: true,
      label: digits.isEmpty
          ? l10n.challengeMathAnswerEmptySemantics
          : l10n.challengeMathAnswerSemantics(shown),
      child: ExcludeSemantics(
        child: Container(
          key: const Key('challenge_math_answer'),
          constraints: const BoxConstraints(minHeight: _keyHeight),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: tokens.surfaceElevated,
            borderRadius: BorderRadius.circular(tokens.radiusControl),
            border: Border.all(color: tokens.dawnAccent.withValues(alpha: 0.6)),
          ),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              digits.isEmpty ? '—' : shown,
              style:
                  AppTheme.tabular(Theme.of(context).textTheme.headlineMedium)
                      .copyWith(
                        color: digits.isEmpty
                            ? tokens.textMuted
                            : tokens.textPrimary,
                      ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NumberPad extends StatelessWidget {
  const _NumberPad({
    required this.languageCode,
    required this.l10n,
    required this.canConfirm,
    required this.canEdit,
  });

  final String languageCode;
  final AppLocalizations l10n;
  final bool canConfirm;
  final bool canEdit;

  @override
  Widget build(BuildContext context) {
    final ChallengeCubit cubit = context.read<ChallengeCubit>();
    Widget digit(int value) => _PadKey(
      key: Key('challenge_math_digit_$value'),
      label: localizeDigits('$value', languageCode),
      onPressed: canEdit ? () => cubit.enterDigit(value) : null,
    );

    // Phone keypads read left to right in every language.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        children: <Widget>[
          for (final List<int> row in const <List<int>>[
            <int>[1, 2, 3],
            <int>[4, 5, 6],
            <int>[7, 8, 9],
          ])
            _PadRow(
              children: <Widget>[for (final int value in row) digit(value)],
            ),
          _PadRow(
            children: <Widget>[
              _PadKey(
                key: const Key('challenge_math_delete'),
                semanticsLabel: l10n.challengeMathDelete,
                icon: Icons.backspace_outlined,
                onPressed: canEdit ? cubit.deleteDigit : null,
              ),
              digit(0),
              _PadKey(
                key: const Key('challenge_math_confirm'),
                semanticsLabel: l10n.challengeMathConfirm,
                icon: Icons.check_rounded,
                emphasized: true,
                onPressed: canConfirm ? cubit.submitMathAnswer : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PadRow extends StatelessWidget {
  const _PadRow({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: _keyGap),
      child: Row(
        children: <Widget>[
          for (int i = 0; i < children.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: _keyGap),
            Expanded(child: children[i]),
          ],
        ],
      ),
    );
  }
}

class _PadKey extends StatelessWidget {
  const _PadKey({
    super.key,
    required this.onPressed,
    this.label,
    this.icon,
    this.semanticsLabel,
    this.emphasized = false,
  });

  final VoidCallback? onPressed;
  final String? label;
  final IconData? icon;
  final String? semanticsLabel;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final FajrDesignTokens tokens = FajrDesignTokens.of(context);
    final ButtonStyle style = ButtonStyle(
      backgroundColor: WidgetStateProperty.resolveWith(
        (Set<WidgetState> states) => states.contains(WidgetState.disabled)
            ? tokens.surface
            : emphasized
            ? tokens.emeraldSignal
            : tokens.surfaceElevated,
      ),
      foregroundColor: WidgetStateProperty.resolveWith(
        (Set<WidgetState> states) => states.contains(WidgetState.disabled)
            ? tokens.textMuted
            : emphasized
            ? tokens.canvas
            : tokens.textPrimary,
      ),
      side: WidgetStatePropertyAll<BorderSide>(
        BorderSide(color: tokens.borderSubtle),
      ),
      minimumSize: const WidgetStatePropertyAll<Size>(Size(48, _keyHeight)),
      padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
        EdgeInsets.zero,
      ),
    );
    final Widget content = label != null
        ? Text(
            label!,
            style: AppTheme.tabular(Theme.of(context).textTheme.headlineSmall),
          )
        : Icon(icon, size: 28);
    final Widget button = FilledButton(
      onPressed: onPressed,
      style: style,
      child: content,
    );
    return Semantics(
      container: true,
      button: true,
      enabled: onPressed != null,
      label: semanticsLabel ?? label,
      excludeSemantics: true,
      onTap: onPressed,
      child: button,
    );
  }
}
