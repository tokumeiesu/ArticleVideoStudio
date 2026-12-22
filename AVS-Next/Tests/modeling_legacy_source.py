import sys,zipfile,hashlib
from pathlib import Path
markers={'WorkspaceWindow.ModelingFix54.cs':['BuildModelingDockFix54','BuildMaterialDockFix64','BuildUvDockFix65','BuildSculptDockFix67','BuildRigDockFix68','ReadMeshFolder532','CommitMeshFolder532'],'StudioMeshMaterialsFix64.cs':['Palette','ProjectUv','Metallic','Roughness'],'StudioUvEditor461.cs':['Transform','Islands','PackGroups'],'StudioMeshSculptFix67.cs':['Brush','Dab'],'StudioRigFix68.cs':['World','Joint'],'StudioMeshSkinFix69.cs':['Auto','Deform','SetWeight']}
with zipfile.ZipFile(sys.argv[1]) as z:
 for name,terms in markers.items():
  b=z.read('Source/Common/'+name);s=b.decode('utf-8-sig');assert all(t in s for t in terms);assert b==(Path(sys.argv[2])/name).read_bytes();print('[PASS] original modeling source',name,hashlib.sha256(b).hexdigest())
