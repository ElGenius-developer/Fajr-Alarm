import 'package:fajr_alarm/core/di/injection.dart';
import 'package:fajr_alarm/core/l10n/generated/app_localizations.dart';
import 'package:fajr_alarm/core/l10n/localized_digits.dart';
import 'package:fajr_alarm/features/settings_and_streak/presentation/cubit/other_prayers_stats_cubit.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// One line per non-Fajr prayer with strict or medium results.
class OtherPrayersStatsCard extends StatelessWidget {
  const OtherPrayersStatsCard({super.key, this.createCubit});

  final OtherPrayersStatsCubit Function()? createCubit;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<OtherPrayersStatsCubit>(
      create: (_) =>
          (createCubit?.call() ?? sl<OtherPrayersStatsCubit>())..load(),
      child: BlocBuilder<OtherPrayersStatsCubit, OtherPrayersStatsState>(
        builder: (context, state) {
          final l10n = AppLocalizations.of(context)!;
          return switch (state) {
            OtherPrayersStatsLoading() => const SizedBox.shrink(),
            OtherPrayersStatsFailed() => _StatsCard(
              lines: [l10n.otherPrayersStatsError],
            ),
            OtherPrayersStatsLoaded(:final summaries) => _StatsCard(
              lines: [
                if (summaries.isEmpty) l10n.otherPrayersStatsEmpty,
                for (final s in summaries)
                  l10n.otherPrayersStatsLine(
                    s.prayer.name,
                    localizeDigits('${s.completed}', l10n.localeName),
                    localizeDigits('${s.total}', l10n.localeName),
                  ),
              ],
            ),
          };
        },
      ),
    );
  }
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({required this.lines});

  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsetsDirectional.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                AppLocalizations.of(context)!.otherPrayersStatsTitle,
                style: theme.textTheme.titleMedium,
              ),
            ),
            for (final line in lines)
              Padding(
                padding: const EdgeInsetsDirectional.only(top: 12),
                child: Text(line, style: theme.textTheme.bodyMedium),
              ),
          ],
        ),
      ),
    );
  }
}
