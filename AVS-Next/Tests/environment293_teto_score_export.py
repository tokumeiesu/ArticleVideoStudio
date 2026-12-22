import base64,io,json,pathlib,runpy,struct,tempfile,unittest,zipfile,os,shlex,subprocess,sys
from unittest.mock import patch,Mock
ROOT=pathlib.Path(__file__).resolve().parents[1]
F=runpy.run_path(str(ROOT/'Tests/environment281_teto_preparation.py'));M=F['m']
PLAN={'segments':[{'length':120,'tone':63,'lyric':'あ','intensity':90},{'length':90,'tone':60,'lyric':'R','intensity':0},{'length':240,'tone':60,'lyric':'な','intensity':80},{'length':180,'tone':60,'lyric':'R','intensity':0}],'length':630,'volume':1}
class Export(unittest.TestCase):
 def test_draft(self):
  r=M.export_score(PLAN);self.assertEqual(r['score']['ppq'],480);self.assertEqual(r['score']['tempos'],[{'tick':0,'usPerQuarter':500000}]);self.assertEqual([(n['start'],n['duration'],n['pitch'],n['velocity']) for n in r['score']['notes']],[(0,120,63,114),(210,240,60,102)]);self.assertEqual([n['lyric'] for n in r['lyrics']],['あ','な']);self.assertFalse(r['renderer_verified'])
 def test_ust(self):
  r=M.export_score(PLAN);self.assertIn('Length=90\nLyric=R\nNoteNum=60\nIntensity=0',r['ust']);self.assertEqual(r['ust'].count('Length='),4);self.assertTrue(r['ust'].endswith('[#TRACKEND]\n'))
 def test_midi_events(self):
  b=base64.b64decode(M.export_score(PLAN)['midi']);self.assertEqual(b[:14],b'MThd'+struct.pack('>IHHH',6,0,1,480));self.assertEqual(b[14:18],b'MTrk');self.assertEqual(struct.unpack('>I',b[18:22])[0],len(b)-22)
  self.assertEqual(b[22:],b'\x00\xff\x51\x03\x07\xa1\x20\x00\xff\x05\x03'+ 'あ'.encode()+b'\x00\x90\x3f\x72\x78\x80\x3f\x00\x5a\xff\x05\x03'+'な'.encode()+b'\x00\x90\x3c\x66\x81\x70\x80\x3c\x00\x81\x34\xff\x2f\x00')
 def test_bad_plan(self):
  for p in [dict(PLAN,length=999),dict(PLAN,volume=float('nan')),dict(PLAN,segments=[dict(PLAN['segments'][0],lyric='x\nNoteNum=99')]),dict(PLAN,segments=[dict(PLAN['segments'][1],intensity=2)])]:
   with self.assertRaises(ValueError):M.export_score(p)
 def test_aliases_and_corruption(self):
  with tempfile.TemporaryDirectory() as td:
   root=pathlib.Path(td);z=root/'bank.zip';tree=root/'tree';tree.mkdir()
   entries={**F['BASE'],'bank/oto.ini':'あ.wav=あ,0,0,0,0,0\nあ.wav=a な,0,0,0,0,0'.encode('cp932')}
   with zipfile.ZipFile(z,'w') as a:
    for k,v in entries.items():a.writestr(k,v)
   M.inspect_bank(z,tree);r=M.alias_preflight(z,tree,PLAN);self.assertEqual(r['alias_candidates'],[{'lyric':'あ','exact':True,'candidates':['あ']},{'lyric':'な','exact':False,'candidates':['a な']}]);self.assertFalse(r['renderer_verified']);(tree/'bank/oto.ini').write_text('corrupt')
   with self.assertRaises(ValueError):M.alias_preflight(z,tree,PLAN)
 def test_dispatch(self):
  r=json.loads(M.dispatch(json.dumps({'op':'export_score','plan':PLAN})));self.assertTrue(r['ok']);self.assertFalse(r['recipe']['renderer_verified']);self.assertFalse(json.loads(M.dispatch('{"op":"synthesize"}'))['ok'])
 def test_wiring(self):
  s=(ROOT/'Flutter/lib/bundled_teto_preparation.dart').read_text();self.assertIn("'op':'alias_preflight'",s);self.assertIn("r['renderer_verified']!=false",s);self.assertIn('score.mid',s);self.assertIn('score.ust',s);self.assertIn('exportMobileTetoScore(context)',(ROOT/'Flutter/lib/environment_setup.dart').read_text())
 def test_real_cpython_export(self):
  harness=(ROOT/'Tests/environment280_aivis_hub.py').read_text().split("write_text(r\'\'\'",1)[1].split("\'\'\'",1)[0]
  with tempfile.TemporaryDirectory() as td:
   t=pathlib.Path(td);(t/'harness.c').write_text(harness);req=t/'req.json';req.write_text(json.dumps({'op':'export_score','plan':PLAN}));expected=json.loads(M.dispatch(req.read_text()))
   flags=shlex.split(subprocess.check_output(['python3-config','--embed','--cflags','--ldflags'],text=True));home=subprocess.check_output(['python3-config','--prefix'],text=True).strip();minor=f'{sys.version_info.major}.{sys.version_info.minor}'
   for bridge,defines in [('Core/embedded_python/bridge.c',['-DAVS_PRIVATE_HOME']),('Adapters/iOS/ApplePythonBridge264.c',['-pthread'])]:
    exe=t/pathlib.Path(bridge).stem;subprocess.run(['cc',*defines,'-DAVS_PY_MINOR="'+minor+'"',str(ROOT/bridge),str(t/'harness.c'),'-o',str(exe),*flags],check=True)
    out=subprocess.check_output([str(exe),home,str(ROOT/'Flutter/assets/embedded_python/mobile_teto281.py'),str(req)],text=True,timeout=30);self.assertEqual(json.loads(out),expected)
class MacSdk(unittest.TestCase):
 def setUp(self):
  self.a=runpy.run_path(str(ROOT/'Adapters/Android/diffusion_build291.py'));self.g=self.a['install_plan'].__globals__
 def test_brew_install_plan(self):
  with patch.object(sys,'platform','darwin'),patch.dict(self.g,{'mac_brew':lambda:'/opt/homebrew/bin/brew'}):self.assertEqual(self.a['install_plan'](),['/opt/homebrew/bin/brew','install','vulkan-headers','shaderc','spirv-headers'])
  with patch.object(sys,'platform','darwin'),patch.dict(self.g,{'mac_brew':lambda:None}):self.assertIsNone(self.a['install_plan']())
 def test_brew_roots_discover_separate_formulas(self):
  with tempfile.TemporaryDirectory() as td:
   p=pathlib.Path(td);h=p/'opt/vulkan-headers/include/vulkan';h.mkdir(parents=True);(h/'vulkan.hpp').touch();(h/'vulkan.h').touch();c=p/'opt/shaderc/bin';c.mkdir(parents=True);(c/'glslc').touch();sp=p/'opt/spirv-headers/share/cmake/SPIRV-Headers';sp.mkdir(parents=True);(sp/'SPIRV-HeadersConfig.cmake').touch()
   with patch.object(sys,'platform','darwin'),patch.dict(self.g,{'mac_brew':lambda:'brew','loader_tools':lambda n:(p/'ndk',p/'libvulkan.so',p/'nm')}),patch.object(subprocess,'check_output',return_value=str(p)+'\n'),patch.dict(os.environ,{},clear=True):
    r=self.a['discover'](p/'ndk');self.assertEqual(r['headers'],h.parent);self.assertEqual(r['shader'],c/'glslc');self.assertEqual(r['spirv'],sp)
 def test_consent_dialog(self):
  with patch.object(sys,'platform','darwin'),patch.dict(os.environ,{'AVS_ANDROID_VULKAN_SETUP':'ask'}),patch.object(sys,'stdin',None),patch.object(subprocess,'run',return_value=Mock(returncode=0)) as launch:
   self.assertTrue(self.a['approve_install'](['brew','install']));self.assertEqual(launch.call_args.args[0][0],'/usr/bin/osascript');self.assertIn('brew install',launch.call_args.args[0][-1]);launch.return_value.returncode=1;self.assertFalse(self.a['approve_install'](['brew','install']))
 def test_invalid_prefix(self):
  with patch.dict(self.g,{'mac_brew':lambda:'brew'}),patch.object(subprocess,'check_output',return_value='relative'):self.assertEqual(self.a['mac_sdk_roots'](),[])
if __name__=='__main__':unittest.main(verbosity=2)
