# AVS Next 00.603 — Vocal Recovery & Immediate Queue

## Playback recovery
- The final singer files are now kept by directory-entry basename, not by comparing path strings with mixed Windows separators. Temporary files are removed before publishing the render binding; the final Opus and receipt are checked before publication. No cleanup of the published directory takes place after commit.
- The queue asynchronously checks SHA-256 of bound Opus and original MIDI files once per binding, and rechecks after a preview warning. A missing/modified binding is cleared transactionally (editable placement, latest revision, same project and binding), then the existing automatic queue regenerates it. An invalid source MIDI still needs to be restored by the user. The Core retains strict export verification.
- Playback displays the first actual source warning and keeps the complete diagnostic file. A subsequent clean preview clears the previous PCM warning. Exactly zero PCM from the synthesis engine is no longer reported as a successful song.

## Immediate generation
- Replace fixed 900 ms debounce with a zero-duration scheduled event on immutable note edit. A superseded active job receives cancellation, and the newest score is picked when the worker has released ownership.
- At natural rests of at least 250 ms, split into independent phrases (connected notes are retained together, subject to existing limits). Preserve source clock offsets. Verified completed OpenUtau receipts are inserted into the bounded model/phrase-keyed cache immediately, including when a later edit supersedes the score. Only current score identity is published to the live overlay.
- Existing plain non-repeat playback can consume already completed phrases; final binding remains deferred until the transport stops. New jobs still start only when stopped, writable and no competing production job is active. No inference acceleration or OS device test is claimed.

## Validation
- Python source/reference tests and substitute host receipt test executed; native Rust regression and Flutter runtime regression added but not executed (SDKs unavailable).
- Screenshot alone does not identify the exact reason of the reported device failure. Mixed path cleanup is a concrete potential cause corrected here. If audio still fails, collect daw/diagnostics/pcm-preview-last.txt and daw/diagnostics/vocal-instrument585-last.txt.
