import 'dart:async';

import 'package:fajr_alarm/features/alarm_ringing/domain/repositories/ring_session_repository.dart';
import 'package:fajr_alarm/features/prayer_schedule/domain/entities/prayer.dart';
import 'package:material_ui/material_ui.dart';

/// Keeps a medium alarm silent while [child] is on screen. The hold is renewed
/// every minute, so if the app dies the alarm rings again on its own; leaving
/// the screen or the app reports it at once.
class ChallengeSessionHold extends StatefulWidget {
  const ChallengeSessionHold({
    super.key,
    required this.sessions,
    required this.prayer,
    required this.scheduledAt,
    required this.child,
  });

  static const Duration renewEvery = Duration(minutes: 1);

  final RingSessionRepository sessions;
  final Prayer prayer;
  final DateTime scheduledAt;
  final Widget child;

  @override
  State<ChallengeSessionHold> createState() => _ChallengeSessionHoldState();
}

class _ChallengeSessionHoldState extends State<ChallengeSessionHold> {
  late final AppLifecycleListener _lifecycle;
  Timer? _renewal;

  @override
  void initState() {
    super.initState();
    // A permission dialog only makes the app inactive, so it does not count as
    // leaving.
    _lifecycle = AppLifecycleListener(onHide: _leave, onShow: _hold);
    _hold();
  }

  void _hold() {
    _renewal?.cancel();
    _renewal = Timer.periodic(ChallengeSessionHold.renewEvery, (_) => _send());
    _send();
  }

  void _send() => unawaited(
    widget.sessions.holdForChallenge(
      prayer: widget.prayer,
      scheduledAt: widget.scheduledAt,
    ),
  );

  void _leave() {
    _renewal?.cancel();
    unawaited(
      widget.sessions.leaveChallenge(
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
