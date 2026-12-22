"""Acoustic PCM, input ABI and resource ownership checks. Fixture ORT only;
never use this test header to compile a production app."""
import ctypes as C, math, struct, subprocess, tempfile, unittest, wave, io
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
SOURCE=ROOT/'Core/native_voice/acoustic279.c'
# Test-only API table; intentionally not binary-compatible with upstream ORT.
HEADER=r'''
#pragma once
#include <stddef.h>
#include <stdint.h>
#define ORT_API_CALL
#define ORT_LOGGING_LEVEL_WARNING 2
#define ORT_DISABLE_ALL 0
#define OrtArenaAllocator 1
#define OrtMemTypeDefault 0
typedef enum {ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT=1,ONNX_TENSOR_ELEMENT_DATA_TYPE_INT64=7} ONNXTensorElementDataType;
typedef struct Obj {int rank,kind;int64_t dim[3];void*data;} Obj;
typedef Obj OrtEnv;typedef Obj OrtSessionOptions;typedef Obj OrtSession;typedef Obj OrtMemoryInfo;typedef Obj OrtValue;typedef Obj OrtTypeInfo;typedef Obj OrtTensorTypeAndShapeInfo;typedef Obj OrtStatus;
typedef struct OrtAllocator {void(*Free)(struct OrtAllocator*,void*);} OrtAllocator;
typedef struct OrtApi {
 OrtStatus*(*CreateEnv)(int,const char*,OrtEnv**);OrtStatus*(*CreateSessionOptions)(OrtSessionOptions**);
 OrtStatus*(*SetIntraOpNumThreads)(OrtSessionOptions*,int);OrtStatus*(*SetInterOpNumThreads)(OrtSessionOptions*,int);
 OrtStatus*(*DisableCpuMemArena)(OrtSessionOptions*);OrtStatus*(*DisableMemPattern)(OrtSessionOptions*);OrtStatus*(*SetSessionGraphOptimizationLevel)(OrtSessionOptions*,int);
 OrtStatus*(*CreateSession)(OrtEnv*,const char*,OrtSessionOptions*,OrtSession**);OrtStatus*(*GetAllocatorWithDefaultOptions)(OrtAllocator**);
 OrtStatus*(*SessionGetInputCount)(OrtSession*,size_t*);OrtStatus*(*SessionGetOutputCount)(OrtSession*,size_t*);
 OrtStatus*(*SessionGetInputName)(OrtSession*,size_t,OrtAllocator*,char**);OrtStatus*(*SessionGetOutputName)(OrtSession*,size_t,OrtAllocator*,char**);
 OrtStatus*(*CreateCpuMemoryInfo)(int,int,OrtMemoryInfo**);OrtStatus*(*SessionGetInputTypeInfo)(OrtSession*,size_t,OrtTypeInfo**);
 OrtStatus*(*CastTypeInfoToTensorInfo)(OrtTypeInfo*,const OrtTensorTypeAndShapeInfo**);OrtStatus*(*GetTensorElementType)(const OrtTensorTypeAndShapeInfo*,ONNXTensorElementDataType*);
 OrtStatus*(*GetDimensionsCount)(const OrtTensorTypeAndShapeInfo*,size_t*);OrtStatus*(*GetDimensions)(const OrtTensorTypeAndShapeInfo*,int64_t*,size_t);
 OrtStatus*(*CreateTensorWithDataAsOrtValue)(const OrtMemoryInfo*,void*,size_t,const int64_t*,size_t,ONNXTensorElementDataType,OrtValue**);
 OrtStatus*(*Run)(OrtSession*,const void*,const char*const*,const OrtValue*const*,size_t,const char*const*,size_t,OrtValue**);
 OrtStatus*(*IsTensor)(const OrtValue*,int*);OrtStatus*(*GetTensorTypeAndShape)(const OrtValue*,OrtTensorTypeAndShapeInfo**);OrtStatus*(*GetTensorMutableData)(OrtValue*,void**);
 void(*ReleaseStatus)(OrtStatus*);void(*ReleaseTypeInfo)(OrtTypeInfo*);void(*ReleaseTensorTypeAndShapeInfo)(OrtTensorTypeAndShapeInfo*);void(*ReleaseValue)(OrtValue*);void(*ReleaseMemoryInfo)(OrtMemoryInfo*);void(*ReleaseSession)(OrtSession*);void(*ReleaseSessionOptions)(OrtSessionOptions*);void(*ReleaseEnv)(OrtEnv*);
} OrtApi;
typedef struct OrtApiBase{const OrtApi*(*GetApi)(uint32_t);} OrtApiBase;
'''
FIXTURE=r'''
#include "onnxruntime_c_api.h"
#include <stdlib.h>
#include <string.h>
#include <math.h>
static int live=0,mode=0,calls=0;static float length=0,noise=0;static float samples[]={-.5f,0,.5f,2};
int fixture_live(void){return live;}int fixture_calls(void){return calls;}float fixture_length(void){return length;}float fixture_noise(void){return noise;}
void fixture_mode(int m){mode=m;calls=0;}
static Obj*newobj(void){live++;return calloc(1,sizeof(Obj));}static void drop(Obj*p){if(p){live--;free(p);}}
static OrtStatus*make(Obj**out){*out=newobj();return NULL;}static OrtStatus*env(int i,const char*n,Obj**out){return make(out);}
static OrtStatus*yes(Obj*o,int x){return NULL;}static OrtStatus*toggle(Obj*o){return NULL;}static OrtStatus*session(Obj*e,const char*p,Obj*o,Obj**out){return make(out);}
static void afree(OrtAllocator*a,void*p){live--;free(p);}static OrtAllocator al={afree};static OrtStatus*allocator(OrtAllocator**out){*out=&al;return NULL;}
static OrtStatus*ic(Obj*s,size_t*n){*n=mode==1?5:11;return NULL;}static OrtStatus*oc(Obj*s,size_t*n){*n=mode>=6?3:1;return NULL;}
static const char*names[]={"x_tst","x_tst_lengths","sid","tones","language","bert","style_vec","length_scale","sdp_ratio","noise_scale","noise_scale_w"};
static OrtStatus*name(Obj*s,size_t i,OrtAllocator*a,char**out){const char*p=(mode==2&&i==5)?"unknown":names[i];*out=malloc(strlen(p)+1);strcpy(*out,p);live++;return NULL;}
static OrtStatus*oname(Obj*s,size_t i,OrtAllocator*a,char**out){const char*key=mode<6?"output":mode==7?"aux":mode==8&&i!=0?"output":i==1?"output":"aux";*out=malloc(strlen(key)+1);strcpy(*out,key);live++;return NULL;}
static OrtStatus*mem(int a,int b,Obj**out){return make(out);}static OrtStatus*type(Obj*s,size_t i,Obj**out){Obj*p=newobj();p->kind=i<5?7:1;p->rank=(i==0||i==3||i==4||i==6)?2:i==5?3:i==7?0:1;p->dim[0]=1;p->dim[1]=i==5?1024:i==6?256:-1;p->dim[2]=-1;if(mode==3&&i==5)p->dim[1]=512;*out=p;return NULL;}
static OrtStatus*cast(Obj*p,const Obj**out){*out=p;return NULL;}static OrtStatus*kind(const Obj*p,ONNXTensorElementDataType*out){*out=p->kind;return NULL;}static OrtStatus*rank(const Obj*p,size_t*out){*out=p->rank;return NULL;}static OrtStatus*dims(const Obj*p,int64_t*out,size_t n){memcpy(out,p->dim,n*8);return NULL;}
static OrtStatus*tensor(const Obj*m,void*d,size_t b,const int64_t*shape,size_t rank,ONNXTensorElementDataType k,Obj**out){Obj*p=newobj();p->rank=rank;p->kind=k;p->data=d;memcpy(p->dim,shape,rank*8);*out=p;return NULL;}
static OrtStatus*run(Obj*s,const void*r,const char*const*n,const Obj*const*v,size_t count,const char*const*o,size_t no,Obj**out){calls++;if(no!=1||strcmp(o[0],"output"))return newobj();for(size_t i=0;i<count;i++){if(!strcmp(n[i],"length_scale"))length=*(float*)v[i]->data;if(!strcmp(n[i],"noise_scale"))noise=*(float*)v[i]->data;}if(mode==4)return newobj();Obj*p=newobj();p->kind=1;p->rank=3;p->dim[0]=1;p->dim[1]=mode==5?2:1;p->dim[2]=4;p->data=samples;*out=p;return NULL;}
static OrtStatus*is(const Obj*p,int*out){*out=1;return NULL;}static OrtStatus*shape(const Obj*p,Obj**out){*out=newobj();**out=*p;return NULL;}static OrtStatus*data(Obj*p,void**out){*out=p->data;return NULL;}
static OrtApi api={env,make,yes,yes,toggle,toggle,yes,session,allocator,ic,oc,name,oname,mem,type,cast,kind,rank,dims,tensor,run,is,shape,data,drop,drop,drop,drop,drop,drop,drop,drop};
static const OrtApi*get(uint32_t v){return v==17?&api:NULL;}static OrtApiBase base={get};const OrtApiBase*OrtGetApiBase(void){return &base;}
'''
class Checks(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  cls.tmp=tempfile.TemporaryDirectory();cls.addClassCleanup(cls.tmp.cleanup);t=Path(cls.tmp.name);(t/'onnxruntime_c_api.h').write_text(HEADER);(t/'fixture.c').write_text(FIXTURE)
  subprocess.run(['cc','-std=c11','-shared','-fPIC',str(t/'fixture.c'),'-o',str(t/'fixture.so')],check=True)
  subprocess.run(['cc','-std=c11','-shared','-fPIC','-I'+str(t),str(SOURCE),'-lm','-ldl','-o',str(t/'bridge.so')],check=True)
  cls.fixture=C.CDLL(str(t/'fixture.so'));cls.fixture.fixture_length.restype=C.c_float;cls.fixture.fixture_noise.restype=C.c_float;cls.runtime=str(t/'fixture.so').encode();cls.lib=C.CDLL(str(t/'bridge.so'));cls.model=t/'model.aivmx';cls.model.write_bytes(b'fixture graph'+b'\0'*64)
  cls.run_native=cls.lib.avs_aivis279_run;cls.run_native.argtypes=[C.c_char_p,C.c_char_p,*([C.POINTER(C.c_int64)]*3),C.c_int,C.POINTER(C.c_float),C.POINTER(C.c_float),C.c_int,C.c_float,C.c_float,C.POINTER(C.c_uint8),C.c_size_t,C.POINTER(C.c_size_t)];cls.run_native.restype=C.c_int
  cls.pcm=cls.lib.avs_aivis279_pcm;cls.pcm.argtypes=[C.POINTER(C.c_float),C.c_size_t,C.c_int,C.c_float,C.POINTER(C.c_uint8),C.c_size_t];cls.pcm.restype=C.c_int
 def call(self,mode=0,feature=.1,speed=2,volume=.5):
  self.fixture.fixture_mode(mode);ids=(C.c_int64*3)(1,2,3);bert=(C.c_float*3072)(*[feature]*3072);style=(C.c_float*256)(*[.125]*256);out=(C.c_uint8*(44+16000*120))();length=C.c_size_t(999)
  rc=self.run_native(self.runtime,str(self.model).encode(),ids,ids,ids,3,bert,style,16000,speed,volume,out,len(out),C.byref(length));self.assertEqual(self.fixture.fixture_live(),0);return rc,bytes(out[:length.value])
 def test_legacy_pcm(self):
  for rate in (16000,44100,48000):
   for volume in (0,.5,1,2):
    data=[-2,-.5,0,.5,2];v=(C.c_float*len(data))(*data);out=(C.c_uint8*(44+len(data)*2))();self.assertEqual(self.pcm(v,len(data),rate,volume,out,len(out)),0)
    with wave.open(io.BytesIO(bytes(out))) as w:self.assertEqual((w.getframerate(),w.getnchannels(),w.getsampwidth(),w.getnframes()),(rate,1,2,5));self.assertEqual(struct.unpack('<5h',w.readframes(5)),tuple(round(max(-1,min(1,x*volume))*32767) for x in data))
 def test_pcm_reject(self):
  v=(C.c_float*3)(.1,math.nan,.2);out=(C.c_uint8*50)(*[123]*50);self.assertNotEqual(self.pcm(v,3,44100,1,out,len(out)),0);self.assertEqual(list(out),[123]*50);v[1]=0;self.assertNotEqual(self.pcm(v,3,44100,1,out,49),0);self.assertNotEqual(self.pcm(v,3,1000,1,out,50),0)
 def test_acoustic_session_and_scalars(self):
  rc,wav=self.call();self.assertEqual(rc,0);self.assertEqual(self.fixture.fixture_calls(),1);self.assertAlmostEqual(self.fixture.fixture_length(),.5);self.assertAlmostEqual(self.fixture.fixture_noise(),.667,places=5)
  with wave.open(io.BytesIO(wav)) as w:self.assertEqual(struct.unpack('<4h',w.readframes(4)),(-8192,0,8192,32767))
 def test_reject_shape_unknown_and_failure_cleanup(self):
  for mode in (1,2,3,4,5):
   rc,data=self.call(mode);self.assertNotEqual(rc,0);self.assertEqual(data,b'')
  self.assertEqual(self.call()[0],0)
 def test_select_waveform_output_from_auxiliaries(self):
  rc,wav=self.call(mode=6)
  self.assertEqual(rc,0);self.assertEqual(self.fixture.fixture_calls(),1)
  with wave.open(io.BytesIO(wav)) as w:self.assertEqual(w.getnframes(),4)
  for mode in (7,8):
   rc,wav=self.call(mode=mode);self.assertNotEqual(rc,0);self.assertEqual(wav,b'');self.assertEqual(self.fixture.fixture_calls(),0)
 def test_reject_zero_features_and_invalid_parameters(self):
  for kwargs in ({'feature':0},{'feature':math.nan},{'speed':0},{'volume':3}):self.assertNotEqual(self.call(**kwargs)[0],0);self.assertEqual(self.fixture.fixture_calls(),0)
 def test_wiring(self):
  old=(ROOT.parent/'Source/Common/StudioAivisOnnx343.cs').read_text();self.assertIn('RenderPrepared442',old);self.assertIn('0.667f',old)
  for f in ('Adapters/Android/voice_build275.py','Adapters/iOS/voice_build276.py'):self.assertIn('acoustic279.c',(ROOT/f).read_text())
  dart=(ROOT/'Flutter/lib/bundled_aivis_frontend.dart').read_text();self.assertIn('acoustic279.ready',dart);self.assertIn('if(!wav.skip(44).any',dart);self.assertIn('runBundledAivisBertBatch301(plans,cancel)',dart);self.assertIn('BundledAivisClient',(ROOT/'Flutter/lib/speech_production.dart').read_text())
if __name__=='__main__':unittest.main(verbosity=2)
