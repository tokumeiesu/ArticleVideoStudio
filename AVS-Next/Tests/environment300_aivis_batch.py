"""Host mock ORT tests of bounded session reuse (not real ONNX inference)."""
import ctypes as C, pathlib, subprocess, tempfile, unittest, io, wave
import environment279_aivis_acoustic as old
ROOT=pathlib.Path(__file__).resolve().parents[1]
class Part(C.Structure):
 _fields_=[('phones',C.POINTER(C.c_int64)),('tones',C.POINTER(C.c_int64)),('language',C.POINTER(C.c_int64)),('n',C.c_int),('bert',C.POINTER(C.c_float)),('out',C.POINTER(C.c_uint8)),('cap',C.c_size_t),('written',C.c_size_t)]
class Batch(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  tmp=tempfile.TemporaryDirectory();cls.addClassCleanup(tmp.cleanup);t=pathlib.Path(tmp.name)
  (t/'onnxruntime_c_api.h').write_text(old.HEADER)
  source=old.FIXTURE.replace('static int live=0','static int loads=0;int fixture_loads(void){return loads;}static int live=0').replace('mode=m;calls=0;','mode=m;calls=0;loads=0;') # fixture uses Obj aliases
  source=source.replace('static OrtStatus*session(Obj*e,const char*p,Obj*o,Obj**out){return make(out);}', 'static OrtStatus*session(Obj*e,const char*p,Obj*o,Obj**out){loads++;return make(out);}')
  source=source.replace('if(mode==4)return newobj();','if(mode==4||(mode==6&&calls==2))return newobj();')
  assert 'loads++;' in source
  (t/'fixture.c').write_text(source)
  subprocess.run(['cc','-shared','-fPIC',str(t/'fixture.c'),'-o',str(t/'fixture.so')],check=True)
  subprocess.run(['cc','-std=c11','-shared','-fPIC','-I'+str(t),str(old.SOURCE),'-lm','-ldl','-o',str(t/'bridge.so')],check=True)
  cls.fixture=C.CDLL(str(t/'fixture.so'));cls.lib=C.CDLL(str(t/'bridge.so'));cls.runtime=str(t/'fixture.so').encode();cls.model=t/'model.aivmx';cls.model.write_bytes(b'x'*64)
  cls.batch=cls.lib.avs_aivis300_batch;cls.batch.argtypes=[C.c_char_p,C.c_char_p,C.POINTER(Part),C.c_int,C.POINTER(C.c_float),C.c_int,C.c_float,C.c_float];cls.batch.restype=C.c_int
 def call(self,count=4,mode=0,bad=False,missing=False):
  self.fixture.fixture_mode(mode);n=min(5,max(1,count));parts=(Part*n)();keep=[];style=(C.c_float*256)(*[.1]*256)
  for i in range(n):
   k=3+i;ids=(C.c_int64*k)(*range(k));feat=(C.c_float*(1024*k))(*([0 if bad and i==n-1 else .1]*(1024*k)));out=(C.c_uint8*(44+16000*120))();keep.append((ids,feat,out));parts[i]=Part(ids,ids,ids,k,feat,out,len(out),999)
  rc=self.batch(b'/missing.so' if missing else self.runtime,str(self.model).encode(),parts,count,style,16000,1,1)
  self.assertEqual(self.fixture.fixture_live(),0);return rc,parts,keep
 def test_four_shapes_one_session(self):
  rc,p,keep=self.call();self.assertEqual(rc,0);self.assertEqual(self.fixture.fixture_loads(),1);self.assertEqual(self.fixture.fixture_calls(),4)
  for row,(_,_,out) in zip(p,keep):
   self.assertEqual(row.written,52)
   with wave.open(io.BytesIO(bytes(out[:row.written]))) as w:self.assertEqual((w.getnframes(),w.getframerate()),(4,16000))
 def test_one_part(self):
  self.assertEqual(self.call(1)[0],0);self.assertEqual(self.fixture.fixture_loads(),1)
 def test_mid_batch_failure_discards_all(self):
  rc,p,_=self.call(mode=6);self.assertNotEqual(rc,0);self.assertEqual([r.written for r in p],[0]*4);self.assertEqual(self.fixture.fixture_calls(),2);self.assertEqual(self.fixture.fixture_loads(),1);self.assertEqual(self.call()[0],0)
 def test_preflight_all_before_loading(self):
  rc,p,_=self.call(bad=True);self.assertNotEqual(rc,0);self.assertEqual(self.fixture.fixture_loads(),0);self.assertEqual([r.written for r in p],[0]*4)
 def test_count_limits(self):
  for n in (0,5):self.assertNotEqual(self.call(n)[0],0);self.assertEqual(self.fixture.fixture_loads(),0)
 def test_missing_runtime_and_retry(self):
  rc,p,_=self.call(missing=True);self.assertNotEqual(rc,0);self.assertEqual([r.written for r in p],[0]*4);self.assertEqual(self.call()[0],0)
 def test_source_contract(self):
  legacy=(ROOT.parent/'Source/Common/StudioAivisOnnx343.Frontend.cs').read_text();self.assertIn('RenderBatch442Async',legacy);self.assertIn('start==0?1:4',legacy)
  dart=(ROOT/'Flutter/lib/bundled_aivis_frontend.dart').read_text();score=(ROOT/'Flutter/lib/aivis_score296.dart').read_text()
  self.assertIn('avs_aivis300_batch',dart);self.assertIn('runBundledAivisBertBatch301(plans,cancel)',dart);self.assertIn('inferencePeak(InferenceWork.speech',dart);self.assertIn('arena.releaseAll()',dart);self.assertIn('scoreSources(style,list)',score);self.assertIn('at==0?1:4',score);self.assertIn('finally{sources.clear();prepared.clear();}',score)
if __name__=='__main__':unittest.main(verbosity=2)
