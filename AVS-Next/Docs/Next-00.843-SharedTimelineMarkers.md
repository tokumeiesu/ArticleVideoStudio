# 00.843 shared timeline markers
The existing AVS Timeline in all workspaces owns the only project playhead. Turn on the flag icon beside Tempo and Chord to reveal the named marker row; visibility is a single desktop/mobile layout preference, not a per-workspace or per-project state. It changes no marker, clip, key, or export data. Markers are expressed in the same absolute project ticks even in a folder-scoped timeline.

Use the header plus icon or **M** with the timeline focused. Clicking a marker seeks the existing playhead. Use F2 or double-click to rename, drag or G for movement, Shift+D to duplicate at the playhead, and Delete/X to delete with marker focus. The marker menu also exposes these operations. The row has previous/next and a complete list, including overlapping markers. Dragging is preview-only until release, and an intervening project edit cancels it.

Marker mutations are validated and undoable in the existing native project history and persisted with the project. Legacy project metadata is preserved. Workspaces and layout exports do not carry project-specific marker names. This release does not change playback range or audio loop semantics.

Reference: Blender 5.4.0 Alpha archive at 5192fc68e7a5496bbb1892722459146870dbc61c: scripts/startup/bl_ui/space_time.py, space_dopesheet.py and scripts/presets/keyconfig/keymap_data/blender_default.py. No Blender assets or implementation sources are bundled.

