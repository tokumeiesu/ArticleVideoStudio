"""SDK-free checks for actual adapter mutation functions (not platform runtime tests)."""
import sys,tempfile,plistlib,xml.etree.ElementTree as ET
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'Tools'))
import build
from adapter_support import enable_apple_local_speech
with tempfile.TemporaryDirectory() as d:
 app=Path(d);manifest=app/'android/app/src/main/AndroidManifest.xml';manifest.parent.mkdir(parents=True)
 manifest.write_text('<manifest xmlns:android="http://schemas.android.com/apk/res/android"><application android:label="avs"/></manifest>')
 _,_,a=build.load_adapter('android');a.enable_local_speech(app);a.enable_local_speech(app)
 ns='{http://schemas.android.com/apk/res/android}';root=ET.parse(manifest).getroot();assert len([x for x in root.findall('uses-permission') if x.get(ns+'name')=='android.permission.INTERNET'])==1
 assert root.find('application').get(ns+'networkSecurityConfig')=='@xml/avs_local_network'
 assert len([x for x in root.find('application').findall('meta-data') if x.get(ns+'name')=='io.flutter.network-policy' and x.get(ns+'resource')=='@xml/avs_local_network'])==1
 config=ET.parse(manifest.parent/'res/xml/avs_local_network.xml').getroot();assert config.find('base-config').get('cleartextTrafficPermitted')=='false';assert config.find('domain-config/domain').text=='127.0.0.1'
 print('[PASS] Android loopback-only cleartext manifest staging')
 for target,names in [('ios',['Info.plist']),('macos',['Info.plist','DebugProfile.entitlements','Release.entitlements'])]:
  folder=app/target/'Runner';folder.mkdir(parents=True)
  for name in names:(folder/name).write_bytes(plistlib.dumps({'existing':True}))
  enable_apple_local_speech(app,target)
  for name in names:
   p=plistlib.loads((folder/name).read_bytes());assert p['existing'] is True
   if target=='ios':assert p['NSAppTransportSecurity']=={'NSAllowsLocalNetworking':True}
   elif name=='Info.plist':assert p['NSMicrophoneUsageDescription']
   else:assert p['com.apple.security.network.client'] is True and p['com.apple.security.device.audio-input'] is True
  print('[PASS] Apple local speech staging',target)
