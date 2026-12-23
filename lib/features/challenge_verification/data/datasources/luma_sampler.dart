import 'dart:typed_data';

import 'package:fajr_alarm/features/challenge_verification/domain/entities/luma_grid.dart';

const int lumaSampleStep = 8;

/// Samples every [lumaSampleStep]th pixel of a Y plane, or of a BGRA8888 buffer
/// when [isBgra]. Returns null if the buffer does not match its dimensions.
LumaGrid? sampleLuma({
  required Uint8List bytes,
  required int width,
  required int height,
  required int bytesPerRow,
  required bool isBgra,
}) {
  if (width <= 0 || height <= 0) return null;
  final int pixelBytes = isBgra ? 4 : 1;
  final int columns = (width - 1) ~/ lumaSampleStep + 1;
  final int rows = (height - 1) ~/ lumaSampleStep + 1;
  final int end =
      (rows - 1) * lumaSampleStep * bytesPerRow +
      (columns - 1) * lumaSampleStep * pixelBytes +
      pixelBytes;
  if (bytesPerRow < width * pixelBytes || bytes.length < end) return null;

  final Uint8List samples = Uint8List(columns * rows);
  for (int row = 0; row < rows; row++) {
    final int rowStart = row * lumaSampleStep * bytesPerRow;
    for (int column = 0; column < columns; column++) {
      final int offset = rowStart + column * lumaSampleStep * pixelBytes;
      samples[row * columns + column] = isBgra
          // Rec. 601 weights scaled by 256.
          ? (29 * bytes[offset] +
                    150 * bytes[offset + 1] +
                    77 * bytes[offset + 2]) >>
                8
          : bytes[offset];
    }
  }
  return LumaGrid(width: columns, height: rows, samples: samples);
}
