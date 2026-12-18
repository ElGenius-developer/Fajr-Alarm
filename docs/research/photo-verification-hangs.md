# Why photo verification (Gemini) sometimes hangs

Issue: #31. Scope: research only, no code changed.
Paths below are under `lib/`. Line numbers are from `main` at `aeb1157`.

## Short answer

Nothing in the photo path has an overall deadline. The Gemini call can wait
up to about 90 seconds (two models, one after the other), and during that wait
the user cannot leave the screen: both buttons are disabled while the status is
`verifying`. Camera start-up and capture have no timeout at all.

## Hang points (ordered by how likely the user hits them)

| # | Where | What happens |
|---|-------|--------------|
| 1 | `core/di/injection.dart:76-81` | The shared `Dio` has `connectTimeout` 15s and `receiveTimeout` 30s, and no `sendTimeout`. Uploading the photo on a weak connection has no limit. In Dio, `receiveTimeout` limits the gap between received data events, not the whole response, so a slow trickle can outlive 30s (Dio behaviour, verify against the pinned version). |
| 2 | `features/challenge_verification/data/datasources/gemini_vision_remote_datasource.dart:85-98` | If the primary call (`gemini-2.5-flash-lite`) fails, the `on Object` catch calls `gemini-2.5-flash` with the same limits. Worst case is about 2 x (15 + 30) = 90s before any failure reaches the cubit. Each `_callModel` (lines 140-165) has no `.timeout()` of its own. The `on Object` also retries on a parse error or a missing API key, which is wasted time. |
| 3 | `features/challenge_verification/presentation/cubit/challenge_cubit.dart:83-96` | `submitPhoto` emits `verifying`, then awaits the use case with no deadline. It does not wrap the call in try/catch. The repository does catch everything (`data/repositories/challenge_verification_repository_impl.dart:39-55`), so today an exception cannot leave the cubit stuck, but only because of that one layer. |
| 4 | `features/challenge_verification/presentation/pages/challenge_page.dart:526-544` and `:449-451` | While `verifying`, the capture button is disabled and the "switch to typing" button is `null` (disabled). A sleepy user watching a spinner for up to 90s has no way out. This is what makes a slow request feel like a hang. |
| 5 | `challenge_page.dart:71`, `:89`, `:148` | `availableCameras()`, `controller.initialize()` and `takePicture()` have no timeout. Only `CameraException` is caught (`:100`, `:159`). Any other exception (for example `PlatformException`, `StateError`) leaves the `CircularProgressIndicator` at `:508` spinning forever, because `_cameraInitialized` never becomes true and `reportCameraUnavailable` is never called. |
| 6 | `features/challenge_verification/presentation/cubit/challenge_cubit.dart:37-48` and `challenge_page.dart:449-451` | The capture button needs a tilt reading in the standing range. If the accelerometer stream never emits (no sensor, permission or OS throttling), `state.tiltReading` stays null and the button stays disabled. Stream errors only set `failure` and are never shown. The user sees a dead button, not a spinner. |
| 7 | `features/challenge_verification/data/datasources/gemini_vision_remote_datasource.dart:79` | `base64Encode` runs on the UI isolate. For a `ResolutionPreset.medium` JPEG (`challenge_page.dart:86`) this is a few milliseconds. Not a real cause, listed to rule it out. |

Not a cause: `getCurrentTiltAngle` already has a 2s timeout
(`data/datasources/tilt_sensor_datasource.dart:39-41`) and the use case
(`domain/usecases/verify_prayer_rug_photo_usecase.dart:28-47`) returns a
`SensorFailure` for it.

One more gap: `_shouldTriggerOfflineFallback`
(`challenge_cubit.dart:262-274`) falls back only for `NetworkFailure`,
`QuotaExceededFailure` and some `ApiFailure` codes. A `SensorFailure` or
`UnexpectedFailure` shows "rejected" and the user retries, which is fine, but
`UnexpectedFailure` (parse errors) never falls back. Timeouts do map to
`NetworkFailure` (`challenge_verification_repository_impl.dart:49-52,66-75`),
so a new deadline plugs into the existing fallback with no new failure type
(`core/error/failures.dart`).

## External facts

- Inline image data limits the total request (prompt + system instruction +
  inline bytes) to 20 MB. Medium-resolution photos are far below that.
  https://ai.google.dev/gemini-api/docs/image-understanding
  (redirects to https://aistudio.google.com/docs/image-understanding)
- The image docs do not state a latency figure or a recommended timeout.
  The only number there is a `--max-time 300` in an unrelated segmentation
  curl example.
- The troubleshooting guide says to retry only transient errors (429, 408,
  5xx) with exponential backoff, jitter and a maximum attempt count, and not
  to retry 400/402/403. It gives no timeout value.
  https://ai.google.dev/gemini-api/docs/troubleshooting
- The same page links high latency to thinking being on by default and says to
  lower the thinking level or turn it off when latency matters.
- No official typical latency for `gemini-2.5-flash-lite` was found in the
  docs. The numbers in the next section are an engineering estimate (one
  small image plus a short JSON answer is normally a few seconds) and should
  be checked with a real measurement on a device.

## Recommendation: timeouts before falling back

For a one-photo, JSON-only request, a healthy call finishes in a few seconds,
so waiting longer than that is not buying anything for a person standing
half-asleep.

| Step | Limit |
|------|-------|
| Overall Gemini verification (both models together) | **20 seconds**, then treat as `NetworkFailure` and go to the offline fallback (typing) |
| Primary model call | 12 seconds (`sendTimeout`, `connectTimeout` 8s, `receiveTimeout` 12s on that request) |
| Second model call | only the time left from the 20s budget; skip it if under 5s remain, and do not retry on 400/401/403 or a missing key |
| `availableCameras()` + `initialize()` | 10 seconds, then `reportCameraUnavailable()` |
| `takePicture()` | 8 seconds, then `reportCameraUnavailable()` |
| "Switch to typing" button | enabled after 8 seconds of `verifying`, even if the request is still running (cancel the request with a Dio `CancelToken`) |

Reasoning: 20s total is long enough for a slow mobile connection to upload a
medium JPEG and get an answer from either model, and short enough that the
user reaches typing before frustration. Setting `generationConfig.thinkingConfig`
to a zero budget on the fallback model also cuts latency (see the troubleshooting
link above).

## Suggested follow-up tickets (not done here)

1. Add the 20s overall deadline plus per-call limits and a `CancelToken` in the
   data source; return `Failure.network` on expiry.
2. Make "switch to typing" available after 8s of `verifying`.
3. Catch every exception in `_initCamera` and `_captureAndSubmitPhotoUnguarded`
   and add timeouts.
4. Show a message when the tilt sensor gives no reading after a few seconds,
   and offer typing.
5. Tests with `fake_async` for each deadline.
