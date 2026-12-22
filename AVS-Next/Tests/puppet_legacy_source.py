import sys,zipfile,hashlib
from pathlib import Path
markers={'InpReaderR141h1.cs':['TRNSRTS','TEX_SECT','EXT_SECT','LoadCommon','Affine Compose'],'WorkspaceWindow.PuppetModeling351.cs':['ApplyParts351','Subdivide351','HasDeformation351','NewParameter351'],'WorkspaceWindow.InochiDockR141h3a.cs':['BuildInochiParametersR141h4a','subdivide351','BuildInochiDockR141h3a'],'StudioInochiAssetR141h2f.cs':['DecodeR141h7','LegacyTextures']}
with zipfile.ZipFile(sys.argv[1]) as z:
 for name,terms in markers.items():
  b=z.read('Source/Common/'+name);s=b.decode('utf-8-sig');assert all(t in s for t in terms);assert b==(Path(sys.argv[2])/name).read_bytes();print('[PASS] original puppet source',name,hashlib.sha256(b).hexdigest())
