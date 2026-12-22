# Shared ScreenCaptureKit playback format normalization
macOS and iOS accept packed 48kHz little-endian Float32 or signed PCM16, mono
or stereo, with planar/interleaved validation. Mono is duplicated into the
stereo AVS mix. Six 20ms blocks remain bounded. An error affects playback audio
only, including macOS audio-output registration; video never expands scope.
ReplayKit own-app, microphone permission, system picker and OS gates are unchanged.
