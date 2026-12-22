from pathlib import Path
import hashlib, zipfile, sys
with zipfile.ZipFile(sys.argv[1]) as z:
    source='Source/Common/'
    for file,markers in {
        'Program.cs':['PoolTileR141ifix14','RefreshFilePoolsV12132','EditAssetLabelV12194','RemoveGenericMembershipV12197','MakeUnifiedPoolFilterV12215','MakeBatchToolbarV12224'],
        'WorkspaceWindow.FolderTimelineFix59.cs':['RefreshLiveFolderPool531','BrowsePoolFolder530','SaveTimelineFolder530'],
        'WorkspaceWindow.UnifiedPoolFix48.cs':['BuildAutoLabelSwitchFix48','LabelCheckFix48']
    }.items():
        content=z.read(source+file);txt=content.decode('utf-8-sig');assert all(m in txt for m in markers)
        print('[PASS] Foundation source',file,hashlib.sha256(content).hexdigest())
