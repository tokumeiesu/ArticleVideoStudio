import sys,zipfile,hashlib
from pathlib import Path
markers={'StudioDawTempo362.cs':['Ppq=480','Grid(','NewScore'], 'StudioMidiClockFix52.cs':['Seconds(double tick)','Tick(double seconds)'], 'WorkspaceWindow.Music354.cs':['BuildMusicTransport354','BuildMusicBrowser354','MusicPianoPane354'], 'WorkspaceWindow.Daw362.cs':['BuildTrackMixer362','OpenProjectTempo362','MAIN L','GainLabel'], 'StudioDaw357.cs':['ChordScore','Pitches']}
with zipfile.ZipFile(sys.argv[1]) as z:
 for name,terms in markers.items():
  b=z.read('Source/Common/'+name);s=b.decode('utf-8-sig');assert all(t in s for t in terms),name;assert b==(Path(sys.argv[2])/name).read_bytes();print('[PASS] original DAW source',name,hashlib.sha256(b).hexdigest())
