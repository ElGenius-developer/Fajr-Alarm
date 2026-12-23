import 'dart:async';

import 'package:fajr_alarm/features/settings_and_streak/domain/usecases/get_other_prayer_summaries_usecase.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

sealed class OtherPrayersStatsState {
  const OtherPrayersStatsState();
}

final class OtherPrayersStatsLoading extends OtherPrayersStatsState {
  const OtherPrayersStatsLoading();
}

final class OtherPrayersStatsLoaded extends OtherPrayersStatsState {
  const OtherPrayersStatsLoaded(this.summaries);

  final List<PrayerHistorySummary> summaries;
}

final class OtherPrayersStatsFailed extends OtherPrayersStatsState {
  const OtherPrayersStatsFailed();
}

class OtherPrayersStatsCubit extends Cubit<OtherPrayersStatsState> {
  OtherPrayersStatsCubit(this._getSummaries)
    : super(const OtherPrayersStatsLoading()) {
    _changes = _getSummaries.changes.listen((_) => load());
  }

  final GetOtherPrayerSummariesUseCase _getSummaries;
  late final StreamSubscription<void> _changes;

  Future<void> load() async {
    final result = await _getSummaries();
    if (isClosed) return;
    emit(
      result.fold(
        (_) => const OtherPrayersStatsFailed(),
        OtherPrayersStatsLoaded.new,
      ),
    );
  }

  @override
  Future<void> close() async {
    await _changes.cancel();
    return super.close();
  }
}
