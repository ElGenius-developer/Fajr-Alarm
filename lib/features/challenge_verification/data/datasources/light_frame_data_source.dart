import 'dart:async';

import 'package:camera/camera.dart';
import 'package:fajr_alarm/features/challenge_verification/data/datasources/luma_sampler.dart';
import 'package:fajr_alarm/features/challenge_verification/domain/entities/luma_grid.dart';
import 'package:flutter/foundation.dart';

/// Streams sampled brightness from the back camera. Frames are reduced to luma
/// samples inside the camera callback and the buffers are never retained.
class LightFrameDataSource {
  LightFrameDataSource({
    Future<List<CameraDescription>> Function()? discoverCameras,
    CameraController Function(CameraDescription camera)? createController,
    bool? isBgra,
  }) : this._(
         discoverCameras ?? availableCameras,
         createController,
         isBgra ?? defaultTargetPlatform == TargetPlatform.iOS,
       );

  LightFrameDataSource._(
    this._discoverCameras,
    CameraController Function(CameraDescription)? createController,
    this._isBgra,
  ) : _createController = createController ?? _controllerFactory(_isBgra);

  /// Time given to auto exposure to settle before it is locked.
  static const Duration warmUp = Duration(seconds: 1);

  final Future<List<CameraDescription>> Function() _discoverCameras;
  final CameraController Function(CameraDescription) _createController;
  final bool _isBgra;
  final ValueNotifier<CameraController?> _preview =
      ValueNotifier<CameraController?>(null);

  /// The running camera, for drawing a preview.
  ValueListenable<CameraController?> get preview => _preview;

  static CameraController Function(CameraDescription) _controllerFactory(
    bool isBgra,
  ) =>
      (CameraDescription camera) => CameraController(
        camera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: isBgra
            ? ImageFormatGroup.bgra8888
            : ImageFormatGroup.yuv420,
      );

  /// Frames taken after [warmUp]. Camera errors arrive as stream errors, and
  /// cancelling releases the camera.
  Stream<LumaGrid> frames() {
    final _FrameSession session = _FrameSession(this);
    session.output
      ..onListen = (() => unawaited(session.start()))
      ..onCancel = session.cancel;
    return session.output.stream;
  }
}

/// One camera run, from opening the camera to releasing it.
class _FrameSession {
  _FrameSession(this._source);

  final LightFrameDataSource _source;
  final StreamController<LumaGrid> output = StreamController<LumaGrid>();

  CameraController? _camera;
  Timer? _warmUpTimer;
  bool _cancelled = false;
  bool _settled = false;

  Future<void> start() async {
    CameraController? opening;
    try {
      opening = await _open();
      if (opening == null) return;
      if (_cancelled) {
        await _release(opening);
        return;
      }
      _camera = opening;
      _source._preview.value = opening;
      await opening.startImageStream(_onImage);
      if (_cancelled) return;
      _warmUpTimer = Timer(
        LightFrameDataSource.warmUp,
        () => unawaited(_lockExposure()),
      );
    } on Object catch (error, stackTrace) {
      // Once stored in _camera, cancelling the stream releases it.
      if (_camera == null && opening != null) await _release(opening);
      if (!_cancelled) output.addError(error, stackTrace);
    }
  }

  Future<void> cancel() async {
    _cancelled = true;
    _warmUpTimer?.cancel();
    final CameraController? camera = _camera;
    if (camera == null) return;
    _source._preview.value = null;
    await _release(camera);
  }

  /// Returns an initialized back camera, or null if cancelled before one was
  /// created.
  Future<CameraController?> _open() async {
    final List<CameraDescription> cameras = await _source._discoverCameras();
    if (_cancelled) return null;
    if (cameras.isEmpty) {
      throw CameraException('no_cameras', 'No cameras available.');
    }
    final CameraController controller = _source._createController(
      cameras.firstWhere(
        (CameraDescription c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      ),
    );
    try {
      await controller.initialize();
    } on Object {
      await _release(controller);
      rethrow;
    }
    return controller;
  }

  Future<void> _lockExposure() async {
    try {
      await _camera?.setExposureMode(ExposureMode.locked);
    } on Object {
      // Not every device can lock exposure; measuring without it still works.
    }
    _settled = true;
  }

  void _onImage(CameraImage image) {
    if (_cancelled || !_settled || image.planes.isEmpty) return;
    final Plane plane = image.planes.first;
    final LumaGrid? grid = sampleLuma(
      bytes: plane.bytes,
      width: image.width,
      height: image.height,
      bytesPerRow: plane.bytesPerRow,
      isBgra: _source._isBgra,
    );
    if (grid != null) output.add(grid);
  }

  Future<void> _release(CameraController controller) async {
    try {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
    } on CameraException catch (error) {
      debugPrint('Light check: stopping the image stream failed: $error');
    }
    try {
      await controller.dispose();
    } on CameraException catch (error) {
      debugPrint('Light check: disposing the camera failed: $error');
    }
  }
}
