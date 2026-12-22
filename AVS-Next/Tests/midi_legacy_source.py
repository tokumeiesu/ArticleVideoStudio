import sys,zipfile,hashlib
from pathlib import Path
markers={'StudioMidiScoreR136m.cs':['Preserve non-note events','BindLyricsR141c3','BuiltinSound362','WithProgram362'], 'StudioMidiRenderR137.cs':['RenderScore363','Harmonic533','Drum354','MaxSeconds=180'], 'WorkspaceWindow.MidiEditorR136m.cs':['DrawVelocity357','EditLyricR141c3','autoSave363','FocusNotes'], 'WorkspaceWindow.Music354.cs':['MusicPianoPane354','BuildMusicBrowser354'], 'StudioPianoSingingE10d2a.cs':['PlanCore422','Tick120','UST Version1.2']}
with zipfile.ZipFile(sys.argv[1]) as z:
 for name,terms in markers.items():
  b=z.read('Source/Common/'+name);s=b.decode('utf-8-sig');assert all(t in s for t in terms),name;assert b==(Path(sys.argv[2])/name).read_bytes();print('[PASS] original MIDI source',name,hashlib.sha256(b).hexdigest())
