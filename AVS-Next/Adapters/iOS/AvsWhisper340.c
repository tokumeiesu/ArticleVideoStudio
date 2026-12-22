/* Native C bridge to official whisper.cpp v1.8.3, Metal requested per job. */
#include "whisper.h"
#include <stdint.h>
#include <string.h>
#define EXPORT __attribute__((visibility("default")))
typedef int (*poll_fn)(void*);typedef void (*progress_fn)(int,void*);typedef int (*segment_fn)(int64_t,int64_t,const char*,int,void*);
struct callbacks {poll_fn poll;progress_fn progress;void* user;};
static bool aborted(void* p){struct callbacks* c=p;return c->poll(c->user)!=0;}
static void progress_cb(struct whisper_context* ctx,struct whisper_state* state,int n,void* p){(void)ctx;(void)state;struct callbacks* c=p;c->progress(n,c->user);}
EXPORT int avs_whisper340_abi(void){return 34002;}
EXPORT int avs_whisper340_transcribe(const char* path,const float* pcm,int count,const char* lang,int threads,poll_fn poll,progress_fn progress,segment_fn segment,void* user){
    if(!path||!pcm||!lang||!poll||!progress||!segment||count<1600||count>4800000||threads<1||threads>8)return -1;
    struct callbacks cb={poll,progress,user};if(aborted(&cb))return 1;
    struct whisper_context_params cp=whisper_context_default_params();cp.use_gpu=false;cp.flash_attn=false; /* AVS CPU timing parity */ /* Next273: CPU-only device build; Metal not verified. */
    struct whisper_context* ctx=whisper_init_from_file_with_params(path,cp);if(!ctx)return -2;
    int rc=1;if(aborted(&cb))goto done;
    if(strcmp(lang,"auto")&&strcmp(lang,"en")&&!whisper_is_multilingual(ctx)){rc=-31;goto done;}
    struct whisper_full_params p=whisper_full_default_params(WHISPER_SAMPLING_GREEDY);p.strategy=WHISPER_SAMPLING_BEAM_SEARCH;p.greedy.best_of=5;p.beam_search.beam_size=5;p.temperature=0.0f;p.temperature_inc=0.2f;p.n_threads=threads;p.language=lang;p.translate=false;p.print_progress=false;p.print_realtime=false;p.print_timestamps=false;p.print_special=false;p.abort_callback=aborted;p.abort_callback_user_data=&cb;p.progress_callback=progress_cb;p.progress_callback_user_data=&cb;
    rc=whisper_full(ctx,p,pcm,count);if(aborted(&cb)){rc=1;goto done;}if(rc){rc=-3;goto done;}
    int n=whisper_full_n_segments(ctx);if(n<0||n>5000){rc=-4;goto done;}
    for(int i=0;i<n;i++){if(aborted(&cb)){rc=1;goto done;}const char* t=whisper_full_get_segment_text(ctx,i);if(!t||strlen(t)>8192){rc=-5;goto done;}if(segment(whisper_full_get_segment_t0(ctx,i),whisper_full_get_segment_t1(ctx,i),t,(int)strlen(t),user)){rc=1;goto done;}}
    rc=0;
done: whisper_free(ctx);return rc;
}
