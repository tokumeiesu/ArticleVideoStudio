#include "AvsRtmp370.h"
#include <stdlib.h>
#include <string.h>
#include <pthread.h>
#include <math.h>
#include <ctype.h>
#define MAX_IN (1024u*1024u)
#define MAX_CH 64
struct Chunk {unsigned id,type,ext,fmt,valid;uint32_t time,delta,len,stream,used;uint8_t *body;};
struct Avs370 {void *ctx;Avs370Read rd;Avs370Write wr;pthread_mutex_t lock;unsigned in,out,stream;uint64_t received,acked;uint32_t window;struct Chunk chunks[MAX_CH];size_t pending;};
static uint32_t be(const uint8_t*p,unsigned n){uint32_t x=0;while(n--)x=x<<8|*p++;return x;}
static void put(uint8_t*p,uint32_t x,unsigned n){while(n){p[--n]=(uint8_t)x;x>>=8;}}
static int readn(Avs370*s,uint8_t*p,size_t n){if(!s->rd(s->ctx,p,n))return 0;s->received+=n;return 1;}
static int num(Avs370*s,unsigned n,uint32_t*x){uint8_t b[4];if(!readn(s,b,n))return 0;*x=be(b,n);return 1;}
static int sendmsg(Avs370*s,unsigned cs,unsigned type,uint32_t stream,uint32_t ms,const uint8_t*p,size_t n){
 if(cs<2||cs>63||n>0xffffff||(!p&&n))return 0;
 pthread_mutex_lock(&s->lock);
 unsigned ext=ms>=0xffffff,hs=12+4*ext,csz=1+4*ext;
 size_t chunks=n?(n-1)/s->out:0, length=hs+n+chunks*csz;
 uint8_t *wire=malloc(length);if(!wire){pthread_mutex_unlock(&s->lock);return 0;}
 uint8_t *h=wire;h[0]=(uint8_t)cs;put(h+1,ext?0xffffff:ms,3);put(h+4,(uint32_t)n,3);h[7]=(uint8_t)type;
 for(unsigned j=0;j<4;j++)h[8+j]=(uint8_t)(stream>>(j*8));
 if(ext)put(h+12,ms,4);
 size_t at=0,w=hs;while(at<n){if(at){wire[w++]=(uint8_t)(0xc0|cs);if(ext){put(wire+w,ms,4);w+=4;}}size_t z=n-at;if(z>s->out)z=s->out;memcpy(wire+w,p+at,z);w+=z;at+=z;}
 int ok=s->wr(s->ctx,wire,length);free(wire);pthread_mutex_unlock(&s->lock);return ok;
}
static int ctrl32(Avs370*s,unsigned type,uint32_t x){uint8_t b[4];put(b,x,4);return sendmsg(s,2,type,0,0,b,4);}
static struct Chunk *chunk(Avs370*s,unsigned id,unsigned fmt){for(unsigned i=0;i<MAX_CH;i++){struct Chunk*c=&s->chunks[i];if(c->valid&&c->id==id)return c;if(!c->valid){if(fmt)return NULL;c->id=id;c->valid=1;return c;}}return NULL;}
static void discard(Avs370*s,struct Chunk*c){if(c->body){s->pending-=c->len;free(c->body);c->body=NULL;c->used=0;}}
static struct Chunk *receive(Avs370*s){for(;;){uint32_t b,id,f,t,v;if(!num(s,1,&b))return NULL;f=b>>6;id=b&63;if(id<2){if(!num(s,1,&b))return NULL;unsigned low=b;if(id==1){if(!num(s,1,&b))return NULL;low+=256*b;}id=64+low;}
 struct Chunk*c=chunk(s,id,f);if(!c||(c->body&&f!=3))return NULL;int cont=c->body!=NULL;
 if(f!=3){if(!num(s,3,&t))return NULL;c->ext=t==0xffffff;if(f<=1){if(!num(s,3,&c->len)||c->len>MAX_IN||!num(s,1,&c->type))return NULL;}if(!f){uint8_t q[4];if(!readn(s,q,4))return NULL;c->stream=(uint32_t)q[0]|(uint32_t)q[1]<<8|(uint32_t)q[2]<<16|(uint32_t)q[3]<<24;}v=t;if(c->ext&&!num(s,4,&v))return NULL;if(!f){c->time=v;c->delta=v;}else{c->delta=v;c->time+=v;}c->fmt=f;
 }else{if(c->ext&&!num(s,4,&v))return NULL;if(!cont)c->time+=c->delta;}
 if(!cont){if(c->len>4*MAX_IN-s->pending)return NULL;c->body=malloc(c->len?c->len:1);if(!c->body)return NULL;s->pending+=c->len;c->used=0;}unsigned n=c->len-c->used;if(n>s->in)n=s->in;if(n&&!readn(s,c->body+c->used,n))return NULL;c->used+=n;
 if(s->window&&s->received-s->acked>=s->window){if(!ctrl32(s,3,(uint32_t)s->received))return NULL;s->acked=s->received;}if(c->used==c->len)return c;
 }}
static int control(Avs370*s,struct Chunk*c){const uint8_t*p=c->body;uint32_t n=c->len,x;switch(c->type){case 1:if(n!=4)return -1;x=be(p,4);if(!x||x>MAX_IN)return -1;s->in=x;break;case 2:if(n!=4)return -1;x=be(p,4);for(unsigned i=0;i<MAX_CH;i++)if(s->chunks[i].valid&&s->chunks[i].id==x&& &s->chunks[i]!=c)discard(s,&s->chunks[i]);break;case 3:if(n!=4)return -1;break;case 4:if(n<2)return -1;if(be(p,2)==6){if(n!=6)return -1;uint8_t b[6]={0,7};memcpy(b+2,p+2,4);if(!sendmsg(s,2,4,0,0,b,6))return -1;}break;case 5:if(n!=4||!(s->window=be(p,4)))return -1;break;case 6:if(n!=5||!(x=be(p,4))||!ctrl32(s,5,x))return -1;break;default:return 0;}return 1;}
/* AMF0 bounded decoder: command, transaction, stream id, nested status code. */
struct Buf{uint8_t b[4096];size_t n;int bad;};
static void add(struct Buf*b,const void*p,size_t n){if(n>sizeof(b->b)-b->n){b->bad=1;return;}memcpy(b->b+b->n,p,n);b->n+=n;}
static void u8(struct Buf*b,unsigned x){uint8_t c=(uint8_t)x;add(b,&c,1);}
static void u16(struct Buf*b,unsigned x){uint8_t p[2];put(p,x,2);add(b,p,2);}
static void text(struct Buf*b,const char*s){size_t n=strlen(s);if(n>65535){b->bad=1;return;}u16(b,(unsigned)n);add(b,s,n);}
static void str(struct Buf*b,const char*s){u8(b,2);text(b,s);}
static void number(struct Buf*b,double x){uint64_t v;memcpy(&v,&x,8);u8(b,0);for(int j=7;j>=0;j--)u8(b,(unsigned)(v>>(8*j)));}
static void field(struct Buf*b,const char*k,const char*v){text(b,k);str(b,v);}
struct In{const uint8_t*p;size_t n;};
struct Response{char command[64],code[128];double tx,id;};
static int take(struct In*i,size_t n,const uint8_t**p){if(n>i->n)return 0;*p=i->p;i->p+=n;i->n-=n;return 1;}
static int txt(struct In*i,unsigned len,const uint8_t**p,size_t*n){const uint8_t*b;if(!take(i,len,&b))return 0;*n=be(b,len);return take(i,*n,p);}
static int val(struct In*i,unsigned depth,struct Response*r,unsigned top,int iscode){const uint8_t*p;size_t n;if(depth>12||!take(i,1,&p))return 0;unsigned t=*p;switch(t){case 0:{if(!take(i,8,&p))return 0;uint64_t v=0;for(unsigned j=0;j<8;j++)v=v<<8|p[j];double x;memcpy(&x,&v,8);if(!depth&&top==1)r->tx=x;if(!depth&&top==3)r->id=x;return 1;}case 1:return take(i,1,&p);case 2:case 12:if(!txt(i,t==2?2:4,&p,&n))return 0;if((!depth&&!top)||iscode){char*d=iscode?r->code:r->command;size_t cap=iscode?sizeof(r->code):sizeof(r->command);if(n>=cap||memchr(p,0,n))return 0;memcpy(d,p,n);d[n]=0;}return 1;case 5:case 6:return 1;case 3:case 8:if(t==8&&!take(i,4,&p))return 0;for(unsigned j=0;j<256;j++){if(!txt(i,2,&p,&n))return 0;if(!n)return take(i,1,&p)&&*p==9;int code=n==4&&!memcmp(p,"code",4);if(!val(i,depth+1,r,top,code))return 0;}return 0;case 10:if(!take(i,4,&p))return 0;n=be(p,4);if(n>256)return 0;for(size_t j=0;j<n;j++)if(!val(i,depth+1,r,top,0))return 0;return 1;default:return 0;}}
static int decode(struct Chunk*c,struct Response*r){struct In i={c->body,c->len};if(c->type==17){if(!i.n||*i.p)return 0;i.p++;i.n--;}memset(r,0,sizeof(*r));unsigned j=0;while(i.n){if(j>=64||!val(&i,0,r,j++,0))return 0;}return j>0;}
static int response(Avs370*s,int tx,int publishing,struct Response*r){for(unsigned j=0;j<128;j++){struct Chunk*c=receive(s);if(!c)return 0;int a=control(s,c),command=c->type==20||c->type==17;int ok=!command||decode(c,r);discard(s,c);if(a<0||!ok)return 0;if(command){if(!strcmp(r->command,"_error"))return 0;if(publishing&&!strcmp(r->command,"onStatus"))return !strcmp(r->code,"NetStream.Publish.Start");if(!publishing&&r->tx==tx)return !strcmp(r->command,"_result");}}return 0;}
Avs370 *avs370_new(void*ctx,Avs370Read rd,Avs370Write wr){if(!rd||!wr)return NULL;Avs370*s=calloc(1,sizeof(*s));if(s){s->ctx=ctx;s->rd=rd;s->wr=wr;s->in=s->out=128;if(pthread_mutex_init(&s->lock,NULL)){free(s);return NULL;}}return s;}
void avs370_free(Avs370*s){if(s){for(unsigned i=0;i<MAX_CH;i++)discard(s,&s->chunks[i]);pthread_mutex_destroy(&s->lock);free(s);}}
static int safe(const char*p,size_t max){if(!p||!*p||strlen(p)>max)return 0;for(;*p;p++)if((unsigned char)*p<=32||(unsigned char)*p>=127)return 0;return 1;}
int avs370_start(Avs370*s,const char*app,const char*key,const char*url,const uint8_t random[1528]){
 if(!s||s->stream||!random||!safe(app,64)||!safe(key,1024)||!safe(url,512))return 0;
 uint8_t c[1537]={3},r[1537],echo[1536];memcpy(c+9,random,1528);if(!s->wr(s->ctx,c,sizeof(c))||!readn(s,r,sizeof(r))||r[0]!=3||!s->wr(s->ctx,r+1,1536)||!readn(s,echo,sizeof(echo))||memcmp(echo+8,c+9,1528))return 0;s->received=0;
 struct Buf b={0};struct Response a;str(&b,"connect");number(&b,1);u8(&b,3);field(&b,"app",app);field(&b,"type","nonprivate");field(&b,"flashVer","FMLE/3.0 (compatible; AVS)");field(&b,"tcUrl",url);text(&b,"objectEncoding");number(&b,0);text(&b,"fourCcList");u8(&b,10);uint8_t one[4]={0,0,0,1};add(&b,one,4);str(&b,"hvc1");u16(&b,0);u8(&b,9);
 if(b.bad||!sendmsg(s,3,20,0,0,b.b,b.n)||!response(s,1,0,&a)||strcmp(a.code,"NetConnection.Connect.Success")||!ctrl32(s,1,4096))return 0;
 s->out=4096;
 b.n=0;str(&b,"createStream");number(&b,2);u8(&b,5);if(b.bad||!sendmsg(s,3,20,0,0,b.b,b.n)||!response(s,2,0,&a)||!isfinite(a.id)||a.id<1||a.id>2147483647||a.id!=(uint32_t)a.id)return 0;s->stream=(uint32_t)a.id;
 b.n=0;str(&b,"publish");number(&b,0);u8(&b,5);str(&b,key);str(&b,"live");int ok=!b.bad&&sendmsg(s,3,20,s->stream,0,b.b,b.n)&&response(s,0,1,&a);memset(&b,0,sizeof(b));if(!ok)s->stream=0;return ok;
}
int avs370_tag(Avs370*s,unsigned t,uint32_t ms,const uint8_t*p,size_t n){return s&&s->stream&&(t==8||t==9)&&n&&sendmsg(s,t==8?4:6,t,s->stream,ms,p,n);}
int avs370_control(Avs370*s){if(!s||!s->stream)return 0;struct Chunk*c=receive(s);if(!c)return 0;int a=control(s,c);int ok=a>=0;if(!a&&(c->type==20||c->type==17)){struct Response r;ok=decode(c,&r)&&strcmp(r.command,"_error")&&(strcmp(r.command,"onStatus")||!strcmp(r.code,"NetStream.Publish.Start")||!strcmp(r.code,"NetStream.Data.Start"));}discard(s,c);return ok;}
