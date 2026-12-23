import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/alarm_text.dart';

String alarmFailureMessage(AlarmText text, Failure failure) =>
    switch (failure) {
      LockWindowFailure() => text.digits(text.l10n.homeFajrLocked),
      AlarmActiveFailure() => text.l10n.homeAlarmActiveLocked,
      _ => text.l10n.commonErrorGeneric,
    };
