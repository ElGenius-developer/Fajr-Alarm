# Offline Light Check (room lights ON) — research for issue #30

Question: can a Flutter app (Android 10+, iOS 26+) verify offline, in under 3 seconds, with the camera, that the room lights are on, while staying FOSS (F-Droid, no Google Play Services, no ML Kit)?

## Short answer

Yes. Use the camera `ImageStream` that the repo already uses, and do pure Dart math on a few frames. No network, no ML, no new dependency. A small FFI or platform channel is not needed. Combine three cheap signals (mean brightness, brightness uniformity across a grid, and not-a-single-hot-spot) plus a "device must be still and pointed at the room" check using the accelerometer the repo already has. Treat exposure metadata as a secondary signal only.

## What the repo already has

| Item | Where | Note |
|---|---|---|
| `camera: ^0.12.2` | `pubspec.yaml` | FOSS, no GMS |
| `sensors_plus: ^7.1.1` | `pubspec.yaml` | accelerometer already used for tilt in `tilt_sensor_datasource.dart` |
| `CameraController` + `startImageStream` | `lib/core/widgets/foss_barcode_scanner.dart` (lines ~124-140) | `ResolutionPreset.medium`; `ImageFormatGroup.bgra8888` on iOS, `yuv420` on Android |
| `CameraController` for the photo challenge | `lib/features/challenge_verification/presentation/pages/challenge_page.dart` | same package |

So a light check is a new image-stream consumer, not a new dependency. The luma code itself should be a pure Dart function in `domain/` (input: bytes + width + height + stride, output: stats) so it is unit-testable with synthetic frames.

## Options compared

### 1. Mean luma of a camera frame (recommended primary signal)

- Android: `camera` streams `YUV_420_888`. Plane 0 is the Y (luma) plane, 0..255 per pixel, so mean luma = mean of plane 0 bytes. Mind `bytesPerRow` (row stride) vs `width`.
- iOS: the repo requests `bgra8888`. Compute luma as `0.299R + 0.587G + 0.114B` (or Rec.709 `0.2126/0.7152/0.0722`) on a sampled subset. Sampling every 8th pixel in both axes is about 1/64 of the work and plenty accurate.
- Cost: with sampling, a frame is under 1 ms of Dart on a mid phone. Capture ~10-15 frames (about 0.5-1 s) after the camera warms up.
- Caveat: auto-exposure. The camera compensates for dark scenes by raising ISO and exposure time, so mean luma of a dark room can still look "medium". Mitigations: (a) discard the first 300-500 ms until AE settles, (b) lock exposure to a fixed value (`CameraController.setExposureMode(ExposureMode.locked)` and `setExposureOffset`) so brightness is a real function of scene light, or (c) combine with exposure metadata (option 2).

### 2. Exposure / ISO metadata (good secondary signal, hard from Dart)

- Android Camera2 exposes `CaptureResult.SENSOR_EXPOSURE_TIME` and `SENSOR_SENSITIVITY` per frame. Scene illuminance is roughly proportional to `1 / (ISO * exposureTime)` at a fixed target brightness. Very high ISO with long exposure means a dark room.
- iOS `AVCaptureDevice` exposes `iso`, `exposureDuration` and `exposureTargetOffset`.
- The Flutter `camera` package does NOT expose per-frame exposure time/ISO in `CameraImage`. It only exposes `getMinExposureOffset/getMaxExposureOffset/setExposureOffset/setExposureMode`. Reading ISO would need a custom platform channel (Kotlin + Swift), which is more code, more tests and more per-device variance (OEM tuning).
- Verdict: skip in v1; revisit only if luma alone proves unreliable. Locking exposure (option 1b) gives most of the benefit with zero native code.

### 3. Ambient light sensor

- Android: yes. `Sensor.TYPE_LIGHT` returns lux, no permission needed, FOSS. Flutter plugins exist (for example `light_sensor` / `light` on pub.dev; check licence and maintenance before adopting), or a tiny platform channel.
- iOS: no public API. Apple does not expose the ambient light sensor (only `UIScreen.brightness`, which reflects auto-brightness and is user-changeable, so it is easy to cheat and not a real measurement).
- Verdict: cannot be the cross-platform solution. Optional Android-only extra signal. The sensor sits near the front camera/earpiece, so it also sees a flashlight pointed at the face, and it is easy to cover or cheat the same way. Not worth the platform split.

### 4. Not recommended

- ML Kit / cloud vision / Gemini for "is the light on": violates FOSS and offline constraints, and is slow.
- Torch (flashlight) based tricks: the torch itself lights the scene and defeats the check.

## Thresholds

Numbers below are starting points to tune on real devices (the camera pipeline differs per OEM). Make them constants in one place, covered by tests, and tune with a short device calibration session (lights off with screen dim, lights off with phone screen bright, one lamp, normal ceiling light, daylight).

Reference lux (illuminance engineering norms, for orientation only):

- Typical lit home/bedroom: roughly 100-300 lx. Offices: 300-500 lx.
- Dark room with just a phone screen or moonlight: under about 10 lx. Night light: a few lx.

Suggested luma rules on the 0-255 scale, with locked/stable exposure and the rear camera:

| Check | Pass condition (initial value) | Why |
|---|---|---|
| Mean luma of the central region | >= 70 (about 27 percent) | lit room vs dark room; dark room with AE usually lands below 50 after exposure is locked |
| Median luma (more robust than mean) | >= 60 | ignores a small bright spot |
| Fraction of grid cells above a floor | >= 70 percent of cells have luma >= 40 | "light is everywhere", not one hot spot |
| Fraction of clipped pixels (luma >= 250) | <= 10 percent | a lamp/flashlight/screen saturates a blob |
| Stability | stats stay inside the band for ~5 consecutive frames | rejects flicker/transient |

Time budget: warmup 0.4-0.5 s + about 10 frames at 15-30 fps (0.5 s) + decision. Total about 1-1.5 s, comfortably under 3 s.

## Cheating from bed and how to resist it

Cheats: point at a phone flashlight, a bedside lamp, another phone/TV screen, a white paper under a lamp, or cover the lens (dark = fail anyway).

Cheap, offline, FOSS defenses, all computed from the same frame:

1. Uniformity grid (strongest). Split the frame into e.g. 4x4 cells. A lit room gives moderately bright cells everywhere. A lamp/screen/flashlight gives one or a few saturated cells and dark elsewhere. Require both a high median and a bounded max-to-median ratio (for example max cell <= 2.5x median) and a bounded clipped-pixel fraction.
2. Clipping fraction. A direct light source or screen clips to 255. Reject if more than about 10 percent of pixels are clipped. Do not use a lock that makes everything look dark: lock exposure before measuring.
3. Low spatial detail check (optional). A screen shown at close range often has a very smooth gradient or a visible pixel/moire pattern. Edge energy of the Y plane can flag "flat white surface at close range" (very low variance plus high mean). Treat as a soft signal only.
4. Motion/pose requirement. Use the accelerometer (already in repo): require the phone to be held roughly upright or pointing across the room (not face-down on a bed or pressed against a lamp), and to move a little. A small pan during the 1-second capture (gyro/accelerometer delta above a floor, or frame-to-frame content change) proves the camera sees a real scene instead of a static light. A static capture of one bright blob fails.
5. Temporal flicker (optional, advanced). Mains-powered lights flicker at 100/120 Hz and phone screens at their own rate, but this is device dependent and unreliable at 30 fps. Do not rely on it.
6. Rear camera only for the check, so the user is not just lighting their own face with the screen.

Honest limits: a determined user can still shine a bright diffuse light across the whole frame, or hold a lit white sheet. This is a nudge to get the user out of the dark and out of bed, not a security boundary. Pair it with the existing Proof-of-Action (feet/rug photo) or barcode challenge for real enforcement, and keep the check forgiving enough that real rooms (including warm dim bulbs) pass. Always provide the existing offline fallback if the check fails repeatedly, as the project already does for other challenges (no-rug escape).

## Constraints check

- FOSS / F-Droid: pure Dart plus the already-shipped `camera` plugin; no GMS, no ML Kit, no new native code. OK.
- Offline: yes, nothing leaves the device. Frames stay in RAM and are dropped immediately, which matches the project's privacy rule for photos (purge in under 500 ms). Only aggregate numbers are kept, never the frame.
- Android 10+ and iOS 26+: `camera` image stream works on both; the repo already handles the per-platform format choice.
- Permissions: camera only (already requested). No light-sensor permission on Android.

## Recommended design (for a follow-up implementation ticket)

1. `domain/`: `LightCheckAnalyzer` (pure Dart). Input: luma samples (or Y plane + stride, or BGRA bytes) and grid size. Output: `LightStats(medianLuma, meanLuma, clippedFraction, cellRatio, litCellFraction)`. Verdict function is a separate pure function with the constants above.
2. `data/`: reuse the camera stream pattern from `foss_barcode_scanner.dart`; sample every Nth pixel; lock exposure after warmup; collect about 10 frames; also read accelerometer movement.
3. Bloc state: measuring, passed, failed(reason) with localized reasons (`.arb` ar/en), plus retry and fallback.
4. Tests: synthetic frames (uniform bright, uniform dark, one saturated blob, half-lit, flat white) for the analyzer; device calibration notes recorded in `.claude/memory.md`.

## Open questions

- Real-device thresholds (needs a short calibration on a few phones, including a budget Android and the iPhone).
- Whether to also add an Android-only lux signal via `TYPE_LIGHT` (probably no, to keep one code path).
- Whether the exposure-lock API behaves consistently across OEMs in `camera_android_camerax`; fall back to median luma with a lower threshold if locking is unsupported.

## Sources

- Flutter `camera` package (image stream, exposure offset/mode): https://pub.dev/packages/camera and API docs https://pub.dev/documentation/camera/latest/camera/CameraController-class.html
- `CameraImage` / planes (Y plane for YUV420): https://pub.dev/documentation/camera/latest/camera/CameraImage-class.html
- Android `ImageFormat.YUV_420_888` (plane 0 is luma): https://developer.android.com/reference/android/graphics/ImageFormat#YUV_420_888
- Android light sensor `Sensor.TYPE_LIGHT` (lux): https://developer.android.com/reference/android/hardware/Sensor#TYPE_LIGHT and https://developer.android.com/develop/sensors-and-location/sensors/sensors_environment
- Camera2 exposure result keys `SENSOR_EXPOSURE_TIME`, `SENSOR_SENSITIVITY`: https://developer.android.com/reference/android/hardware/camera2/CaptureResult
- iOS exposure properties `iso`, `exposureDuration`, `exposureTargetOffset` on `AVCaptureDevice`: https://developer.apple.com/documentation/avfoundation/avcapturedevice
- iOS has no public ambient light sensor API (Apple developer forums, long-standing answer): https://developer.apple.com/forums/thread/72407
- `sensors_plus` (accelerometer/gyroscope, FOSS): https://pub.dev/packages/sensors_plus
- Typical indoor illuminance levels (lux table): https://en.wikipedia.org/wiki/Lux#Illuminance
- Luma coefficients (Rec. 601 / Rec. 709): https://en.wikipedia.org/wiki/Luma_(video)
- Repo files: `pubspec.yaml`, `lib/core/widgets/foss_barcode_scanner.dart`, `lib/features/challenge_verification/data/datasources/tilt_sensor_datasource.dart`, `lib/features/challenge_verification/presentation/pages/challenge_page.dart`

Note: URLs were cited from documentation knowledge, not re-fetched in this session; the numeric thresholds are initial estimates that need device calibration.
