#include <stdint.h>
#include <stdbool.h>
#include <string.h>
typedef struct {uint32_t major,minor,revision;} Ver;
typedef struct {Ver version; const char*id,*name;} Desc;
typedef struct {uint32_t id;char name[256];uint32_t flags,channels;const char*type;uint32_t inplace;} Port;
typedef struct {float**data32;void*data64;uint32_t channels,latency;uint64_t constant;} Buffer;
typedef struct {int64_t steady;uint32_t frames;void*transport;Buffer*inputs,*outputs;uint32_t in_count,out_count;void*events,*out_events;} Process;
typedef struct Plugin Plugin;
struct Plugin {const Desc*desc;void*data;bool(*init)(const Plugin*);void(*destroy)(const Plugin*);bool(*activate)(const Plugin*,double,uint32_t,uint32_t);void(*deactivate)(const Plugin*);bool(*start)(const Plugin*);void(*stop)(const Plugin*);void(*reset)(const Plugin*);int32_t(*process)(const Plugin*,const Process*);const void*(*extension)(const Plugin*,const char*);void(*main)(const Plugin*);};
static int blocks=0;static const Desc desc={{1,2,0},"test.avs.gain","AVS test gain"};
static bool yes(const Plugin*p){return true;}static void noop(const Plugin*p){}static bool activate(const Plugin*p,double sr,uint32_t min,uint32_t max){blocks=0;return sr==48000&&min<=256&&max>=256;}
static uint32_t count(const Plugin*p,bool in){return 1;}static bool get(const Plugin*p,uint32_t n,bool in,Port*port){if(n)return false;memset(port,0,sizeof *port);port->channels=2;return true;}
static const struct {uint32_t(*count)(const Plugin*,bool);bool(*get)(const Plugin*,uint32_t,bool,Port*);} ports={count,get};
static const void* ext(const Plugin*p,const char*id){return !strcmp(id,"clap.audio-ports")?&ports:0;}
static int32_t process(const Plugin*p,const Process*x){if(x->steady!=(int64_t)blocks*256)return 0;float gain=blocks++==0?.5f:.25f;for(unsigned ch=0;ch<2;ch++)for(unsigned i=0;i<x->frames;i++)x->outputs[0].data32[ch][i]=x->inputs[0].data32[ch][i]*gain;return 1;}
static const Plugin plugin={&desc,0,yes,noop,activate,noop,yes,noop,noop,process,ext,noop};
static uint32_t num(const void*f){return 1;}static const Desc*descriptor(const void*f,uint32_t i){return i?0:&desc;}static const Plugin*create(const void*f,const void*h,const char*id){return !strcmp(id,desc.id)?&plugin:0;}
static const struct{uint32_t(*count)(const void*);const Desc*(*descriptor)(const void*,uint32_t);const Plugin*(*create)(const void*,const void*,const char*);} factory={num,descriptor,create};
static bool init(const char*p){return true;}static void deinit(void){}static const void* fac(const char*id){return !strcmp(id,"clap.plugin-factory")?&factory:0;}
__attribute__((visibility("default"))) const struct{Ver version;bool(*init)(const char*);void(*deinit)(void);const void*(*factory)(const char*);} clap_entry={{1,2,0},init,deinit,fac};
