import hashlib,sys,zipfile
from pathlib import Path
markers={
 'WorkspaceWindow.Raster349.cs':['BuildRaster349','CommitFolder532','RefreshFolder532','RasterToolsPane350','RasterSubtoolsPane350','RasterPropertiesPane350','RasterColorPane350','RasterLayersPane350','RasterNavigatorPane350','RasterCommandsPane350','Preset(0,"ペン（細線）",3,100)'],
 'WorkspaceWindow.Creative348.cs':['InitializeRasterDocks350','LoadRasterFolder532','CommitRasterFolder532','RasterFolderFingerprint532','H.Descendants(fs,id)','ベクター（表示専用）'],
 'StudioRaster349.cs':['class StudioRaster349','Composite','Layer'],
}
with zipfile.ZipFile(sys.argv[1]) as z:
 for name,terms in markers.items():
  b=z.read('Source/Common/'+name);t=b.decode('utf-8-sig');assert all(m in t for m in terms),(name,[m for m in terms if m not in t])
  if len(sys.argv)>2:assert b==(Path(sys.argv[2])/name).read_bytes()
  print('[PASS] original raster source',name,hashlib.sha256(b).hexdigest())
