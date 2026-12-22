#include "whisper.h"

#include <algorithm>
#include <cstring>
#include <memory>
#include <cstdint>
#define EXPORT extern "C" __attribute__((visibility("default")))
using poll_fn=int(*)(void*); using progress_fn=void(*)(int,void*); using segment_fn=int(*)(int64_t,int64_t,const char*,int,void*);
struct Callbacks {poll_fn poll;progress_fn progress;void* user;};
extern "C" int avs_whisper530_device_index();
extern "C" int avs_whisper530_full(whisper_context*,whisper_full_params,const float*,int);
extern "C" int avs_whisper530_transcribe(const char* path,const float* pcm,int count,const char* lang,int threads,poll_fn poll,progress_fn progress,segment_fn segment,void* user){
 if(!path||!pcm||!lang||!poll||!progress||!segment||count<1600||count>4800000)return -1;
 try {
  if(poll(user))return 1;
  auto cp=whisper_context_default_params();const int device=avs_whisper530_device_index();if(device<0)return -29;cp.use_gpu=true;cp.gpu_device=device;
  auto release=[](whisper_context* c){if(c)whisper_free(c);};
  std::unique_ptr<whisper_context,decltype(release)> ctx(whisper_init_from_file_with_params(path,cp),release);
  if(!ctx)return -2;
  if(strcmp(lang,"auto")&&strcmp(lang,"en")&&!whisper_is_multilingual(ctx.get()))return -31;

  if(poll(user))return 1;
  Callbacks cb{poll,progress,user}; auto p=whisper_full_default_params(WHISPER_SAMPLING_GREEDY);p.strategy=WHISPER_SAMPLING_BEAM_SEARCH;p.greedy.best_of=5;p.beam_search.beam_size=5;p.temperature=0.0f;p.temperature_inc=0.2f;
  p.n_threads=std::clamp(threads,1,4);p.language=lang;p.translate=false;p.print_progress=false;p.print_realtime=false;p.print_timestamps=false;p.print_special=false;
  p.abort_callback=[](void* u)->bool{auto c=static_cast<Callbacks*>(u);return c->poll(c->user)!=0;};p.abort_callback_user_data=&cb;
  p.progress_callback=[](whisper_context*,whisper_state*,int n,void* u){auto c=static_cast<Callbacks*>(u);c->progress(n,c->user);};p.progress_callback_user_data=&cb;
  int rc=avs_whisper530_full(ctx.get(),p,pcm,count);if(poll(user))return 1;if(rc==-29||rc==-30)return rc;if(rc)return -3;
  int n=whisper_full_n_segments(ctx.get());if(n<0||n>5000)return -4;
  for(int i=0;i<n;i++){if(poll(user))return 1;const char* t=whisper_full_get_segment_text(ctx.get(),i);if(!t||strlen(t)>8192)return -5;if(segment(whisper_full_get_segment_t0(ctx.get(),i),whisper_full_get_segment_t1(ctx.get(),i),t,(int)strlen(t),user))return 1;}
  ctx.reset();return 0;
 }catch(...){return -6;}
}
