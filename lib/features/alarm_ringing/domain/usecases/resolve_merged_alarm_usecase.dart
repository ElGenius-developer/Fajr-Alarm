import 'package:fajr_alarm/features/alarm_ringing/domain/entities/active_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/alarm_trigger.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/entities/due_occurrence.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/merged_alarm_repository.dart';
import 'package:fajr_alarm/features/alarm_ringing/domain/rules/merge_rules.dart';

/// Merges every due alarm into one ring (FR-09).
class ResolveMergedAlarmUseCase {
  const ResolveMergedAlarmUseCase(this._alarms);

  final MergedAlarmRepository _alarms;

  /// The lead of the group [arriving] belongs to, with the members absorbed
  /// into it. With an [openChallenge] that one leads and whatever outranks it
  /// is left alone. [ended] alarms take no part.
  ///
  /// Returns [arriving] itself when nothing can be merged safely, so it rings.
  Future<AlarmTrigger> call(
    AlarmTrigger arriving, {
    DueOccurrence? openChallenge,
    AlarmTrigger? ended,
  }) async {
    if (arriving.isDryRun) return arriving;
    if (openChallenge != null) await claimLead(openChallenge);
    final List<ActiveOccurrence>? all = await _readReal();
    if (all == null) return arriving;
    final List<ActiveOccurrence> leads = <ActiveOccurrence>[
      for (final ActiveOccurrence a in all)
        if (!(ended?.covers(_asTrigger(a.occurrence)) ?? false)) a,
    ];
    // Only what native code holds as due is ever silenced into a group.
    final DueOccurrence? incoming = leads
        .expand(_groupOf)
        .where((DueOccurrence o) => _isNamedBy(arriving, o))
        .firstOrNull;
    if (incoming == null) return arriving;
    final DueOccurrence lead =
        openChallenge ?? leadOf(leads.map((a) => a.occurrence));
    final ActiveOccurrence? held = _find(leads, lead);
    // Native code absorbs nothing into an alarm it does not hold as due.
    if (held == null) return arriving;
    final List<DueOccurrence>? merged = await _absorbInto(
      held,
      leads,
      openChallenge,
    );
    if (merged == null) return arriving;
    return AlarmTrigger(
      isDryRun: false,
      snoozeUsed:
          held.snoozeUsed ||
          lead.isSameOccurrence(incoming) && arriving.snoozeUsed,
      prayer: lead.prayer,
      scheduledAt: lead.scheduledAt,
      strictness: lead.strictness,
      merged: merged,
    );
  }

  /// Every member of [held] after absorbing the other due alarms, or null when
  /// one of them cannot be absorbed.
  Future<List<DueOccurrence>?> _absorbInto(
    ActiveOccurrence held,
    List<ActiveOccurrence> due,
    DueOccurrence? openChallenge,
  ) async {
    final DueOccurrence lead = held.occurrence;
    final List<DueOccurrence> merged = <DueOccurrence>[...held.merged];
    for (final ActiveOccurrence other in due) {
      final DueOccurrence member = other.occurrence;
      if (member.isSameOccurrence(lead) ||
          openChallenge != null && outranks(member, openChallenge)) {
        continue;
      }
      final result = await _alarms.absorb(member: member, lead: lead);
      if (result.isLeft()) return null;
      merged.addAll(_groupOf(other));
    }
    return merged..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
  }

  /// Makes [open], the alarm on screen, lead again when native code, which
  /// cannot see every screen, made it a member of one that does not outrank it
  /// (FR-9.2).
  Future<void> claimLead(DueOccurrence open) async {
    final ActiveOccurrence? holder = (await _readReal() ?? const [])
        .where((a) => a.merged.any(open.isSameOccurrence))
        .firstOrNull;
    if (holder == null || outranks(holder.occurrence, open)) return;
    // Absorbing a lead into its own member swaps their roles.
    await _alarms.absorb(member: holder.occurrence, lead: open);
  }

  /// Every other alarm ringing as one with [own]: its members, or its lead and
  /// that one's members when [own] is a member itself.
  Future<List<DueOccurrence>> othersRingingWith(DueOccurrence own) async {
    final ActiveOccurrence? holder = (await _readReal() ?? const [])
        .where((a) => _groupOf(a).any(own.isSameOccurrence))
        .firstOrNull;
    return <DueOccurrence>[
      if (holder != null)
        for (final DueOccurrence o in _groupOf(holder))
          if (!o.isSameOccurrence(own)) o,
    ];
  }

  /// False only when native code can be read and no longer holds [trigger].
  Future<bool> mayBeDue(AlarmTrigger trigger) async {
    final List<ActiveOccurrence>? due = await _readReal();
    return due == null ||
        due.expand(_groupOf).any((o) => _isNamedBy(trigger, o));
  }

  Future<bool> isSnoozed(DueOccurrence occurrence) async =>
      _find(await _readReal() ?? const [], occurrence)?.state ==
      ActiveAlarmState.snoozed;

  /// The members native code holds under [lead].
  Future<List<DueOccurrence>> membersOf(DueOccurrence lead) async {
    final List<ActiveOccurrence> due = await _readReal() ?? const [];
    return _find(due, lead)?.merged ?? const <DueOccurrence>[];
  }

  /// Due alarms that are not part of another, empty when they cannot be read.
  Future<List<DueOccurrence>> unmerged() async => <DueOccurrence>[
    for (final ActiveOccurrence a in await _readReal() ?? const [])
      a.occurrence,
  ];

  Future<List<ActiveOccurrence>?> _readReal() async {
    final result = await _alarms.readDue();
    return result.fold(
      (_) => null,
      (List<ActiveOccurrence> due) => <ActiveOccurrence>[
        for (final ActiveOccurrence a in due)
          if (!a.isDryRun) a,
      ],
    );
  }

  /// A trigger without a time means the due one of its prayer.
  bool _isNamedBy(AlarmTrigger trigger, DueOccurrence occurrence) =>
      occurrence.prayer == trigger.prayer &&
      (trigger.scheduledAt == null ||
          trigger.scheduledAt == occurrence.scheduledAt);

  Iterable<DueOccurrence> _groupOf(ActiveOccurrence lead) => <DueOccurrence>[
    lead.occurrence,
    ...lead.merged,
  ];

  ActiveOccurrence? _find(
    List<ActiveOccurrence> leads,
    DueOccurrence occurrence,
  ) =>
      leads.where((a) => a.occurrence.isSameOccurrence(occurrence)).firstOrNull;

  AlarmTrigger _asTrigger(DueOccurrence occurrence) => AlarmTrigger(
    isDryRun: false,
    snoozeUsed: false,
    prayer: occurrence.prayer,
    scheduledAt: occurrence.scheduledAt,
    strictness: occurrence.strictness,
  );
}
