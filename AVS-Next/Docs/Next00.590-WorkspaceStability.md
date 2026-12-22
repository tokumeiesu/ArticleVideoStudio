# 00.590 Workspace Stability
- Windows pool file picker uses an isolated STA Windows PowerShell/WinForms process. Cancel kills the helper; other OS use existing file_selector. Windows shell dialog itself can still hang, but no longer runs on the Flutter platform thread. Project open uses the same helper. Windows PowerShell availability and actual UI are not verified here.
- Preview title toolbar uses the existing wide-dock header with overflow; no duplicate body transport row. Existing custom layout is preserved.
- Explicit project open icon on compact and wide screens, uses existing JSON load validation and path, stops playback.
- MIDI error messages stay in the existing fixed-height roll status; lyric/start conflicts and overlapping singing notes are checked before publication. Standard polyphonic instrumental MIDI is retained. Raw external SMF metadata may still fail Core validation, reported locally.
- Camera/light selection no longer switches the 3D view mode; explicit camera-view action still switches. New empty 3D workspace creates only the ordinary scene folder with default camera/light, no mesh. Existing projects and meshes are not removed.
- Static/reference tests only unless a compiler/runtime is separately available. No actual Windows picker/GPU/Flutter operation measured.
