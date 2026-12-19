/// Time limits that keep a slow network or camera from trapping a sleepy user
/// behind a spinner. Values are provisional until measured on a real device.
class VerificationTimeouts {
  const VerificationTimeouts({
    this.photoVerification = defaultPhotoVerification,
    this.primaryModel = defaultPrimaryModel,
    this.switchEnabledAfter = defaultSwitchEnabledAfter,
    this.cameraInit = defaultCameraInit,
    this.capture = defaultCapture,
  });

  static const Duration defaultPhotoVerification = Duration(seconds: 20);
  static const Duration defaultPrimaryModel = Duration(seconds: 12);
  static const Duration defaultSwitchEnabledAfter = Duration(seconds: 8);
  static const Duration defaultCameraInit = Duration(seconds: 10);
  static const Duration defaultCapture = Duration(seconds: 8);

  /// Overall budget for both Gemini models together.
  final Duration photoVerification;

  /// Budget for the first model before the second one is tried.
  final Duration primaryModel;

  /// Delay after verification starts before the manual switch is enabled.
  final Duration switchEnabledAfter;

  /// Budget for camera discovery plus initialization.
  final Duration cameraInit;

  /// Budget for a single `takePicture` call.
  final Duration capture;
}
