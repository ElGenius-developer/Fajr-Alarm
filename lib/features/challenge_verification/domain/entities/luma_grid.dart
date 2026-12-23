import 'dart:typed_data';

/// Brightness (0-255) of a camera frame sampled on a regular grid, row by row.
class LumaGrid {
  LumaGrid({
    required this.width,
    required this.height,
    required Uint8List samples,
  }) : assert(width > 0 && height > 0 && samples.length == width * height),
       samples = samples.asUnmodifiableView();

  final int width;
  final int height;
  final Uint8List samples;
}
