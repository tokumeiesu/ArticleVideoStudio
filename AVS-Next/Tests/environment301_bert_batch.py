"""Fixture-only ORT session lifetime and BERT alignment; not real inference."""
import ctypes as C, pathlib, re, subprocess, tempfile, unittest, importlib.util
import environment279_aivis_acoustic as old
ROOT=pathlib.Path(__file__).resolve().parents[1]
class Part(C.Structure):
 _fields_=[('ids',C.POINTER(C.c_int64)),('repeats',C.POINTER(C.c_int32)),('n',C.c_int),('phones',C.c_int),('out',C.POINTER(C.c_float)),('capacity',C.c_size_t),('written',C.c_size_t)]
class Batch(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  tmp=tempfile.TemporaryDirectory();cls.addClassCleanup(tmp.cleanup);t=pathlib.Path(tmp.name)
  (t/'onnxruntime_c_api.h').write_text(old.HEADER)
  source=old.FIXTURE.replace('static int live=0','static int loads=0;int fixture_loads(void){return loads;}static int live=0').replace('mode=m;calls=0;','mode=m;calls=0;loads=0;').replace('static OrtStatus*session(Obj*e,const char*p,Obj*o,Obj**out){return make(out);}','static OrtStatus*session(Obj*e,const char*p,Obj*o,Obj**out){loads++;return make(out);}')
  source=source.replace('*n=mode==1?5:11','*n=mode==1?1:3')
  source=re.sub(r'static const char\*names\[\]=\{[^;]+;', 'static const char*names[]={"input_ids","attention_mask","token_type_ids"};',source).replace('mode==2&&i==5','mode==2&&i==1')
  a=source.index('static OrtStatus*type(');b=source.index('static OrtStatus*cast',a)
  source=source[:a]+'''static OrtStatus*type(Obj*s,size_t i,Obj**out){Obj*p=newobj();p->kind=7;p->rank=2;p->dim[0]=1;p->dim[1]=mode==3?99:-1;*out=p;return NULL;}\n'''+source[b:]
  a=source.index('static OrtStatus*run(');b=source.index('static OrtStatus*is(',a)
  source=source[:a]+'''static float raw[202*1024];
static OrtStatus*run(Obj*s,const void*r,const char*const*n,const Obj*const*v,size_t count,const char*const*o,size_t no,Obj**out){calls++;if(mode==4||(mode==6&&calls==2))return newobj();int len=v[0]->dim[1];int64_t*ids=v[0]->data;for(int i=0;i<len;i++){if(((int64_t*)v[1]->data)[i]!=1||((int64_t*)v[2]->data)[i]!=0)return newobj();for(int k=0;k<1024;k++)raw[i*1024+k]=(float)(ids[i]+k)/2048.f;}if(mode==7)raw[0]=NAN;Obj*p=newobj();p->kind=1;p->rank=2;p->dim[0]=len;p->dim[1]=mode==5?512:1024;p->data=raw;*out=p;return NULL;}\n'''+source[b:]
  (t/'fixture.c').write_text(source)
  subprocess.run(['cc','-std=c11','-shared','-fPIC',str(t/'fixture.c'),'-o',str(t/'fixture.so')],check=True)
  subprocess.run(['cc','-std=c11','-shared','-fPIC','-I'+str(t),str(ROOT/'Core/native_voice/bert278.c'),'-lm','-ldl','-o',str(t/'bridge.so')],check=True)
  cls.fixture=C.CDLL(str(t/'fixture.so'));cls.lib=C.CDLL(str(t/'bridge.so'));cls.runtime=str(t/'fixture.so').encode();cls.model=t/'model.onnx';cls.model.write_bytes(b'x'*64)
  cls.batch=cls.lib.avs_aivis_bert301_batch;cls.batch.argtypes=[C.c_char_p,C.c_char_p,C.POINTER(Part),C.c_int];cls.batch.restype=C.c_int
  cls.single=cls.lib.avs_aivis_bert278_run;cls.single.argtypes=[C.c_char_p,C.c_char_p,C.POINTER(C.c_int64),C.POINTER(C.c_int32),C.c_int,C.c_int,C.POINTER(C.c_float),C.c_size_t];cls.single.restype=C.c_int
 def call(self,count=4,mode=0,bad=None,missing=False):
  self.fixture.fixture_mode(mode);n=min(5,max(1,count));parts=(Part*n)();keep=[]
  for i in range(n):
   k=3+i;ids=(C.c_int64*k)(1,*range(5,5+k-2),2);reps=(C.c_int32*k)(1,*([2]*(k-2)),1);phones=sum(reps);out=(C.c_float*(1024*phones))();keep.append((ids,reps,out));parts[i]=Part(ids,reps,k,phones,out,len(out),999)
  if bad=='ids':keep[-1][0][1]=3
  if bad=='repeats':keep[-1][1][1]=-1
  if bad=='capacity':parts[-1].capacity-=1
  rc=self.batch(b'/missing.so' if missing else self.runtime,str(self.model).encode(),parts,count)
  self.assertEqual(self.fixture.fixture_live(),0);return rc,parts,keep
 def test_four_shapes_and_alignment(self):
  rc,parts,keep=self.call();self.assertEqual(rc,0);self.assertEqual(self.fixture.fixture_loads(),1);self.assertEqual(self.fixture.fixture_calls(),4)
  for p,(ids,reps,out) in zip(parts,keep):
   self.assertEqual(p.written,p.capacity)
   for k in range(1024):self.assertEqual(list(out[k*p.phones:(k+1)*p.phones]),[(v+k)/2048 for v,r in zip(ids,reps) for _ in range(r)])
 def test_single_legacy_equivalence(self):
  rc,p,keep=self.call(1);self.assertEqual(rc,0);ids,reps,out=keep[0];other=(C.c_float*len(out))();self.fixture.fixture_mode(0);self.assertEqual(self.single(self.runtime,str(self.model).encode(),ids,reps,p[0].n,p[0].phones,other,len(other)),0);self.assertEqual(list(out),list(other));self.assertEqual(self.fixture.fixture_live(),0)
 def test_preflight_before_load(self):
  for bad in ('ids','repeats','capacity'):
   rc,p,_=self.call(bad=bad);self.assertNotEqual(rc,0);self.assertEqual([x.written for x in p],[0]*4);self.assertEqual(self.fixture.fixture_loads(),0)
 def test_mid_group_failure(self):
  rc,p,_=self.call(mode=6);self.assertNotEqual(rc,0);self.assertEqual([x.written for x in p],[0]*4);self.assertEqual(self.fixture.fixture_calls(),2);self.assertEqual(self.fixture.fixture_loads(),1);self.assertEqual(self.call()[0],0)
 def test_graph_validation(self):
  for mode in (1,2,3,4,5,7):
   rc,p,_=self.call(mode=mode);self.assertNotEqual(rc,0);self.assertEqual([x.written for x in p],[0]*4)
 def test_limits_missing_runtime_retry(self):
  for n in (0,5):self.assertNotEqual(self.call(n)[0],0);self.assertEqual(self.fixture.fixture_loads(),0)
  rc,p,_=self.call(missing=True);self.assertNotEqual(rc,0);self.assertEqual([x.written for x in p],[0]*4);self.assertEqual(self.call()[0],0)
 def test_android_export_gate(self):
  spec=importlib.util.spec_from_file_location('build301',ROOT/'Adapters/Android/voice_build275.py');build=importlib.util.module_from_spec(spec);spec.loader.exec_module(build)
  names=['avs_aivis_bert278_'+suffix for suffix in ('abi','run','align')]+['avs_aivis_bert301_batch','avs_aivis300_batch','avs_aivis279_run','avs_aivis279_abi']
  text=lambda rows:'\n'.join('00000001 T '+name for name in rows)
  build.verify_bridge_symbols(text(names))
  for name in names:
   with self.assertRaisesRegex(RuntimeError,name):build.verify_bridge_symbols(text([x for x in names if x!=name]))
 def test_source_contract(self):
  legacy=(ROOT.parent/'Source/Common/StudioAivisOnnx343.Frontend.cs').read_text();self.assertIn('BERT output must be tokens x 1024',legacy);self.assertIn('BERT and acoustic sessions never overlap',legacy)
  dart=(ROOT/'Flutter/lib/bundled_aivis_frontend.dart').read_text();self.assertIn('avs_aivis_bert301_batch',dart);self.assertIn('runBundledAivisBertBatch301(plans,cancel)',dart);self.assertIn('inferencePeak(InferenceWork.bert',dart);self.assertIn('await _valid(model,_bertHash,_bertMax)',dart);self.assertIn('arena.releaseAll()',dart);self.assertLess(dart.index('final features=await runBundledAivisBertBatch301(plans,cancel)'),dart.index('final waves=await inferenceMemory.run'))
if __name__=='__main__':unittest.main(verbosity=2)
