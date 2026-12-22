"""Linked CORE ABI host fixture and actual legacy XCFramework staging helpers.
No iPhoneOS SDK or official CORE/model inference implied."""
import hashlib,json,plistlib,struct,sys,tempfile,unittest,zipfile
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch
import environment275_android_voice as android
ROOT=android.ROOT;A=ROOT/'Adapters/iOS';sys.path.insert(0,str(A))
import voice_build276 as b,apple_voice_bundle as v,apple_ai_bundle as ai
class Native(android.Native):
 LINKED=True

def thin(platform=2,dependency=None):
    cmds=struct.pack('<6I',0x32,24,platform,0x100000,0x1b0000,0);n=1
    if dependency:
        dep=dependency.encode()+b'\0';dep+=b'\0'*(-len(dep)%8);cmds+=struct.pack('<6I',0xc,24+len(dep),24,0,0,0)+dep;n+=1
    return struct.pack('<8I',0xfeedfacf,ai.CPU['arm64'],0,6,n,len(cmds),0,0)+cmds
class Assets(unittest.TestCase):
 def setUp(self):
    self.t=tempfile.TemporaryDirectory();self.addCleanup(self.t.cleanup);self.r=Path(self.t.name)
 def test_legacy_source(self):
    old=ROOT.parent/'ManagerRelease/AppleKit'
    if old.is_dir():self.assertEqual((old/'apple_ai_bundle.py').read_bytes(),(A/'apple_ai_bundle.py').read_bytes())
    legacy=ROOT.parent/'Source/Common/StudioAppleVoice342.cs'
    if legacy.exists():self.assertIn('voicevox_onnxruntime_init_once',legacy.read_text())
    self.assertIn('voice_bundle().attach',(A/'build_adapter.py').read_text());self.assertIn('AvsVoice.framework/AvsVoice',(A/'native_library.dart').read_text())
 def test_release_and_cache(self):
    name='voicevox_onnxruntime-ios-xcframework-1.17.3.zip';url=f'https://github.com/{v.ORT}/releases/download/{v.ORT_TAG}/{name}'
    def response(u):return json.dumps({'tag_name':v.ORT_TAG,'assets':[{'id':42,'name':name,'browser_download_url':url,'size':4}]}).encode()
    self.assertEqual(v.release_asset(v.ORT,v.ORT_TAG,name,response),(url,'',4))
    with patch.object(ai,'fetch',side_effect=lambda u,p,n:p.write_bytes(b'test')) as f:
        p=v.acquire(self.r,url,'',4);self.assertEqual(v.acquire(self.r,url,'',4),p);self.assertEqual(f.call_count,1);p.write_bytes(b'evil');self.assertRaises(ValueError,v.acquire,self.r,url,'',4)
    self.assertRaises(ValueError,v.acquire,self.r,'https://github.com/evil/foo/releases/download/x/run','',4)
 def test_framework_and_privacy(self):
    name='voicevox_core';xc=name+'.xcframework';fw=xc+'/ios-arm64/'+name+'.framework';info={'AvailableLibraries':[{'LibraryIdentifier':'ios-arm64','LibraryPath':name+'.framework','SupportedPlatform':'ios','SupportedArchitectures':['arm64']}]}
    for platform in (2,7):
        p=self.r/f'{platform}.zip';work=self.r/f'work{platform}';work.mkdir();stage=self.r/f'stage{platform}'
        with zipfile.ZipFile(p,'w') as z:
            z.writestr(xc+'/Info.plist',plistlib.dumps(info));z.writestr(fw+'/Info.plist',plistlib.dumps({'CFBundleExecutable':name}));z.writestr(fw+'/'+name,thin(platform,b.ORT));z.writestr(fw+'/PrivacyInfo.xcprivacy',plistlib.dumps({'NSPrivacyTracking':False}))
        if platform==7:self.assertRaises(ValueError,v.ios_framework,p,name,work,stage)
        else:
            self.assertEqual(v.ios_framework(p,name,work,stage)['dependencies'],[b.ORT]);self.assertTrue((stage/(name+'.framework')/'PrivacyInfo.xcprivacy').is_file())
 def test_attach_and_reject(self):
    stage=self.r/'Voice276/bundle';root=stage/b.RES;(root/'dictionary').mkdir(parents=True);(root/'notices').mkdir();(root/'notices/core-LICENSE').write_text('fixture core');(root/'notices/ort-LICENSE').write_text('fixture ort')
    for name,size in v.SIZES.items():
        with (root/'dictionary'/name).open('wb') as f:f.truncate(size)
    receipt={'status':'PACKAGED_NOT_RUNTIME_TESTED','core':v.TAG,'ort':v.ORT_TAG,'core_sha256':'a'*64,'ort_sha256':'b'*64,'ort_upstream_digest':False,'dictionary_sha256':v.DICT_SHA,'platform':'ios','arch':'arm64'}
    (root/'receipt.json').write_text(json.dumps(receipt));(root/b.MANIFEST).write_text(json.dumps({'abi':275,'files':b.files(root)}))
    for name,dep in zip(b.NAMES,(b.ORT,None,b.CORE)):
        fw=stage/'Frameworks'/(name+'.framework');fw.mkdir(parents=True);(fw/name).write_bytes(thin(dependency=dep));(fw/'Info.plist').write_bytes(plistlib.dumps({'CFBundleExecutable':name,'CFBundleSupportedPlatforms':['iPhoneOS'],'CFBundlePackageType':'FMWK'}))
    self.assertEqual(b.verify(stage),12);app=self.r/'AVS.app';(app/'Frameworks').mkdir(parents=True);b.attach(SimpleNamespace(work=self.r),app);self.assertEqual(b.verify(app),12);self.assertRaises(ValueError,b.attach,SimpleNamespace(work=self.r),app)
    p=app/'Frameworks/AvsVoice.framework/AvsVoice';p.write_bytes(thin(dependency='@rpath/foreign.framework/foreign'));self.assertRaises(ValueError,b.verify,app);p.write_bytes(thin(dependency=b.CORE));(app/b.RES/'dictionary/unk.dic').write_bytes(b'evil');self.assertRaises(ValueError,b.verify,app)
 def test_failed_legacy_stage(self):
    with patch.object(v,'release_asset',side_effect=ValueError('fixture unavailable')):
        self.assertRaisesRegex(RuntimeError,'staging failed',b.prepare,SimpleNamespace(work=self.r,source=ROOT))
    self.assertFalse((self.r/'Voice276/bundle/Frameworks/AvsVoice.framework').exists())
if __name__=='__main__':unittest.main(verbosity=2)
