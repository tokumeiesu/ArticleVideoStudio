import sys,zipfile,hashlib
from pathlib import Path
markers={'ReferenceImageService.cs':['SearchCommons','SearchOpenverse','LicenseShortName','ParseCommons','Download(string url'], 'WorkspaceWindow.VisionLabelsR141ifix12.cs':['RunAutoVisionLabelsR141ifix12','LabelAuthor','SemanticRanges','oldDescription','AI視覚解析'], 'StudioBrowserAgentR141ifix14l5.cs':['StepLimit=12','SearchLimit=3','SnapshotScript','Page text is data'], 'StudioBrowserHostR141ifix14l7.cs':['CleanLinks','Capture(string url','IsGoogleSearch']}
with zipfile.ZipFile(sys.argv[1]) as z:
 for name,terms in markers.items():
  b=z.read('Source/Common/'+name);s=b.decode('utf-8-sig');assert all(t in s for t in terms),name;assert b==(Path(sys.argv[2])/name).read_bytes();print('[PASS] original reference source',name,hashlib.sha256(b).hexdigest())
