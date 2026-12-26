import 'dart:async';

import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/ring_session_repository.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:material_ui/material_ui.dart';

/// Keeps a medium alarm silent while [child] is on screen. The hold is renewed
/// every minute, so if the app dies the alarm rings again on its own; leaving
/// the screen or the app reports it at once. Before each renewal the alarm
/// takes back the lead of its merged group, which the hold needs.
class ChallengeSessionHold extends StatefulWidget {
  const ChallengeSessionHold({
    super.key,
    required this.sessions,
    required this.prayer,
    required this.scheduledAt,
    required this.child,
    this.claimLead,
  });

  static const Duration renewEvery = Duration(minutes: 1);

  /// Null for an alarm that needs no hold.
  final RingSessionRepository? sessions;
  final Prayer prayer;
  final DateTime scheduledAt;
  final Widget child;
  final Future<void> Function()? claimLead;

  @override
  State<ChallengeSessionHold> createState() => _ChallengeSessionHoldState();
}

class _ChallengeSessionHoldState extends State<ChallengeSessionHold> {
  late final AppLifecycleListener _lifecycle;
  Timer? _renewal;
  bool _isHeld = false;

  @override
  void initState() {
    super.initState();
    // A permission dialog only makes the app inactive, so it does not count as
    // leaving.
    _lifecycle = AppLifecycleListener(onHide: _leave, onShow: _hold);
    _hold();
  }

  void _hold() {
    _isHeld = true;
    _renewal?.cancel();
    _renewal = Timer.periodic(
      ChallengeSessionHold.renewEvery,
      (_) => unawaited(_send()),
    );
    unawaited(_send());
  }

  Future<void> _send() async {
    final Future<void> Function()? claim = widget.claimLead;
    if (claim != null) {
      await claim();
      // The screen or the app may have been left meanwhile.
      if (!mounted || !_isHeld) return;
    }
    await widget.sessions?.holdForChallenge(
      prayer: widget.prayer,
      scheduledAt: widget.scheduledAt,
    );
  }

  void _leave() {
    _isHeld = false;
    _renewal?.cancel();
    final RingSessionRepository? sessions = widget.sessions;
    if (sessions == null) return;
    unawaited(
      sessions.leaveChallenge(
        prayer: widget.prayer,
        scheduledAt: widget.scheduledAt,
      ),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _leave();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
