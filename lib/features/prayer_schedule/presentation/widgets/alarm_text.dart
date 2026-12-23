import 'package:fajr_alarm/core/l10n/generated/app_localizations.dart';
import 'package:fajr_alarm/core/l10n/localized_digits.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_challenge.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_strictness.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/alarm_timing.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Order of the six alarms on screen: Jumuah sits next to Dhuhr.
const List<Prayer> prayerDisplayOrder = <Prayer>[
  Prayer.fajr,
  Prayer.dhuhr,
  Prayer.jumuah,
  Prayer.asr,
  Prayer.maghrib,
  Prayer.isha,
];

/// Localized wording of alarm values, with digits of the app language.
class AlarmText {
  AlarmText._(this.l10n, this.languageCode);

  factory AlarmText.of(BuildContext context) => AlarmText._(
    AppLocalizations.of(context)!,
    Localizations.localeOf(context).languageCode,
  );

  final AppLocalizations l10n;
  final String languageCode;

  String digits(String text) => localizeDigits(text, languageCode);

  String time(DateTime? at) =>
      at == null ? '--:--' : digits(DateFormat.jm(languageCode).format(at));

  String weekday(DateTime at) => DateFormat.EEEE(languageCode).format(at);

  String prayer(Prayer prayer) => switch (prayer) {
    Prayer.fajr => l10n.prayerFajr,
    Prayer.dhuhr => l10n.prayerDhuhr,
    Prayer.asr => l10n.prayerAsr,
    Prayer.maghrib => l10n.prayerMaghrib,
    Prayer.isha => l10n.prayerIsha,
    Prayer.jumuah => l10n.prayerJumuah,
  };

  String prayers(List<Prayer> list) =>
      list.map(prayer).reduce((String a, String b) => l10n.prayerPair(a, b));

  String strictness(AlarmStrictness value) => switch (value) {
    AlarmStrictness.light => l10n.strictnessLight,
    AlarmStrictness.medium => l10n.strictnessMedium,
    AlarmStrictness.strict => l10n.strictnessStrict,
  };

  String challenge(AlarmChallenge? value) => switch (value) {
    AlarmChallenge.photo => l10n.challengeChoicePhoto,
    AlarmChallenge.barcode => l10n.challengeChoiceBarcode,
    AlarmChallenge.math => l10n.challengeChoiceMath,
    null => l10n.challengeChoiceNone,
  };

  String rule(AlarmTiming timing) => digits(switch (timing) {
    FixedTime() => l10n.ruleFixed,
    RelativeToAdhan(:final direction, :final minutes) => switch (direction) {
      AdhanOffsetDirection.at => l10n.ruleAtAdhan,
      AdhanOffsetDirection.before => l10n.ruleBeforeAdhan(minutes),
      AdhanOffsetDirection.after => l10n.ruleAfterAdhan(minutes),
    },
  });
}
