import hashlib,sys,zipfile
from pathlib import Path
with zipfile.ZipFile(sys.argv[1]) as z:
 for name,markers in {
  'Program.cs':['DrawPinnedRulerV12248','MakePinnedRulerV12248','TrackActionUi13','FolderChildrenTop350','AddTrackV12159(track.Kind, track.Index + 1','RemoveTrackV12159(track)'],
  'WorkspaceWindow.ConversationR141ifix14j.cs':['RemoveLaneContentsR141ifix14j','元ファイルと素材プールは保持します','FolderIndexFix59().Folders.Any'],
  'WorkspaceWindow.FolderTimelineFix59.cs':['DrawFolderRowsFix59','FolderLabelFix59'],
 }.items():
  b=z.read('Source/Common/'+name);txt=b.decode('utf-8-sig');assert all(x in txt for x in markers),name
  print('[PASS] original timeline source',name,hashlib.sha256(b).hexdigest())
