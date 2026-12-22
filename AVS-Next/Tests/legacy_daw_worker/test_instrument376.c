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
static int blocks=0;static const Desc desc={{1,2,0},"test.avs.instrument","AVS test instrument"};
static bool yes(const Plugin*p){return true;}static void noop(const Plugin*p){}static bool activate(const Plugin*p,double sr,uint32_t min,uint32_t max){blocks=0;return sr==48000&&min<=256&&max>=256;}
static uint32_t count(const Plugin*p,bool in){return in?0:1;}static bool get(const Plugin*p,uint32_t n,bool in,Port*port){if(n||in)return false;memset(port,0,sizeof *port);port->channels=2;return true;}
static const struct {uint32_t(*count)(const Plugin*,bool);bool(*get)(const Plugin*,uint32_t,bool,Port*);} ports={count,get};
typedef struct {uint32_t size,time;uint16_t space,type;uint32_t flags;} Header;
typedef struct {Header header;int32_t id;int16_t port,channel,key;double velocity;} Note;
typedef struct {uint32_t id,supported,preferred;char name[256];} NotePort;
typedef struct {void *ctx;uint32_t(*size)(const void*);const Header*(*get)(const void*,uint32_t);} Events;
static uint32_t nc(const Plugin*p,bool in){return in?1:0;}
static bool ng(const Plugin*p,uint32_t n,bool in,NotePort*port){if(n||!in)return false;memset(port,0,sizeof *port);port->supported=port->preferred=1;return true;}
static const struct {uint32_t(*count)(const Plugin*,bool);bool(*get)(const Plugin*,uint32_t,bool,NotePort*);} noteports={nc,ng};
#ifdef AVS_TEST_INSTRUMENT_STATE
static float gain=1.0f;
typedef struct StateOut {void*ctx;int64_t(*write)(const struct StateOut*,const void*,uint64_t);} StateOut;
typedef struct StateIn {void*ctx;int64_t(*read)(const struct StateIn*,void*,uint64_t);} StateIn;
static bool save_state(const Plugin*p,const StateOut*s){return s->write(s,&gain,sizeof gain)==sizeof gain;}
static bool load_state(const Plugin*p,const StateIn*s){float value;if(s->read(s,&value,sizeof value)!=sizeof value||!(value>=0&&value<=1))return false;gain=value;return true;}
static const struct {bool(*save)(const Plugin*,const StateOut*);bool(*load)(const Plugin*,const StateIn*);} state={save_state,load_state};
#else
static const float gain=1.0f;
#endif
/* Optional fixed-delay instrument fixture, adapted from Foundation test_latency388.c. */
#ifdef AVS_TEST_INSTRUMENT_DELAY
static float delay_ring[AVS_TEST_INSTRUMENT_DELAY];static unsigned delay_cursor;
static uint32_t latency(const Plugin*p){return AVS_TEST_INSTRUMENT_DELAY;}
static const struct {uint32_t(*get)(const Plugin*);} latency_ext={latency};
#endif
static const void* ext(const Plugin*p,const char*id){
#ifdef AVS_TEST_INSTRUMENT_DELAY
if(!strcmp(id,"clap.latency"))return &latency_ext;
#endif
#ifdef AVS_TEST_INSTRUMENT_STATE
if(!strcmp(id,"clap.state"))return &state;
#endif
if(!strcmp(id,"clap.note-ports"))return &noteports;return !strcmp(id,"clap.audio-ports")?&ports:0;}
static float keys[16][128];
static int32_t process(const Plugin*p,const Process*x){if(x->in_count!=0||x->out_count!=1)return 0;const Events*e=x->events;uint32_t n=e->size(e),at=0;for(uint32_t i=0;i<x->frames;i++){while(at<n){const Header*h=e->get(e,at);if(h->time!=i)break;const Note*v=(const Note*)h;if(h->size!=sizeof(Note)||h->space||v->channel<0||v->channel>15||v->key<0||v->key>127)return 0;keys[v->channel][v->key]=h->type==0?(float)v->velocity*.2f:0;at++;}float v=0;for(int ch=0;ch<16;ch++)for(int k=0;k<128;k++)v+=keys[ch][k];v*=gain;
#ifdef AVS_TEST_INSTRUMENT_DELAY
float old=delay_ring[delay_cursor];delay_ring[delay_cursor]=v;delay_cursor=(delay_cursor+1)%AVS_TEST_INSTRUMENT_DELAY;v=old;
#endif
for(int ch=0;ch<2;ch++)x->outputs[0].data32[ch][i]=v;}return at==n?1:0;}
static void reset(const Plugin*p){memset(keys,0,sizeof(keys));
#ifdef AVS_TEST_INSTRUMENT_DELAY
memset(delay_ring,0,sizeof delay_ring);delay_cursor=0;
#endif
}
static const Plugin plugin={&desc,0,yes,noop,activate,noop,yes,noop,reset,process,ext,noop};
static uint32_t num(const void*f){return 1;}static const Desc*descriptor(const void*f,uint32_t i){return i?0:&desc;}static const Plugin*create(const void*f,const void*h,const char*id){return !strcmp(id,desc.id)?&plugin:0;}
static const struct{uint32_t(*count)(const void*);const Desc*(*descriptor)(const void*,uint32_t);const Plugin*(*create)(const void*,const void*,const char*);} factory={num,descriptor,create};
static bool init(const char*p){return true;}static void deinit(void){}static const void* fac(const char*id){return !strcmp(id,"clap.plugin-factory")?&factory:0;}
__attribute__((visibility("default"))) const struct{Ver version;bool(*init)(const char*);void(*deinit)(void);const void*(*factory)(const char*);} clap_entry={{1,2,0},init,deinit,fac};
