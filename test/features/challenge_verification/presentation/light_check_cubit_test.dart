import 'dart:async';

import 'package:fajr_alarm/core/error/failures.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/services/light_evaluator.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/usecases/measure_light_usecase.dart';
import 'package:fajr_alarm/features/challenge_verification/presentation/cubit/light_check_cubit.dart';
import 'package:fajr_alarm/features/challenge_verification/presentation/cubit/light_check_state.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/light_fakes.dart';

void main() {
  late FakeLightCheckRepository repository;

  setUp(() => repository = FakeLightCheckRepository());

  LightCheckCubit build() => LightCheckCubit(
    measureLight: MeasureLightUseCase(repository, const LightEvaluator()),
  );

  void run(void Function(FakeAsync async, LightCheckCubit cubit) body) {
    fakeAsync((FakeAsync async) {
      final LightCheckCubit cubit = build();
      body(async, cubit);
      unawaited(cubit.close());
      async.flushMicrotasks();
      expect(async.pendingTimers, isEmpty);
    });
  }

  void attempt(FakeAsync async, LightCheckCubit cubit, int luma) {
    unawaited(cubit.start());
    async.flushMicrotasks();
    repository.frames(flatGrid(luma));
    async.flushMicrotasks();
  }

  test('starts idle without touching the camera', () {
    run((FakeAsync async, LightCheckCubit cubit) {
      expect(cubit.state, const LightCheckState.initial());
      expect(repository.watchCount, 0);
    });
  });

  test('stays measuring until enough frames arrive', () {
    run((FakeAsync async, LightCheckCubit cubit) {
      unawaited(cubit.start());
      async.flushMicrotasks();
      repository.frames(flatGrid(120), count: 4);

      expect(cubit.state, isA<LightCheckMeasuring>());
    });
  });

  test('passes a lit room and releases the camera', () {
    run((FakeAsync async, LightCheckCubit cubit) {
      attempt(async, cubit, 120);

      final LightCheckPassed state = cubit.state as LightCheckPassed;
      expect(state.measurement.medianLuma, 120);
      expect(repository.releaseCount, 1);
    });
  });

  test('counts a first failure without offering the full challenge', () {
    run((FakeAsync async, LightCheckCubit cubit) {
      attempt(async, cubit, 10);

      expect((cubit.state as LightCheckFailed).count, 1);
      expect(cubit.state.offersFullChallenge, isFalse);
      expect(repository.releaseCount, 1);
    });
  });

  test('offers the full challenge after two failures', () {
    run((FakeAsync async, LightCheckCubit cubit) {
      attempt(async, cubit, 10);
      attempt(async, cubit, 10);

      expect((cubit.state as LightCheckFailed).count, 2);
      expect(cubit.state.offersFullChallenge, isTrue);
    });
  });

  test('keeps offering the full challenge while retrying, and can pass', () {
    run((FakeAsync async, LightCheckCubit cubit) {
      attempt(async, cubit, 10);
      attempt(async, cubit, 10);
      unawaited(cubit.start());
      async.flushMicrotasks();

      expect(cubit.state, isA<LightCheckMeasuring>());
      expect(cubit.state.offersFullChallenge, isTrue);

      repository.frames(flatGrid(120));
      expect(cubit.state, isA<LightCheckPassed>());
    });
  });

  test('ignores start while already measuring', () {
    run((FakeAsync async, LightCheckCubit cubit) {
      unawaited(cubit.start());
      unawaited(cubit.start());
      async.flushMicrotasks();

      expect(repository.watchCount, 1);
    });
  });

  test('ignores start after passing', () {
    run((FakeAsync async, LightCheckCubit cubit) {
      attempt(async, cubit, 120);
      unawaited(cubit.start());
      async.flushMicrotasks();

      expect(cubit.state, isA<LightCheckPassed>());
      expect(repository.watchCount, 1);
    });
  });

  test('gives up after 10s without enough frames', () {
    run((FakeAsync async, LightCheckCubit cubit) {
      unawaited(cubit.start());
      async.elapse(const Duration(milliseconds: 9999));
      expect(cubit.state, isA<LightCheckMeasuring>());

      async.elapse(const Duration(milliseconds: 1));

      expect(cubit.state, isA<LightCheckUnavailable>());
      expect(cubit.state.offersFullChallenge, isTrue);
      expect(repository.releaseCount, 1);
    });
  });

  test('offers the full challenge at once when permission is denied', () {
    run((FakeAsync async, LightCheckCubit cubit) {
      unawaited(cubit.start());
      async.flushMicrotasks();
      repository.fail(const Failure.permission(message: 'denied'));

      final LightCheckUnavailable state = cubit.state as LightCheckUnavailable;
      expect(state.failure, isA<PermissionFailure>());
      expect(state.offersFullChallenge, isTrue);
      expect(repository.releaseCount, 1);
    });
  });

  test('offers the full challenge when the frames stop for good', () {
    run((FakeAsync async, LightCheckCubit cubit) {
      unawaited(cubit.start());
      async.flushMicrotasks();
      unawaited(repository.end());
      async.flushMicrotasks();

      expect(cubit.state, isA<LightCheckUnavailable>());
    });
  });

  test('can retry after the camera was unavailable', () {
    run((FakeAsync async, LightCheckCubit cubit) {
      unawaited(cubit.start());
      async.flushMicrotasks();
      repository.fail(const Failure.camera(message: 'busy'));

      attempt(async, cubit, 120);

      expect(cubit.state, isA<LightCheckPassed>());
    });
  });

  test('releases the camera and ignores late frames after close', () {
    fakeAsync((FakeAsync async) {
      final LightCheckCubit cubit = build();
      unawaited(cubit.start());
      async.flushMicrotasks();

      unawaited(cubit.close());
      async.flushMicrotasks();
      repository.frames(flatGrid(120));
      async.elapse(const Duration(seconds: 30));

      expect(cubit.state, isA<LightCheckMeasuring>());
      expect(repository.releaseCount, 1);
      expect(async.pendingTimers, isEmpty);
    });
  });

  test('does not open the camera when closed before it could start', () {
    fakeAsync((FakeAsync async) {
      final LightCheckCubit cubit = build();
      unawaited(cubit.start());
      unawaited(cubit.close());
      async.flushMicrotasks();

      expect(repository.isWatching, isFalse);
      expect(async.pendingTimers, isEmpty);
    });
  });

  group('once the alarm rings', () {
    test('the attempt under way can still pass', () {
      run((FakeAsync async, LightCheckCubit cubit) {
        unawaited(cubit.start());
        async.flushMicrotasks();

        cubit.alarmStartedRinging();
        repository.frames(flatGrid(120));
        async.flushMicrotasks();

        expect(cubit.state, isA<LightCheckPassed>());
      });
    });

    test('a failure requires the full challenge and allows no retry', () {
      run((FakeAsync async, LightCheckCubit cubit) {
        unawaited(cubit.start());
        async.flushMicrotasks();
        cubit.alarmStartedRinging();
        repository.frames(flatGrid(10));
        async.flushMicrotasks();

        unawaited(cubit.start());
        async.flushMicrotasks();

        expect(cubit.state.offersFullChallenge, isTrue);
        expect(cubit.state.canRetry, isFalse);
        expect(repository.watchCount, 1);
      });
    });

    test('a result already failed loses its retry', () {
      run((FakeAsync async, LightCheckCubit cubit) {
        attempt(async, cubit, 10);

        cubit.alarmStartedRinging();

        expect(cubit.state.canRetry, isFalse);
        expect(cubit.state.offersFullChallenge, isTrue);
      });
    });
  });
}
