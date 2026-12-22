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
static float gain=1;static const Desc desc={{1,2,0},"test.avs.automation","AVS test gain"};
static bool init_plugin(const Plugin*p){gain=1;return true;}static bool yes(const Plugin*p){return true;}static void noop(const Plugin*p){}static bool activate(const Plugin*p,double sr,uint32_t min,uint32_t max){return sr==48000&&min<=256&&max>=256;}
static uint32_t count(const Plugin*p,bool in){return 1;}static bool get(const Plugin*p,uint32_t n,bool in,Port*port){if(n)return false;memset(port,0,sizeof *port);port->channels=2;return true;}
static const struct {uint32_t(*count)(const Plugin*,bool);bool(*get)(const Plugin*,uint32_t,bool,Port*);} ports={count,get};
typedef struct {uint32_t size,time;uint16_t space,type;uint32_t flags;} Header;
typedef struct {Header header;uint32_t id;void*cookie;int32_t note_id;int16_t port,channel,key;double value;} ParamEvent;
typedef struct InEvents InEvents;
struct InEvents {void*ctx;uint32_t(*size)(const InEvents*);const Header*(*get)(const InEvents*,uint32_t);};
typedef struct {uint32_t id,flags;void*cookie;char name[256],module[1024];double min,max,def;} ParamInfo;
static uint32_t params_count(const Plugin*p){return 1;}
static bool params_info(const Plugin*p,uint32_t n,ParamInfo*o){if(n)return false;memset(o,0,sizeof *o);o->id=42;o->flags=32;strcpy(o->name,"Gain");o->min=0;o->max=1;o->def=1;return true;}
static bool params_value(const Plugin*p,uint32_t id,double*v){if(id!=42)return false;*v=gain;return true;}
static const struct {uint32_t(*count)(const Plugin*);bool(*info)(const Plugin*,uint32_t,ParamInfo*);bool(*value)(const Plugin*,uint32_t,double*);} params={params_count,params_info,params_value};
typedef struct StateOut {void*ctx;int64_t(*write)(const struct StateOut*,const void*,uint64_t);} StateOut;
typedef struct StateIn {void*ctx;int64_t(*read)(const struct StateIn*,void*,uint64_t);} StateIn;
static bool save_state(const Plugin*p,const StateOut*s){return s->write(s,&gain,sizeof gain)==sizeof gain;}
static bool load_state(const Plugin*p,const StateIn*s){float value;if(s->read(s,&value,sizeof value)!=sizeof value||!(value>=0&&value<=1))return false;gain=value;return true;}
static const struct {bool(*save)(const Plugin*,const StateOut*);bool(*load)(const Plugin*,const StateIn*);} state={save_state,load_state};
static const void* ext(const Plugin*p,const char*id){if(!strcmp(id,"clap.state"))return &state;return !strcmp(id,"clap.audio-ports")?(const void*)&ports:!strcmp(id,"clap.params")?(const void*)&params:0;}
static int32_t process(const Plugin*p,const Process*x){const InEvents*e=x->events;uint32_t j=0,n=e->size(e);for(uint32_t i=0;i<x->frames;i++){while(j<n){const Header*h=e->get(e,j);if(h->time>i)break;if(h->type!=5||h->size!=sizeof(ParamEvent))return 0;const ParamEvent*v=(const ParamEvent*)h;if(v->id!=42||v->note_id!=-1||v->channel!=-1||v->key!=-1||v->port!=-1)return 0;gain=(float)v->value;j++;}for(unsigned ch=0;ch<2;ch++)x->outputs[0].data32[ch][i]=x->inputs[0].data32[ch][i]*gain;}return 1;}
static const Plugin plugin={&desc,0,init_plugin,noop,activate,noop,yes,noop,noop,process,ext,noop};
static uint32_t num(const void*f){return 1;}static const Desc*descriptor(const void*f,uint32_t i){return i?0:&desc;}static const Plugin*create(const void*f,const void*h,const char*id){return !strcmp(id,desc.id)?&plugin:0;}
static const struct{uint32_t(*count)(const void*);const Desc*(*descriptor)(const void*,uint32_t);const Plugin*(*create)(const void*,const void*,const char*);} factory={num,descriptor,create};
static bool init(const char*p){return true;}static void deinit(void){}static const void* fac(const char*id){return !strcmp(id,"clap.plugin-factory")?&factory:0;}
__attribute__((visibility("default"))) const struct{Ver version;bool(*init)(const char*);void(*deinit)(void);const void*(*factory)(const char*);} clap_entry={{1,2,0},init,deinit,fac};
