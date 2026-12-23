import 'package:fajr_alarm/core/theme/app_theme.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/fixed_time_warning.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer_alarm.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/usecases/preview_prayer_alarms_usecase.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/bloc/prayer_alarms_cubit.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/bloc/prayer_alarms_state.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/alarm_failure_message.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/alarm_text.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/challenge_row_body.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/expandable_sheet_row.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/notice_box.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/prayer_switch.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/ring_steps.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/strictness_bars.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/strictness_row_body.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/time_row_body.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the settings of one alarm over the list.
Future<void> showAlarmSheet(BuildContext context, Prayer prayer) {
  final PrayerAlarmsCubit cubit = context.read<PrayerAlarmsCubit>();
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => BlocProvider<PrayerAlarmsCubit>.value(
      value: cubit,
      child: AlarmSheet(prayer: prayer),
    ),
  );
}

enum _SheetRow { time, strictness, challenge }

class AlarmSheet extends StatefulWidget {
  const AlarmSheet({super.key, required this.prayer});

  final Prayer prayer;

  @override
  State<AlarmSheet> createState() => _AlarmSheetState();
}

class _AlarmSheetState extends State<AlarmSheet> {
  _SheetRow? _open = _SheetRow.time;

  void _toggle(_SheetRow row) =>
      setState(() => _open = _open == row ? null : row);

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PrayerAlarmsCubit, PrayerAlarmsState>(
      builder: (BuildContext context, PrayerAlarmsState state) {
        final PrayerAlarmsCubit cubit = context.read<PrayerAlarmsCubit>();
        final PrayerAlarm alarm = state.alarmOf(widget.prayer);
        final AlarmPreview preview = cubit.previewOf(widget.prayer);
        final Widget? timeWarning = _fixedTimeWarning(
          AlarmText.of(context),
          preview,
        );
        return SingleChildScrollView(
          padding: EdgeInsetsDirectional.fromSTEB(
            20,
            0,
            20,
            24 + MediaQuery.viewPaddingOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _Header(alarm: alarm, preview: preview),
              ..._notices(context, state, timeWarning),
              ..._rows(context, alarm, preview, timeWarning),
              Divider(
                color: FajrDesignTokens.of(context).borderSubtle,
                height: 1,
              ),
              const SizedBox(height: 14),
              RingSteps(strictness: alarm.strictness, ringAt: preview.ringAt),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _notices(
    BuildContext context,
    PrayerAlarmsState state,
    Widget? timeWarning,
  ) {
    final AlarmText text = AlarmText.of(context);
    final List<Prayer> close = context.read<PrayerAlarmsCubit>().closeTo(
      widget.prayer,
    );
    final bool isLocked =
        widget.prayer == Prayer.fajr && (state.board?.isFajrLocked ?? false);
    final failure = state.actionFailure;
    final List<Widget> notices = <Widget>[
      if (isLocked)
        NoticeBox(
          icon: Icons.lock_clock,
          text: text.digits(text.l10n.homeFajrLocked),
        ),
      if (failure != null)
        NoticeBox(
          icon: Icons.error_outline,
          text: alarmFailureMessage(text, failure),
        ),
      if (timeWarning != null && _open != _SheetRow.time) timeWarning,
      if (close.isNotEmpty)
        NoticeBox(
          icon: Icons.warning_amber,
          text: text.digits(text.l10n.warnCloseAlarms(text.prayers(close))),
        ),
    ];
    return <Widget>[
      for (final Widget notice in notices)
        Padding(
          padding: const EdgeInsetsDirectional.only(bottom: 10),
          child: notice,
        ),
    ];
  }

  List<Widget> _rows(
    BuildContext context,
    PrayerAlarm alarm,
    AlarmPreview preview,
    Widget? timeWarning,
  ) {
    final AlarmText text = AlarmText.of(context);
    return <Widget>[
      ExpandableSheetRow(
        key: const Key('sheet_time_row'),
        title: text.l10n.sheetTimeRow,
        summary: text.rule(alarm.timing),
        isExpanded: _open == _SheetRow.time,
        onTap: () => _toggle(_SheetRow.time),
        child: TimeRowBody(
          alarm: alarm,
          ringAt: preview.ringAt,
          warning: timeWarning,
        ),
      ),
      ExpandableSheetRow(
        key: const Key('sheet_strictness_row'),
        title: text.l10n.sheetStrictnessRow,
        summary: text.strictness(alarm.strictness),
        leadingSummary: Padding(
          padding: const EdgeInsetsDirectional.only(end: 6),
          child: StrictnessBars(alarm.strictness),
        ),
        isExpanded: _open == _SheetRow.strictness,
        onTap: () => _toggle(_SheetRow.strictness),
        child: StrictnessRowBody(alarm: alarm),
      ),
      ExpandableSheetRow(
        key: const Key('sheet_challenge_row'),
        title: text.l10n.sheetChallengeRow,
        summary: text.challenge(alarm.challenge),
        isExpanded: _open == _SheetRow.challenge,
        onTap: () => _toggle(_SheetRow.challenge),
        child: ChallengeRowBody(alarm: alarm),
      ),
    ];
  }

  Widget? _fixedTimeWarning(AlarmText text, AlarmPreview preview) {
    final FixedTimeWarning? warning = preview.warning;
    if (warning == null) return null;
    final String name = text.prayer(widget.prayer);
    final String message = switch (warning) {
      FixedTimeWarning.moreThanOneHourBeforeAdhan => text.l10n.warnBeforeAdhan(
        name,
        text.time(preview.adhanAt),
      ),
      FixedTimeWarning.afterPrayerWindow => text.l10n.warnAfterPrayerTime(
        name,
        switch (widget.prayer) {
          Prayer.fajr => text.l10n.windowEndSunrise,
          Prayer.dhuhr || Prayer.jumuah => text.l10n.windowEndAsr,
          Prayer.asr => text.l10n.windowEndMaghrib,
          Prayer.maghrib => text.l10n.windowEndIsha,
          Prayer.isha => text.l10n.windowEndFajr,
        },
        text.time(preview.windowEnd),
      ),
    };
    return NoticeBox(
      icon: Icons.warning_amber,
      text: '$message ${text.l10n.warnStillRings}',
    );
  }
}

/// Name, switch, ring time and adhan time.
class _Header extends StatelessWidget {
  const _Header({required this.alarm, required this.preview});

  final PrayerAlarm alarm;
  final AlarmPreview preview;

  @override
  Widget build(BuildContext context) {
    final AlarmText text = AlarmText.of(context);
    final FajrDesignTokens tokens = FajrDesignTokens.of(context);
    final TextTheme textTheme = Theme.of(context).textTheme;
    final String name = text.prayer(alarm.prayer);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  text.l10n.alarmTitle(name),
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            PrayerSwitch(
              key: const Key('sheet_alarm_switch'),
              value: alarm.isEnabled,
              label: text.l10n.alarmSwitchLabel(name),
              onChanged: (bool on) => context
                  .read<PrayerAlarmsCubit>()
                  .setEnabled(alarm.prayer, isEnabled: on),
            ),
          ],
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            text.time(preview.ringAt),
            key: const Key('sheet_ring_time'),
            style: AppTheme.tabular(textTheme.displayMedium).copyWith(
              fontWeight: FontWeight.w700,
              color: alarm.isEnabled
                  ? tokens.textPrimary
                  : tokens.textSecondary,
            ),
          ),
        ),
        Text(
          text.l10n.sheetAdhanAt(text.time(preview.adhanAt)),
          style: textTheme.bodyMedium,
        ),
        const SizedBox(height: 10),
      ],
    );
  }
}
