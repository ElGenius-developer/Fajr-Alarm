import 'dart:async';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/luma_grid.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/repositories/light_check_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';

/// A 40x40 sample grid whose value at each position comes from [luma].
LumaGrid gridOf(int Function(int x, int y) luma) => LumaGrid(
  width: 40,
  height: 40,
  samples: Uint8List.fromList(<int>[
    for (int y = 0; y < 40; y++)
      for (int x = 0; x < 40; x++) luma(x, y),
  ]),
);

LumaGrid flatGrid(int value) => gridOf((_, _) => value);

class FakeLightCheckRepository implements LightCheckRepository {
  StreamController<Either<Failure, LumaGrid>>? _controller;
  int watchCount = 0;
  int releaseCount = 0;

  bool get isWatching => _controller?.hasListener ?? false;

  @override
  Stream<Either<Failure, LumaGrid>> watchLuma() {
    watchCount++;
    final StreamController<Either<Failure, LumaGrid>> controller =
        StreamController<Either<Failure, LumaGrid>>(
          sync: true,
          // Async like the real source: a null cancel future belongs to the
          // root zone, which fake time never runs.
          onCancel: () async => releaseCount++,
        );
    _controller = controller;
    return controller.stream;
  }

  void frames(LumaGrid grid, {int count = 5}) {
    for (int i = 0; i < count; i++) {
      final StreamController<Either<Failure, LumaGrid>> controller =
          _controller!;
      if (!controller.hasListener) return;
      controller.add(Right<Failure, LumaGrid>(grid));
    }
  }

  void fail(Failure failure) =>
      _controller!.add(Left<Failure, LumaGrid>(failure));

  Future<void> end() => _controller!.close();
}

class FakePlane extends Fake implements Plane {
  FakePlane({required this.bytes, required this.bytesPerRow});

  @override
  final Uint8List bytes;

  @override
  final int bytesPerRow;
}

class FakeCameraImage extends Fake implements CameraImage {
  FakeCameraImage({
    required this.width,
    required this.height,
    required this.planes,
  });

  /// An evenly lit Y-plane frame.
  factory FakeCameraImage.yPlane(int value) => FakeCameraImage(
    width: 32,
    height: 32,
    planes: <Plane>[
      FakePlane(
        bytes: Uint8List(32 * 32)..fillRange(0, 32 * 32, value),
        bytesPerRow: 32,
      ),
    ],
  );

  @override
  final int width;

  @override
  final int height;

  @override
  final List<Plane> planes;
}

class FakeCameraController extends Fake implements CameraController {
  Object? initializeError;
  Object? exposureError;
  Completer<void>? initializeGate;
  void Function(CameraImage image)? onImage;
  ExposureMode? exposureMode;
  int disposeCount = 0;
  int stopStreamCount = 0;

  @override
  CameraValue get value => const CameraValue.uninitialized(
    CameraDescription(
      name: 'back',
      lensDirection: CameraLensDirection.back,
      sensorOrientation: 90,
    ),
  ).copyWith(isStreamingImages: onImage != null);

  @override
  Future<void> initialize() async {
    await initializeGate?.future;
    if (initializeError case final Object error) throw error;
  }

  @override
  Future<void> startImageStream(onLatestImageAvailable onAvailable) async {
    onImage = onAvailable;
  }

  @override
  Future<void> stopImageStream() async {
    stopStreamCount++;
    onImage = null;
  }

  @override
  Future<void> setExposureMode(ExposureMode mode) async {
    if (exposureError case final Object error) throw error;
    exposureMode = mode;
  }

  @override
  Future<void> dispose() async => disposeCount++;
}
