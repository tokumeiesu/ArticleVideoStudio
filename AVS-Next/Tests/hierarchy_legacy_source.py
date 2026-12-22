import hashlib,sys,zipfile
with zipfile.ZipFile(sys.argv[1]) as z:
 for name,markers in {
 'WorkspaceWindow.HierarchyFix58.cs':['BuildHierarchy','SelectLeaves','フォルダー時間固定','親の時間範囲を設定','内部参照を解除'],
 'WorkspaceWindow.FolderTimelineFix59.cs':['ConfigureFolderMenu339','SetFolderBranch339','CreateChildFolder529','FocusFolder348','ResizeFolderFix59'],
 'StudioHierarchyFix58.cs':['EffectiveRange','Dissolve','LocalPose'],
 }.items():
  b=z.read('Source/Common/'+name); t=b.decode('utf-8-sig'); assert all(m in t for m in markers),(name,[m for m in markers if m not in t]); print('[PASS] original hierarchy source',name,hashlib.sha256(b).hexdigest())
