/// Proof-of-Action challenge attached to a strict or medium prayer alarm.
enum AlarmChallenge {
  photo,
  barcode,
  math;

  /// Challenge given to an alarm raised from light when the user picked none.
  static const AlarmChallenge backup = math;
}
