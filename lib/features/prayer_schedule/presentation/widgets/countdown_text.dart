import 'dart:async';

import 'package:fajr_alarm/core/theme/app_theme.dart';
import 'package:fajr_alarm/features/prayer_schedule/presentation/widgets/alarm_text.dart';
import 'package:material_ui/material_ui.dart';

/// Time left until [endsAt]. Ticks on its own so nothing else rebuilds.
class CountdownText extends StatefulWidget {
  const CountdownText({
    super.key,
    required this.endsAt,
    required this.now,
    this.style,
  });

  final DateTime endsAt;
  final DateTime Function() now;
  final TextStyle? style;

  @override
  State<CountdownText> createState() => _CountdownTextState();
}

class _CountdownTextState extends State<CountdownText> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Duration left = widget.endsAt.difference(widget.now());
    // Rounded up, so the last second reads 0:01 rather than 0:00.
    final int seconds = left.isNegative
        ? 0
        : (left.inMilliseconds / Duration.millisecondsPerSecond).ceil();
    final String minutesAndSeconds =
        '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
    return Text(
      AlarmText.of(context).digits(minutesAndSeconds),
      textDirection: TextDirection.ltr,
      style: AppTheme.tabular(widget.style),
    );
  }
}
