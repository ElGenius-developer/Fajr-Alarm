# PR Review — #27 `fix/android-alarm-ui-and-challenge-escape` → `main`

**Date:** 2026-12-07 · **Decision: APPROVE**

## Summary
Android 13+ alarm rang with no screen because `POST_NOTIFICATIONS` was never requested; it is now requested in the permission gate and on launch (once an alarm is scheduled, never on alarm-triggered launches). Adds a "no prayer rug" switch to Standing Typing, word-level Adhkar matching (`AdhkarTextMatcher`) in both use case and repository, a live first-wrong-word hint, and widens the typing tilt range to -60°..25° (photo range unchanged).

## Findings
CRITICAL 0 · HIGH 0 · MEDIUM 2 (fixed) · LOW 1 (open)

- **HIGH (fixed during review):** `.claude/memory.md` still documented the typing challenge at -15°..25° and barcode-only access (spec drift). Updated in this PR.
- **MEDIUM-1 (fixed):** "No rug" button stayed enabled during `takePicture`; a late photo could still be sent to Gemini or bounce the user to barcode. Button now disabled while capturing, and `submitPhoto` ignores results outside photo mode (cubit test added).
- **MEDIUM-2 (fixed):** Notification settings opened after the first denial. Now only on permanent denial (no rationale) or app-level disable.
- **LOW-1 (open):** Settings permission card is not refreshed after the launch-time notification dialog until the next check.

## Gates
Domain stays pure Dart; all new strings in `ar` + `en`; directional layout; `_safeEmit` guards; SRS FR-4.2/FR-4.3 and `memory.md` updated; no secrets; no new manifest permissions.

## Validation (real output)
| Check | Result |
|---|---|
| `dart format --set-exit-if-changed .` | 0 changed |
| `dart analyze --fatal-infos` | No issues found! |
| `flutter test` | +276: All tests passed! |
| Coverage (domain/bloc/cubit/repositories) | 85.7% |
| `flutter build apk --debug` | Built app-debug.apk |
| CI | none configured |
