# Next 00.368: iOS Hybrid MP4 (experimental)

- The existing shared recording dialog exposes an opt-in iOS Hybrid MP4 switch (default OFF). It is available for AVFoundation automatic, direct VideoToolbox with AVFoundation AAC, and direct VideoToolbox with AudioToolbox AAC. Legacy ABI functions and recording choices remain unchanged.
- `avs_apple_live368_open_hybrid` uses AVFileTypeMPEG4 and sets `initialMovieFragmentInterval = 1 s`, `movieFragmentInterval = 2 s` before starting the writer. It does not request an HLS or CMAF profile. Apple documents movie-fragment output as playable up to completed fragments after interruption and defragmentation at successful finish. The interval is a request, not a measured persistence guarantee. No second media file, external process, or remux step is introduced.
- The existing final top-level box validator still requires ftyp/moov/mdat and rejects remaining moof boxes. This is a structural check, not a decoder verification. No successful-save notification if final validation fails.
- On interruption/foreground loss while the fragment writer is writing, stop accepting input and attempt asynchronous finish of accepted samples. Do not invoke cancelWriting on a started hybrid writer (Apple documents that it deletes its output). Unsubmitted pending AAC packets may be lost. Do not impose an artificial equal-track end time on the interrupted writer. If finish is already in progress, wait for its callback; the gate is retained until completion. A not-yet-started writer can still be cancelled. A terminal writer is released without further cancellation. Ordinary MP4 follows the previous abort behavior. The UI reports the candidate destination on failure, not a verified recovery.
- This does not implement background recording, a recovery/remux UI, guaranteed persistence, or iOS streaming. No guarantee that finalization survives OS suspension, kill, storage failure, or power loss. Short first fragment may not be written before interruption; AVAssetWriter runtime and file type compatibility must be tested on actual iOS/iPadOS. The experimental switch is OFF by default. No automatic fallback after opening a file.

## References
- https://developer.apple.com/documentation/avfoundation/avassetwriter/moviefragmentinterval
- https://developer.apple.com/documentation/avfoundation/avassetwriter/initialmoviefragmentinterval
- https://developer.apple.com/videos/play/wwdc2020/10011/ (fragmented movie case; normal defragmentation)
- https://developer.apple.com/documentation/avfoundation/avassetwriter/cancelwriting()

## Test procedure on an iOS device
1. Build through Universal Manager; check new ABI symbol survives linking. Record at least 10 seconds of moving content with audio at 30 FPS, with Hybrid MP4 enabled and disabled, for each supported encoder mode.
2. Stop normally; verify duration, synchronized tracks, playable HEVC/AAC, ftyp/moov/mdat and no top-level moof. Copy files off device for full decode validation. Use `ffprobe`/`ffmpeg` on desktop as needed.
3. Repeat with long recordings and force-terminate the app after at least several fragments. Reopen/export the file from AVS exports; test decoded frames/audio before the interruption. Test background transition separately; do not assume recovery. Confirm no overwriting of existing files and no new session while previous interrupted writer finalizes.
4. Check 24/25/50/60 FPS, portrait, AAC direct priming, available storage, and battery/thermal behavior. Use ordinary MP4 if this experimental mode fails.

## Host tests
`Tests/ios_hybrid368_reference.py` compiles and executes the portable stop decision policy (6 state combinations), and checks GUI/ABI/writer routing. Existing iOS HEVC/AAC/pixel/clock tests use real portable C and FFmpeg fixtures, not Apple APIs. Android hybrid regression assertions updated to recognize the added iOS routing without changing Android semantics.
