# Next00.235 — CommonTimelineTransfer

Exact base: Next00.234 (e2655d95aa1ec37b4ece80aad96a94aa5fe68ba31dc78e1a4cf4d51f66b60391).

- Shared pool drag uses immediate Draggable; common ProjectTransfer dispatch includes revision guard. Pool placement button uses automatic uppermost free lane at playhead, creating a top lane if needed. Folder assets and folder copies share the auto-lane selection.
- Core overwrite placement and drag move implement Foundation TimelineEditPlanner.Retain: subtract overlapping half-open intervals in the same lane and parent scope. Source offsets of retained right fragments are preserved; full overlap deletes placements, not pool media. Folder overlap retains clipped subtrees; split copies subtree identity. Locked/time-locked conflicts reject the entire transaction.
- Folder resize uses separate scale_folder command, anchored to the left. All descendant placement starts and durations are proportionally transformed. This changes placement geometry, not underlying media playback speed or source-clock keyframes. Sub-tick collapse is rejected. Old trim command remains compatible.
- Material 3 Slider for timeline (25–800%) and piano roll (4–64 beats). Timeline uses left page origin; piano roll retains its left beat. Scope controls and folder creation moved into timeline header; piano roll uses shared wide header; static transport notice removed.
- Live instrument mid-clip playback pre-rolls note history and discards elapsed samples plus fixed latency. Repeat restrictions are unchanged. Delayed BUS real-time processing, calibrated recording synchronization and mobile external plug-in hosting remain open.
- No Flutter/Rust SDK in this environment. Source implementation and package verification are not native compilation or runtime validation. OS-specific external file drops and arbitrary media decoding are not claimed.
