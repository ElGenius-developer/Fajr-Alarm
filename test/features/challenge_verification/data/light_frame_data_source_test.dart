import 'dart:async';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/challenge_verification/data/datasources/light_frame_data_source.dart';
import 'package:fajr_alarm/features/challenge_verification/data/datasources/luma_sampler.dart';
import 'package:fajr_alarm/features/challenge_verification/data/repositories/light_check_repository_impl.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/luma_grid.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';

import '../support/light_fakes.dart';

const CameraDescription _front = CameraDescription(
  name: 'front',
  lensDirection: CameraLensDirection.front,
  sensorOrientation: 270,
);
const CameraDescription _back = CameraDescription(
  name: 'back',
  lensDirection: CameraLensDirection.back,
  sensorOrientation: 90,
);

void main() {
  group('sampleLuma', () {
    test('skips the row padding of a Y plane', () {
      const int width = 16;
      const int stride = 24;
      final Uint8List bytes = Uint8List(stride * 16)
        ..fillRange(0, stride * 16, 255);
      for (int y = 0; y < 16; y++) {
        bytes.fillRange(y * stride, y * stride + width, 30);
      }

      final LumaGrid grid = sampleLuma(
        bytes: bytes,
        width: width,
        height: 16,
        bytesPerRow: stride,
        isBgra: false,
      )!;

      expect((grid.width, grid.height), (2, 2));
      expect(grid.samples, <int>[30, 30, 30, 30]);
    });

    test('accepts a last row without padding', () {
      final LumaGrid? grid = sampleLuma(
        bytes: Uint8List(24 * 8 + 9),
        width: 9,
        height: 9,
        bytesPerRow: 24,
        isBgra: false,
      );

      expect(grid?.samples, hasLength(4));
    });

    for (final (String colour, List<int> bgra, int luma)
        in <(String, List<int>, int)>[
          ('blue', <int>[255, 0, 0, 255], 28),
          ('green', <int>[0, 255, 0, 255], 149),
          ('red', <int>[0, 0, 255, 255], 76),
          ('white', <int>[255, 255, 255, 255], 255),
        ]) {
      test('weights a $colour BGRA pixel as luma $luma', () {
        final LumaGrid grid = sampleLuma(
          bytes: Uint8List.fromList(bgra),
          width: 1,
          height: 1,
          bytesPerRow: 4,
          isBgra: true,
        )!;

        expect(grid.samples, <int>[luma]);
      });
    }

    for (final (String name, int length, int width) in <(String, int, int)>[
      ('a truncated buffer', 10, 16),
      ('an empty frame', 0, 0),
    ]) {
      test('rejects $name', () {
        expect(
          sampleLuma(
            bytes: Uint8List(length),
            width: width,
            height: 16,
            bytesPerRow: 16,
            isBgra: false,
          ),
          isNull,
        );
      });
    }
  });

  group('LightFrameDataSource', () {
    late FakeCameraController camera;
    late List<CameraDescription> cameras;
    CameraDescription? opened;

    setUp(() {
      camera = FakeCameraController();
      cameras = <CameraDescription>[_front, _back];
      opened = null;
    });

    LightFrameDataSource source() => LightFrameDataSource(
      discoverCameras: () async => cameras,
      createController: (CameraDescription description) {
        opened = description;
        return camera;
      },
      isBgra: false,
    );

    test('opens the back camera', () {
      fakeAsync((FakeAsync async) {
        source().frames().listen((_) {});
        async.flushMicrotasks();

        expect(opened, _back);
      });
    });

    test('drops frames during the warm-up, then locks exposure', () {
      fakeAsync((FakeAsync async) {
        final List<LumaGrid> grids = <LumaGrid>[];
        source().frames().listen(grids.add);
        async.flushMicrotasks();

        async.elapse(const Duration(milliseconds: 999));
        camera.onImage!(FakeCameraImage.yPlane(100));
        async.flushMicrotasks();
        expect(grids, isEmpty);
        expect(camera.exposureMode, isNull);

        async.elapse(const Duration(milliseconds: 1));
        camera.onImage!(FakeCameraImage.yPlane(100));
        async.flushMicrotasks();

        expect(camera.exposureMode, ExposureMode.locked);
        expect(grids.single.samples, everyElement(100));
      });
    });

    test('keeps measuring when exposure lock is unsupported', () {
      fakeAsync((FakeAsync async) {
        camera.exposureError = CameraException('unsupported', null);
        final List<LumaGrid> grids = <LumaGrid>[];
        source().frames().listen(grids.add);
        async.elapse(const Duration(seconds: 1));

        camera.onImage!(FakeCameraImage.yPlane(100));
        async.flushMicrotasks();

        expect(grids, hasLength(1));
      });
    });

    test('ignores a frame without planes', () {
      fakeAsync((FakeAsync async) {
        final List<LumaGrid> grids = <LumaGrid>[];
        source().frames().listen(grids.add);
        async.elapse(const Duration(seconds: 1));

        camera.onImage!(
          FakeCameraImage(width: 32, height: 32, planes: <Plane>[]),
        );
        async.flushMicrotasks();

        expect(grids, isEmpty);
      });
    });

    test('releases the camera and preview when cancelled', () {
      fakeAsync((FakeAsync async) {
        final LightFrameDataSource dataSource = source();
        final StreamSubscription<LumaGrid> subscription = dataSource
            .frames()
            .listen((_) {});
        async.flushMicrotasks();
        expect(dataSource.preview.value, camera);

        unawaited(subscription.cancel());
        async.flushMicrotasks();

        expect(dataSource.preview.value, isNull);
        expect(camera.stopStreamCount, 1);
        expect(camera.disposeCount, 1);
        expect(async.pendingTimers, isEmpty);
      });
    });

    test('disposes a camera that finishes starting after cancel', () {
      fakeAsync((FakeAsync async) {
        camera.initializeGate = Completer<void>();
        final LightFrameDataSource dataSource = source();
        final StreamSubscription<LumaGrid> subscription = dataSource
            .frames()
            .listen((_) {});
        async.flushMicrotasks();
        unawaited(subscription.cancel());

        camera.initializeGate!.complete();
        async.flushMicrotasks();

        expect(camera.disposeCount, 1);
        expect(camera.onImage, isNull);
        expect(dataSource.preview.value, isNull);
      });
    });

    Future<Failure?> firstFailure(LightFrameDataSource dataSource) async {
      final Either<Failure, LumaGrid> first = await LightCheckRepositoryImpl(
        dataSource,
      ).watchLuma().first;
      return first.getLeft().toNullable();
    }

    for (final String code in <String>[
      'CameraAccessDenied',
      'CameraAccessDeniedWithoutPrompt',
      'CameraAccessRestricted',
    ]) {
      test('reports $code as a permission failure', () async {
        camera.initializeError = CameraException(code, null);

        expect(await firstFailure(source()), isA<PermissionFailure>());
        expect(camera.disposeCount, 1);
      });
    }

    test('reports other camera errors as a camera failure', () async {
      camera.initializeError = CameraException('boom', null);

      expect(await firstFailure(source()), isA<CameraFailure>());
    });

    test('reports a device without a camera as a camera failure', () async {
      cameras = <CameraDescription>[];

      expect(await firstFailure(source()), isA<CameraFailure>());
    });

    test('passes sampled frames through the repository', () {
      fakeAsync((FakeAsync async) {
        final List<Either<Failure, LumaGrid>> results =
            <Either<Failure, LumaGrid>>[];
        LightCheckRepositoryImpl(source()).watchLuma().listen(results.add);
        async.elapse(const Duration(seconds: 1));

        camera.onImage!(FakeCameraImage.yPlane(70));
        async.flushMicrotasks();

        expect(results.single.isRight(), isTrue);
      });
    });
  });
}
