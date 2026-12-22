# 00.848 Preview Range on the existing shared timeline

Reference: Blender 5.4.0 Alpha source archive, commit
5192fc68e7a5496bbb1892722459146870dbc61c, animation timeline preview range operators
and blender_default.py preview range P / Alt+P. AVS preserves project tick units.

In the shared Timeline, P arms a drag across the ruler; Alt+P clears it.
Touch access is via the Preview Range toolbar menu (drag, set start/end at
the playhead, temporarily disable, clear). Preview range UI is project-wide,
not dependent on workspace or dock. Range is half-open, and saved/Undo with
project metadata. No placements, edit ranges or exports are modified.
If the playhead starts outside, playback starts at the range start. With
repeat off playback stops at the end. Existing repeat on loops from end to
the nonzero range start; PCM and the GUI share exact 48 kHz boundaries.
The transport clips the usable end to existing timeline length.
Live MAIN and live instrument inserts retain their current unrestricted
preview behavior and cannot be used with nonzero-start range repeat.
Overdub explicitly ignores this preview-only setting.

