import sys,zipfile,hashlib
from pathlib import Path
markers={'StudioAnimationEngine07.cs':['SegmentProgressFix75','ease-in-out','step'],'StudioKeyMoveFix74.cs':['Plan','Apply','remaining'],'WorkspaceWindow.KeyCurvesFix75.cs':['DrawKeyCurvesFix75','KeyCurveMenuFix75'],'WorkspaceWindow.KeyMoveFix74.cs':['KeyMoveCommandFix74','AddKeyMoveMenuFix74'],'StudioAssetActionsFix76.cs':['Validate','RetimeKeyFix77','EvaluateTrack'],'WorkspaceWindow.AssetActionsFix76.cs':['BuildAssetActionDockFix77','DrawTimeline'],'WorkspaceWindow.AssetGraphFix78.cs':['BuildAssetGraphDockFix78','InvalidatePreview']}
with zipfile.ZipFile(sys.argv[1]) as z:
 for name,terms in markers.items():
  b=z.read('Source/Common/'+name);s=b.decode('utf-8-sig');assert all(t in s for t in terms);assert b==(Path(sys.argv[2])/name).read_bytes();print('[PASS] original animation source',name,hashlib.sha256(b).hexdigest())
