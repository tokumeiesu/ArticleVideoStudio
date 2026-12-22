# Next00.706 — Niji Mobile Acceleration

Fixed cumulative exact-base: 00.676. Retains 00.677–00.705 changes.

## Implementation
- Android Camera2 worker selects MediaPipe Tasks Vision 0.10.21 `Delegate.GPU` first; iOS serial capture queue selects `BaseOptions.delegate = .gpu` first (Metal delegate). Existing model, permissions, camera, preview, tracking signals, and one-owner session remain unchanged.
- `AvsNijiDelegate706` owns the task. A recoverable GPU creation/inference error switches to CPU once. Inference retries that frame against the new CPU task after releasing the old GPU task. CPU errors are propagated to the existing stop/error path; no repeated GPU retries. Android uses the existing HandlerThread; iOS uses its serial capture queue.
- Native frame packet adds `backend706` with the accepted delegate or `CPU fallback`. Common Tracking UI shows it after a frame arrives, clears on session end and ignores unknown values. This is not a claim that every op is delegated or that GPU is faster. No new dock or separate OS GUI.
- Fixed-version API references: https://raw.githubusercontent.com/google-ai-edge/mediapipe/v0.10.21/mediapipe/tasks/java/com/google/mediapipe/tasks/core/Delegate.java and https://raw.githubusercontent.com/google-ai-edge/mediapipe/v0.10.21/mediapipe/tasks/ios/core/sources/MPPBaseOptions.h .

## Limits
Recoverable API errors only; native aborts cannot be caught. No NPU, profiling, automatic rotation, or GPU/CPU performance measurement. iOS remains build-time opt-in (`AVS_NEXT_NIJI_IOS705=1`); no change to the existing default IPA or WSL/xtool route. The GPU delegate implementation itself and actual camera/MediaPipe integration require Android/Apple SDK device validation. No changes to nested Path or rendering WGSL.

## Verification
`Tests/niji706_reference.py` compiles the actual generic ownership and fallback code with Kotlin and Swift, exercises 16 failure combinations each using mock engines, checks no simultaneous live engines, release before fallback, failure propagation, and idempotent close. It also checks the native and common GUI connection. Existing Android runner and iOS staging/math tests run independently. The Swift adapter syntax is parsed, not Apple SDK typechecked. Flutter source gate is limited lexical/structural validation, not Dart compilation.
