// Mobile file job: callbacks remain native, never call Dart from a native worker.
#include <fstream>
#include <string>
#include <mutex>
#include <cstdint>
#include <cstring>
#include <cstdio>
#ifdef __ANDROID__
#include <android/api-level.h>
#elif defined(__APPLE__)
#include <os/proc.h>
#endif
using poll_fn=int(*)(void*);using emit_fn=int(*)(const void*,int,void*);
extern "C" int avs_ai_e10_abi();
extern "C" int avs_llama274_generate_internal(const char*,const char*,const char*,int,int,int,int,poll_fn,emit_fn,void*,int);
static std::mutex lease;
struct Job {const char* cancel;std::string text;bool invalid=false;};
static int poll(void* p){return std::ifstream(static_cast<Job*>(p)->cancel).good();}
static int emit(const void* p,int n,void* user){auto& j=*static_cast<Job*>(user);if(!p||n<0||n>8192||j.text.size()+size_t(n)>196608){j.invalid=true;return 1;}if(poll(&j))return 1;j.text.append(static_cast<const char*>(p),n);return 0;}
extern "C" __attribute__((visibility("default"))) int avs_llama_job274_abi(){
#ifdef __ANDROID__
 if(android_get_device_api_level()<26)return 0;
#endif
 return avs_ai_e10_abi()==10001?274:0;
}
static int run529(const char* model,const char* system,const char* prompt,const char* output,const char* cancel,int limit,int gpu,int context=4096){
 if(!model||!system||!prompt||!output||!cancel||(gpu!=0&&gpu!=1)||limit<1||limit>(context==16384?4096:512)||strlen(system)+strlen(prompt)>262144||avs_llama_job274_abi()!=274)return -20;
 std::unique_lock<std::mutex> lock(lease,std::try_to_lock);if(!lock.owns_lock())return -21;
 try {if(std::ifstream(output).good())return -22;Job j{cancel};if(poll(&j))return -2;
 std::ifstream f(model,std::ios::binary|std::ios::ate);auto size=f.tellg();if(size<24)return -23;f.seekg(0);char magic[4];if(!f.read(magic,4)||memcmp(magic,"GGUF",4))return -23;f.close();
 int rc=avs_llama274_generate_internal(model,system,prompt,1,context,limit,4,poll,emit,&j,gpu);
 if(j.invalid)return -25;if(poll(&j))return -2;if(rc!=0&&rc!=1)return rc;if(j.text.empty())return -26;
 std::ofstream o(output,std::ios::binary);o.write(j.text.data(),j.text.size());o.close();if(!o||poll(&j)){std::remove(output);return poll(&j)?-2:-27;}return rc;
 }catch(...){return -28;}
}

extern "C" __attribute__((visibility("default"))) int avs_llama_job274(const char* model,const char* system,const char* prompt,const char* output,const char* cancel,int limit){return run529(model,system,prompt,output,cancel,limit,0);}
extern "C" __attribute__((visibility("default"))) int avs_llama_gpu529_abi(){
#if defined(AVS_LLAMA_GPU529)
#ifdef __ANDROID__
 if(android_get_device_api_level()<29)return 0;
#endif
 return avs_llama_job274_abi()==274?529:0;
#else
 return 0;
#endif
}
extern "C" __attribute__((visibility("default"))) int avs_llama_gpu529(const char* model,const char* system,const char* prompt,const char* output,const char* cancel,int limit){if(avs_llama_gpu529_abi()!=529)return -29;return run529(model,system,prompt,output,cancel,limit,1);}

// Extended context entry point; retain both legacy ABI contracts unchanged.
extern "C" __attribute__((visibility("default"))) int avs_llama_context551_abi(){return avs_llama_job274_abi()==274?551:0;}
extern "C" __attribute__((visibility("default"))) int avs_llama_context551(const char* model,const char* system,const char* prompt,const char* output,const char* cancel,int limit,int gpu){
 if(avs_llama_context551_abi()!=551)return -20;
 if(gpu==1&&avs_llama_gpu529_abi()!=529)return -29;
 return run529(model,system,prompt,output,cancel,limit,gpu,16384);
}
