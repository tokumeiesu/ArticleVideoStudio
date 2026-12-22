/* Port of StudioAivisOnnx343.RenderPrepared442: bounded JP-Extra acoustic
 * session, explicit tensor contracts, PCM16 WAV. No substitute features. */
#include <stdint.h>
#include <stddef.h>
#include <math.h>
#include <string.h>
#include <stdlib.h>
#ifndef AVS_ACOUSTIC_PCM_ONLY
#include "onnxruntime_c_api.h"
#endif
#include "aivis_ort_platform825.h"
#define EXPORT AVS_AIVIS_EXPORT
static void u16(uint8_t*p,uint16_t v){p[0]=v;p[1]=v>>8;}
static void u32(uint8_t*p,uint32_t v){u16(p,v);u16(p+2,v>>16);}
EXPORT int avs_aivis279_pcm(const float *samples,size_t count,int rate,float volume,uint8_t *out,size_t cap){
 if(!samples||!out||rate<16000||rate>48000||count<1||count>(size_t)rate*60||cap<44+count*2||!isfinite(volume)||volume<0||volume>2)return -1;
 for(size_t i=0;i<count;i++)if(!isfinite(samples[i]))return -2;
 memcpy(out,"RIFF",4);u32(out+4,36+count*2);memcpy(out+8,"WAVEfmt ",8);u32(out+16,16);u16(out+20,1);u16(out+22,1);u32(out+24,rate);u32(out+28,rate*2);u16(out+32,2);u16(out+34,16);memcpy(out+36,"data",4);u32(out+40,count*2);
 for(size_t i=0;i<count;i++){double v=(double)samples[i]*volume;v=fmax(-1,fmin(1,v));u16(out+44+i*2,(uint16_t)(int16_t)nearbyint(v*32767));}return 0;
}
#ifndef AVS_ACOUSTIC_PCM_ONLY
#include "onnxruntime_c_api.h"
#include <sys/stat.h>
#include <stdio.h>
#ifdef __APPLE__
#include <os/proc.h>
#endif
static avs_aivis_atomic825 acoustic_active=AVS_AIVIS_ATOMIC_INIT825;
static const char *keys[]={"x_tst","x_tst_lengths","sid","tones","language","bert","style_vec","length_scale","sdp_ratio","noise_scale","noise_scale_w"};

EXPORT int avs_aivis279_abi(void){return 279;}
/* Foundation RenderBatch442Async: one scoped acoustic session for a bounded
 * group of prepared linguistic features. No handle escapes the call. */
typedef struct {
 const int64_t *phones,*tones,*language;
 int n;
 const float *bert;
 uint8_t *out;
 size_t cap,written;
} AvsAcousticPart300;
typedef struct {void*h;const OrtApi*a;OrtEnv*env;OrtSessionOptions*opt;OrtSession*session;} AcousticSession300;
static void close300(AcousticSession300*s){if(s->a){if(s->session)s->a->ReleaseSession(s->session);if(s->opt)s->a->ReleaseSessionOptions(s->opt);if(s->env)s->a->ReleaseEnv(s->env);}if(s->h)avs_aivis_close825(s->h);}
static int open300(AcousticSession300*s,const char*runtime,const char*model){
 s->h=avs_aivis_open825(runtime);if(!s->h)return -8;
 const OrtApiBase*(ORT_API_CALL *base)(void)=(const OrtApiBase*(ORT_API_CALL *)(void))avs_aivis_symbol825(s->h,"OrtGetApiBase");if(!base||!base())return -8;s->a=base()->GetApi(17);if(!s->a)return -8;
 const OrtApi*a=s->a;
 #define OPEN(x) do{OrtStatus*err=(x);if(err){a->ReleaseStatus(err);return -4;}}while(0)
 OPEN(a->CreateEnv(ORT_LOGGING_LEVEL_WARNING,"AVS-AIVMX",&s->env));OPEN(a->CreateSessionOptions(&s->opt));OPEN(a->SetIntraOpNumThreads(s->opt,4));OPEN(a->SetInterOpNumThreads(s->opt,1));OPEN(a->DisableCpuMemArena(s->opt));OPEN(a->DisableMemPattern(s->opt));OPEN(a->SetSessionGraphOptimizationLevel(s->opt,ORT_DISABLE_ALL));OPEN(avs_aivis_model_session825(a,s->env,model,s->opt,&s->session));return 0;
 #undef OPEN
}
static int validate300(const int64_t *phones,const int64_t *tones,const int64_t *language,int n,const float *bert,const float *style,int rate,float speed,float volume,uint8_t *out,size_t cap,size_t *written){
 if(written)*written=0;
 if(!phones||!tones||!language||!bert||!style||!out||!written||n<3||n>256||rate<16000||rate>48000||!isfinite(speed)||speed<.5f||speed>2.f||!isfinite(volume)||volume<0||volume>2||cap<44+(size_t)rate*120)return -1;
 for(int i=0;i<n;i++)if(phones[i]<0||phones[i]>1024||tones[i]<0||tones[i]>1024||language[i]<0||language[i]>1024)return -1;
 int nonzero=0;for(int i=0;i<n*1024;i++){if(!isfinite(bert[i])||fabsf(bert[i])>1000)return -1;if(bert[i]!=0)nonzero=1;}if(!nonzero)return -1;
 for(int i=0;i<256;i++)if(!isfinite(style[i])||fabsf(style[i])>1000)return -1;
 return 0;
}
static int render300(AcousticSession300*s,const int64_t *phones,const int64_t *tones,const int64_t *language,int n,const float *bert,const float *style,int rate,float speed,float volume,uint8_t *out,size_t cap,size_t *written){
 const OrtApi*a=s->a;OrtSession*session=s->session;int rc=-4;OrtMemoryInfo*mem=NULL;OrtAllocator*alloc=NULL;OrtValue*values[11]={0},*result=NULL;OrtTypeInfo*type=NULL;OrtTensorTypeAndShapeInfo*shape=NULL;char*names[11]={0},*output=NULL;size_t ni=0,no=0,rank=0;unsigned seen=0;int64_t dims[3]={0},actual[3]={0},len=n,sid=0;float scalars[]={1.f/speed,0.f,.667f,.8f};ONNXTensorElementDataType elem;void*raw=NULL;
 #define CHECK(x) do{OrtStatus*err=(x);if(err){a->ReleaseStatus(err);goto end;}}while(0)
 CHECK(a->GetAllocatorWithDefaultOptions(&alloc));CHECK(a->SessionGetInputCount(session,&ni));CHECK(a->SessionGetOutputCount(session,&no));/* Real JP-Extra exports can expose auxiliary tensors in addition to
  the waveform. Select the exact audio tensor and never request extras. */
 if(ni<6||ni>11||no<1||no>32)goto end;
 for(size_t i=0;i<no;i++){
  char*name=NULL;OrtStatus*err=a->SessionGetOutputName(session,i,alloc,&name);
  if(err){a->ReleaseStatus(err);if(name)alloc->Free(alloc,name);goto end;}
  if(!name)goto end;
  if(!strcmp(name,"output")){if(output){alloc->Free(alloc,name);goto end;}output=name;}
  else alloc->Free(alloc,name);
 }
 if(!output)goto end;CHECK(a->CreateCpuMemoryInfo(OrtArenaAllocator,OrtMemTypeDefault,&mem));
 for(size_t i=0;i<ni;i++){
  CHECK(a->SessionGetInputName(session,i,alloc,&names[i]));if(!names[i])goto end;int k=0;while(k<11&&strcmp(names[i],keys[k]))k++;if(k==11||(seen&(1u<<k)))goto end;seen|=1u<<k;
  const OrtTensorTypeAndShapeInfo*meta=NULL;CHECK(a->SessionGetInputTypeInfo(session,i,&type));CHECK(a->CastTypeInfoToTensorInfo(type,&meta));if(!meta)goto end;CHECK(a->GetTensorElementType(meta,&elem));CHECK(a->GetDimensionsCount(meta,&rank));
  void*data=NULL;size_t bytes=0,expected=0;ONNXTensorElementDataType dtype=k<5?ONNX_TENSOR_ELEMENT_DATA_TYPE_INT64:ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT;dims[0]=1;
  switch(k){case 0:case 3:case 4:expected=2;dims[1]=n;bytes=n*sizeof(int64_t);data=(void*)(k==0?phones:k==3?tones:language);break;case 1:case 2:expected=1;bytes=sizeof(int64_t);data=k==1?&len:&sid;break;case 5:expected=3;dims[1]=1024;dims[2]=n;bytes=1024*n*sizeof(float);data=(void*)bert;break;case 6:expected=2;dims[1]=256;bytes=256*sizeof(float);data=(void*)style;break;default:if(rank>1)goto end;expected=rank;bytes=sizeof(float);data=&scalars[k-7];}
  if(elem!=dtype||rank!=expected)goto end;if(rank){CHECK(a->GetDimensions(meta,actual,rank));for(size_t d=0;d<rank;d++)if(actual[d]>=0&&actual[d]!=dims[d])goto end;}
  a->ReleaseTypeInfo(type);type=NULL;CHECK(a->CreateTensorWithDataAsOrtValue(mem,data,bytes,dims,rank,dtype,&values[i]));
 }
 /* required: x_tst, tones, language, bert, style_vec, length_scale */
 if((seen&249u)!=249u)goto end;
 {const char*outputs[]={output};CHECK(a->Run(session,NULL,(const char*const*)names,(const OrtValue*const*)values,ni,outputs,1,&result));}
 if(!result)goto end;int tensor=0;CHECK(a->IsTensor(result,&tensor));if(!tensor)goto end;CHECK(a->GetTensorTypeAndShape(result,&shape));CHECK(a->GetTensorElementType(shape,&elem));CHECK(a->GetDimensionsCount(shape,&rank));if(elem!=ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT||rank!=3)goto end;CHECK(a->GetDimensions(shape,actual,3));if(actual[0]!=1||actual[1]!=1||actual[2]<1||actual[2]>(int64_t)rate*60)goto end;CHECK(a->GetTensorMutableData(result,&raw));rc=avs_aivis279_pcm(raw,(size_t)actual[2],rate,volume,out,cap);if(!rc)*written=44+(size_t)actual[2]*2;
 end:
 if(a){if(type)a->ReleaseTypeInfo(type);if(shape)a->ReleaseTensorTypeAndShapeInfo(shape);if(result)a->ReleaseValue(result);for(int i=0;i<11;i++){if(values[i])a->ReleaseValue(values[i]);if(names[i]&&alloc)alloc->Free(alloc,names[i]);}if(output&&alloc)alloc->Free(alloc,output);if(mem)a->ReleaseMemoryInfo(mem);}return rc;
 #undef CHECK
}
EXPORT int avs_aivis300_batch(const char*runtime,const char*model,AvsAcousticPart300*parts,int count,const float*style,int rate,float speed,float volume){
 if(!parts||count<1||count>4)return -1;
 for(int i=0;i<count;i++)parts[i].written=0;
 if(!runtime||!model)return -1;
 for(int i=0;i<count;i++){AvsAcousticPart300*p=&parts[i];if(validate300(p->phones,p->tones,p->language,p->n,p->bert,style,rate,speed,volume,p->out,p->cap,&p->written))return -1;}
 if(!avs_aivis_model_ok825(model))return -7;if(avs_aivis_test_set825(&acoustic_active))return -3;
 AcousticSession300 session={0};int rc=open300(&session,runtime,model);
 for(int i=0;!rc&&i<count;i++){AvsAcousticPart300*p=&parts[i];rc=render300(&session,p->phones,p->tones,p->language,p->n,p->bert,style,rate,speed,volume,p->out,p->cap,&p->written);}
 close300(&session);if(rc)for(int i=0;i<count;i++)parts[i].written=0;avs_aivis_clear825(&acoustic_active);return rc;
}
EXPORT int avs_aivis279_run(const char *runtime,const char *model,const int64_t *phones,const int64_t *tones,const int64_t *language,int n,const float *bert,const float *style,int rate,float speed,float volume,uint8_t *out,size_t cap,size_t *written){
 if(!written)return -1;*written=0;AvsAcousticPart300 p={phones,tones,language,n,bert,out,cap,0};int rc=avs_aivis300_batch(runtime,model,&p,1,style,rate,speed,volume);*written=p.written;return rc;
}

#endif
