import hashlib,sys,zipfile
with zipfile.ZipFile(sys.argv[1]) as z:
 for name,markers in {
 'Program.cs':['BuildPropertiesDockV12345(readOnly:true)','BuildPropertiesDockV12345()','AddStandaloneVectorV12209','FindFreeVectorLayerV12254','CreateVectorSceneV12195','AddVectorRectangleV12195','AddVectorEllipseV12198'],
 'WorkspaceWindow.MidiEditorR136m.cs':['BuildCreateAssetDockR136m','CreateAssetCardR136m','BuildMidiActionsR136n'],
 'WorkspaceWindow.MidiActionsR136n.cs':['BuildMidiActionsR136n'],
 }.items():
  b=z.read('Source/Common/'+name);t=b.decode('utf-8-sig');assert all(m in t for m in markers),(name,[m for m in markers if m not in t]);print('[PASS] original creation/inspector source',name,hashlib.sha256(b).hexdigest())
