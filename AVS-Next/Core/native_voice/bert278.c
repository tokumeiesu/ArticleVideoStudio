/* StudioAivisOnnx343.Frontend.Bert: CPU session, bounded int64 input, float32
 * token x 1024 -> 1 x 1024 x phones. Uses official ORT v1.17.3 C header.
 * Runtime may be the VOICEVOX customized build; do not assume it supports this graph. */
#include <stdint.h>
#include <stddef.h>
#include <string.h>
#include <math.h>
#include <sys/stat.h>
#include <stdio.h>
#ifndef AVS_BERT_ALIGN_ONLY
#include "onnxruntime_c_api.h"
#ifdef __ANDROID__
#include <android/api-level.h>
#endif
#endif
#ifdef __APPLE__
#include <os/proc.h>
#endif
#include "aivis_ort_platform825.h"
#define EXPORT AVS_AIVIS_EXPORT
#define WIDTH 1024
#ifndef AVS_BERT_ALIGN_ONLY
static avs_aivis_atomic825 active=AVS_AIVIS_ATOMIC_INIT825;
static const OrtApi *api_open(const char *path,void **handle){
 *handle=NULL;if(!path||!path[0])return NULL;
 *handle=avs_aivis_open825(path);if(!*handle)return NULL;
 const OrtApiBase *(ORT_API_CALL *base)(void)=(const OrtApiBase *(ORT_API_CALL *)(void))avs_aivis_symbol825(*handle,"OrtGetApiBase");
 if(!base)return NULL;const OrtApiBase *b=base();return b?b->GetApi(17):NULL;
}
EXPORT int avs_aivis_bert278_abi(const char *runtime){void *h=NULL;const OrtApi*a=api_open(runtime,&h);if(h)avs_aivis_close825(h);return a?278:0;}

 #endif
/* Exported independently for regression testing; reject all malformed values before writing. */
EXPORT int avs_aivis_bert278_align(const float *raw,int n,const int32_t *repeats,int phones,float *out,size_t capacity){
 if(!raw||!repeats||!out||n<3||n>202||phones<3||phones>256||capacity!=(size_t)WIDTH*phones)return -1;
 int total=0;for(int t=0;t<n;t++){if(repeats[t]<0||repeats[t]>phones-total)return -1;total+=repeats[t];}if(total!=phones)return -1;
 for(int t=0;t<n*WIDTH;t++)if(!isfinite(raw[t])||fabsf(raw[t])>1000.f)return -2;
 int at=0;for(int t=0;t<n;t++)for(int j=0;j<repeats[t];j++,at++)for(int k=0;k<WIDTH;k++)out[k*phones+at]=raw[t*WIDTH+k];return 0;
}
#ifndef AVS_BERT_ALIGN_ONLY
/* No global session or persistent tensor. Return -7 for invalid model file; -8 for unavailable API.
 * Caller discards result if cancelled while synchronous ORT Run is in progress. */
/* Keep Foundation's tensor contract; extend its scoped session lifetime to
 * the bounded RenderBatch442Async group. Never retain a model across calls. */
typedef struct {
 const int64_t *ids; const int32_t *repeats;
 int n,phones; float *out; size_t capacity,written;
} AvsBertPart301;
typedef struct {void *h; const OrtApi *a; OrtEnv *env; OrtSessionOptions *opt; OrtSession *session;} BertSession301;
static void close301(BertSession301 *s){
 if(s->a){if(s->session)s->a->ReleaseSession(s->session);if(s->opt)s->a->ReleaseSessionOptions(s->opt);if(s->env)s->a->ReleaseEnv(s->env);}if(s->h)avs_aivis_close825(s->h);
}
/* A provider session is not a claim that an NPU executed the graph.
 * Strict NPU requests fail until device/assignment proof exists. */
enum { BERT768_CPU=0, BERT768_AUTO=1, BERT768_NPU_ONLY=2 };
enum { BERT768_UNKNOWN=-1, BERT768_NNAPI=1, BERT768_COREML=2 };
static int provider768(BertSession301 *s){
#if defined(__ANDROID__) || defined(__APPLE__)
 const char *symbol;uint32_t flag;int provider;
 #if defined(__ANDROID__)
 if(android_get_device_api_level()<29)return BERT768_UNKNOWN;
 symbol="OrtSessionOptionsAppendExecutionProvider_Nnapi";
 flag=0x004u; /* NNAPI_FLAG_CPU_DISABLED */
 provider=BERT768_NNAPI;
 #else
 symbol="OrtSessionOptionsAppendExecutionProvider_CoreML";
 flag=0x004u; /* COREML_FLAG_ONLY_ENABLE_DEVICE_WITH_ANE, not ANE-only */
 provider=BERT768_COREML;
 #endif
 typedef OrtStatus *(ORT_API_CALL *Append768)(OrtSessionOptions *,uint32_t);
 Append768 append=(Append768)avs_aivis_symbol825(s->h,symbol);
 if(!append)return BERT768_UNKNOWN;
 OrtStatus *err=s->a->AddSessionConfigEntry(s->opt,"session.disable_cpu_ep_fallback","1");
 if(!err)err=append(s->opt,flag);
 if(err){s->a->ReleaseStatus(err);return BERT768_UNKNOWN;}
 return provider;
#else
 (void)s;return BERT768_UNKNOWN;
#endif
}
static int open301(BertSession301 *s,const char *runtime,const char *model,int try_provider,int *provider){
 s->a=api_open(runtime,&s->h);if(!s->a)return -8;const OrtApi *a=s->a;
 #define OPEN(x) do{OrtStatus *err=(x);if(err){a->ReleaseStatus(err);return -4;}}while(0)
 OPEN(a->CreateEnv(ORT_LOGGING_LEVEL_WARNING,"AVS-Aivis",&s->env));OPEN(a->CreateSessionOptions(&s->opt));OPEN(a->SetIntraOpNumThreads(s->opt,4));OPEN(a->SetInterOpNumThreads(s->opt,1));OPEN(a->DisableCpuMemArena(s->opt));OPEN(a->DisableMemPattern(s->opt));OPEN(a->SetSessionGraphOptimizationLevel(s->opt,ORT_DISABLE_ALL));if(try_provider){*provider=provider768(s);if(*provider==BERT768_UNKNOWN)return -9;}
 OPEN(avs_aivis_model_session825(a,s->env,model,s->opt,&s->session));return 0;
 #undef OPEN
}
static int valid301(const AvsBertPart301 *p){
 const int64_t *ids=p->ids;const int32_t *repeats=p->repeats;int n=p->n,phones=p->phones;
 if(!ids||!repeats||!p->out||n<3||n>202||phones<3||phones>256||p->capacity!=(size_t)WIDTH*phones||ids[0]!=1||ids[n-1]!=2)return 0;
 int total=0;for(int t=0;t<n;t++){if(ids[t]<0||ids[t]>=22012||(t>0&&t<n-1&&ids[t]<5)||repeats[t]<0||repeats[t]>phones-total)return 0;total+=repeats[t];}return total==phones;
}
static int render301(BertSession301 *s,AvsBertPart301 *p){
 const OrtApi *a=s->a;OrtSession *session=s->session;const int64_t *ids=p->ids;const int32_t *repeats=p->repeats;int n=p->n,phones=p->phones;float *out=p->out;size_t capacity=p->capacity;
 int rc=-4;OrtMemoryInfo *mem=NULL;OrtAllocator *alloc=NULL;OrtValue *values[3]={0},*result=NULL;OrtTensorTypeAndShapeInfo *shape=NULL;OrtTypeInfo *type=NULL;char *names[3]={0},*output=NULL;
 size_t ni=0,no=0,rank=0;int64_t dims[2]={1,n},actual[2]={0},mask[202],zeros[202]={0};int64_t input[202];ONNXTensorElementDataType elem;unsigned seen=0;void *raw=NULL;
 #define CHECK(x) do{OrtStatus *err=(x);if(err){a->ReleaseStatus(err);goto end;}}while(0)
 CHECK(a->GetAllocatorWithDefaultOptions(&alloc));CHECK(a->SessionGetInputCount(session,&ni));CHECK(a->SessionGetOutputCount(session,&no));
 if(ni<2||ni>3||no!=1)goto end;CHECK(a->SessionGetOutputName(session,0,alloc,&output));if(!output||strcmp(output,"output"))goto end;
 CHECK(a->CreateCpuMemoryInfo(OrtArenaAllocator,OrtMemTypeDefault,&mem));memcpy(input,ids,n*sizeof(int64_t));for(int t=0;t<n;t++)mask[t]=1;
 for(size_t i=0;i<ni;i++){
  CHECK(a->SessionGetInputName(session,i,alloc,&names[i]));if(!names[i])goto end;
  int64_t *data;unsigned bit;if(!strcmp(names[i],"input_ids")){data=input;bit=1;}else if(!strcmp(names[i],"attention_mask")){data=mask;bit=2;}else if(!strcmp(names[i],"token_type_ids")){data=zeros;bit=4;}else goto end;
  if(seen&bit)goto end;seen|=bit;const OrtTensorTypeAndShapeInfo *meta=NULL;
  CHECK(a->SessionGetInputTypeInfo(session,i,&type));CHECK(a->CastTypeInfoToTensorInfo(type,&meta));if(!meta)goto end;
  CHECK(a->GetTensorElementType(meta,&elem));CHECK(a->GetDimensionsCount(meta,&rank));if(elem!=ONNX_TENSOR_ELEMENT_DATA_TYPE_INT64||rank!=2)goto end;
  CHECK(a->GetDimensions(meta,actual,2));if((actual[0]>=0&&actual[0]!=1)||(actual[1]>=0&&actual[1]!=n))goto end;
  a->ReleaseTypeInfo(type);type=NULL;
  CHECK(a->CreateTensorWithDataAsOrtValue(mem,data,n*sizeof(int64_t),dims,2,ONNX_TENSOR_ELEMENT_DATA_TYPE_INT64,&values[i]));
 }
 if((seen&3)!=3)goto end;
 {const char *outputs[]={output};CHECK(a->Run(session,NULL,(const char*const*)names,(const OrtValue*const*)values,ni,outputs,1,&result));}
 if(!result)goto end;int tensor=0;CHECK(a->IsTensor(result,&tensor));if(!tensor)goto end;
 CHECK(a->GetTensorTypeAndShape(result,&shape));CHECK(a->GetTensorElementType(shape,&elem));CHECK(a->GetDimensionsCount(shape,&rank));if(elem!=ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT||rank!=2)goto end;
 CHECK(a->GetDimensions(shape,actual,2));if(actual[0]!=n||actual[1]!=WIDTH)goto end;
 CHECK(a->GetTensorMutableData(result,&raw));rc=avs_aivis_bert278_align(raw,n,repeats,phones,out,capacity);
 end:
 if(type)a->ReleaseTypeInfo(type);if(shape)a->ReleaseTensorTypeAndShapeInfo(shape);if(result)a->ReleaseValue(result);for(int i=0;i<3;i++){if(values[i])a->ReleaseValue(values[i]);if(names[i]&&alloc)alloc->Free(alloc,names[i]);}if(output&&alloc)alloc->Free(alloc,output);if(mem)a->ReleaseMemoryInfo(mem);
 if(!rc)p->written=capacity;return rc;
 #undef CHECK
}
EXPORT int avs_aivis_bert768_batch(const char *runtime,const char *model,AvsBertPart301 *parts,int count,int policy,int *used){
 if(!used)return -1;*used=BERT768_UNKNOWN;
 if(!parts||count<1||count>4)return -1;
 for(int i=0;i<count;i++)parts[i].written=0;
 if(!runtime||!runtime[0]||!model)return -1;
 for(int i=0;i<count;i++)if(!valid301(&parts[i]))return -1;
 if(policy==BERT768_NPU_ONLY)return -9;
 if(policy!=BERT768_CPU&&policy!=BERT768_AUTO)return -1;
 if(!avs_aivis_model_ok825(model))return -7;if(avs_aivis_test_set825(&active))return -3;
 int rc=-9;
 for(int accelerated=(policy==BERT768_AUTO);accelerated>=0;accelerated--){
  for(int i=0;i<count;i++)parts[i].written=0;
  int provider=BERT768_CPU;BertSession301 session={0};
  rc=open301(&session,runtime,model,accelerated,&provider);
  for(int i=0;!rc&&i<count;i++)rc=render301(&session,&parts[i]);
  close301(&session);
  if(!rc){*used=provider;break;}
 }
 if(rc)for(int i=0;i<count;i++)parts[i].written=0;
 avs_aivis_clear825(&active);return rc;
}
EXPORT int avs_aivis_bert301_batch(const char *runtime,const char *model,AvsBertPart301 *parts,int count){
 int used;return avs_aivis_bert768_batch(runtime,model,parts,count,BERT768_CPU,&used);
}
EXPORT int avs_aivis_bert278_run(const char *runtime,const char *model,const int64_t *ids,const int32_t *repeats,int n,int phones,float *out,size_t capacity){
 AvsBertPart301 p={ids,repeats,n,phones,out,capacity,0};return avs_aivis_bert301_batch(runtime,model,&p,1);
}

#endif
