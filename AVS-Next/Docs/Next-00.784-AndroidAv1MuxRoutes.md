# Android AV1 gates follow the actual muxer
On Android 10–13, the existing AVS Hybrid MP4 muxer and the AV1 Enhanced
RTMP stream-only route can use optional vendor AV1 encoders. Android 14+ is
still required by Android MediaMuxer for a conventional AV1 MP4, including
journal recovery that uses MediaMuxer. All routes still require a MediaCodec
that really supports the requested codec, mode, resolution and frame rate.
There is no silent change to HEVC or automatic switch to a different recording
format. No other OS or decoder policy changes.
