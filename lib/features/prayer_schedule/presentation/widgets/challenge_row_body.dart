import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_challenge.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/bloc/prayer_alarms_cubit.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/bloc/prayer_alarms_edits.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/alarm_text.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/choice_tile.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// The challenges this alarm may use; a light alarm has none.
class ChallengeRowBody extends StatelessWidget {
  const ChallengeRowBody({super.key, required this.alarm});

  final PrayerAlarm alarm;

  @override
  Widget build(BuildContext context) {
    final AlarmText text = AlarmText.of(context);
    final TextTheme textTheme = Theme.of(context).textTheme;
    if (alarm.challenge == null) {
      return Text(text.l10n.sheetLightNoChallenge, style: textTheme.bodyMedium);
    }
    final PrayerAlarmsCubit cubit = context.read<PrayerAlarmsCubit>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final AlarmChallenge choice in AlarmChallenge.values)
          if (alarm.prayer != Prayer.fajr || choice != AlarmChallenge.math)
            ChoiceTile(
              key: Key('sheet_challenge_${choice.name}'),
              title: text.challenge(choice),
              hint: switch (choice) {
                AlarmChallenge.photo => text.l10n.challengeChoicePhotoHint,
                AlarmChallenge.barcode => text.l10n.challengeChoiceBarcodeHint,
                AlarmChallenge.math => text.l10n.challengeChoiceMathHint,
              },
              isSelected: alarm.challenge == choice,
              onTap: () => cubit.setChallenge(alarm.prayer, choice),
            ),
        if (alarm.challenge != AlarmChallenge.math)
          Text(text.l10n.sheetMathFallback, style: textTheme.bodySmall),
      ],
    );
  }
}
