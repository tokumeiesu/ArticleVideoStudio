# Next 00.354 — local encoder selection

Desktop live recording and streaming share one preflight planner. The dialog
selects automatic (hardware first), hardware only, or software only. The chosen
encoder is displayed before the output starts. On Windows and Linux the probe
considers codec-specific NVENC, QSV, and AMF encoders; on Linux also up to four
DRM render nodes for VAAPI. macOS tries HEVC VideoToolbox with software encoding
disallowed. AV1 on macOS remains software-only in this revision. MediaCodec and
mobile output are not connected. Candidate order is a policy, not a speed ranking.

For each candidate listed by the resolved FFmpeg, generate local black RGBA
and silent AAC input at the requested width, height, frame rate and output
settings, encode to a temporary Hybrid MP4 or Enhanced FLV, and decode the two
streams. Require six decoded video frames at 30 fps. The real output uses the
same encoder and output arguments, plus the existing raw inputs and (for a
stream) TLS and destination arguments. No stream key or network destination is
passed to the probe. Temporary files are deleted. Probes have a bounded timeout
per process and check cancellation between processes/candidates. There is no
fallback once the actual output has begun, nor a switch to a different codec.

Hardware recording uses an initial bitrate policy of width*height*fps/5000
kbps clamped to 1500–50000, while software retains existing CRF options.
Streaming retains the user bitrate. This is not a benchmark or a guarantee of
sustained real-time throughput. VAAPI uploads NV12 into a hardware frames
context; all paths still receive CPU RGBA data. True GPU zero-copy is pending.

Host reference tests use FFmpeg actual software encode and decode for HEVC/AV1
in both MP4 and FLV. Hardware NVENC/QSV listed in this environment failed their
local encode initialization; no supported hardware device was available to
verify. Flutter/Dart, Rust and platform SDK builds are not available here.
