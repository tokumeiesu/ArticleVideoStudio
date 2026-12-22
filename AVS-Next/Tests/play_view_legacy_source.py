import hashlib,sys,zipfile
from pathlib import Path
with zipfile.ZipFile(sys.argv[1]) as z:
 for name,markers in {
 'WorkspaceWindow.Viewport347.cs':['BuildPreviewToolbar347','AttachFreePreview347','ResetPreviewMediaTransformV12356c','BuildLoopButtonR141f1','Cube347'],
 'Program.cs':['SetPreviewZoomV1274','UpdatePreviewHostV1276','ResetPreviewMediaTransformV12356c','PositionKeyframesV12285.Clear()','ScaleXKeysV12286.Clear()'],
 'WorkspaceWindow.OutputFix50.cs':['BuildAspectControlsFix50','CaptureScreenshotFix50Async','StudioFrameFormatFix50.Output'],
 }.items():
  b=z.read('Source/Common/'+name);txt=b.decode('utf-8-sig');assert all(x in txt for x in markers),name
  local=Path('/tmp/avs/Source/Common')/name
  if local.exists():assert local.read_bytes()==b,name
  print('[PASS] original play view source',name,hashlib.sha256(b).hexdigest())
