/// Light Check limits (SRS FR-11.3). Provisional until tuned on a real phone.
class LightThresholds {
  const LightThresholds({
    this.minMedianLuma = defaultMinMedianLuma,
    this.minLitCellLuma = defaultMinLitCellLuma,
    this.minLitCellShare = defaultMinLitCellShare,
    this.gridColumns = defaultGridColumns,
    this.gridRows = defaultGridRows,
    this.framesPerCheck = defaultFramesPerCheck,
  });

  static const int defaultMinMedianLuma = 60;
  static const int defaultMinLitCellLuma = 40;
  static const double defaultMinLitCellShare = 0.70;
  static const int defaultGridColumns = 4;
  static const int defaultGridRows = 4;
  static const int defaultFramesPerCheck = 5;

  final int minMedianLuma;

  /// Mean luma at which one cell of the frame counts as lit.
  final int minLitCellLuma;

  final double minLitCellShare;
  final int gridColumns;
  final int gridRows;
  final int framesPerCheck;
}
