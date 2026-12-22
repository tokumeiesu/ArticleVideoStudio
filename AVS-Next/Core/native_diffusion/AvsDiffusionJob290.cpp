// File-job cancellation bridge around the existing Foundation E11/graph ABI.
#include <atomic>
#include <chrono>
#include <cstdio>
#include <cstdint>
#include <mutex>
#include <thread>
#include <cstring>
#include <string>
#include <cctype>
#include <filesystem>
extern "C" int avs_diffusion_e11_backend(const char*,char*,int);
using Progress=void(*)(int,int);
extern "C" int avs_diffusion_e11_run(const char*,const char*,const char*,const char*,const char*,const char*,int,int,int,int64_t,int,int,int,const char*,const char*,Progress,char*,int);
extern "C" int avs_diffusion_graph_run(const char*,const char*,const char*,const char*,const char*,const char*,int,int,int,int64_t,int,int,int,const char*,const char*,Progress,char*,int,float,int,int);
extern "C" void avs_diffusion_e11_reset();
extern "C" void avs_diffusion_e11_cancel();
static std::mutex serial290;
// Match the Foundation backend names, not an arbitrary non-CPU device.
static bool named(const char* device,const char* prefix,bool digitsRequired){
 std::string d(device),p(prefix);if(d.size()<p.size()+(digitsRequired?1:0)||d.size()>16)return false;
 for(size_t i=0;i<p.size();++i)if(std::tolower(static_cast<unsigned char>(d[i]))!=p[i])return false;
 for(size_t i=p.size();i<d.size();++i)if(d[i]<'0'||d[i]>'9')return false;return true;
}
static bool stopped(const char* marker){if(auto f=std::fopen(marker,"rb")){std::fclose(f);return true;}return false;}
extern "C" __attribute__((visibility("default"))) int avs_diffusion_job290_abi(){return 290;}
static int run290(const char* model,const char* prompt,const char* negative,const char* output,const char* marker,const char* policy,int w,int h,int steps,int64_t seed,int threads,int graph,float cfg,int sampler,int scheduler,char* error,int cap,int frames,int fps){
 auto fail=[&](const char* text){if(error&&cap>0)std::snprintf(error,cap,"%s",text);return -1;};
 std::unique_lock<std::mutex> lock(serial290,std::try_to_lock);if(!lock.owns_lock())return fail("Diffusion job already active");
 if(!model||!prompt||!negative||!output||!marker||!*marker||!error||cap<=0||w<256||h<256||w>(frames==1?1024:512)||h>(frames==1?1024:512)||w%64||h%64||steps<1||steps>(frames==1?60:30)||seed<0||(graph!=0&&graph!=1)||frames<1||frames>33||fps<1||fps>30||(frames>1&&graph))return fail("Invalid mobile job");
 if(!policy||(std::strcmp(policy,"cpu")!=0&&std::strcmp(policy,"metal")!=0&&std::strcmp(policy,"vulkan")!=0))return fail("Invalid backend policy");
 char backend[64]={};if(avs_diffusion_e11_backend(policy,backend,sizeof(backend))!=0||(!std::strcmp(policy,"cpu")&&std::strcmp(backend,"cpu"))||(!std::strcmp(policy,"metal")&&!named(backend,"metal",false))||(!std::strcmp(policy,"vulkan")&&!named(backend,"vulkan",true)))return fail("Requested backend unavailable");
 std::error_code ec;const auto existing=std::filesystem::symlink_status(output,ec);if(existing.type()!=std::filesystem::file_type::not_found||(ec&&ec!=std::errc::no_such_file_or_directory))return fail("Output already exists or inaccessible");
 avs_diffusion_e11_reset();if(stopped(marker))return fail("Cancelled");
 std::atomic<bool> done{false};
 try{
  std::thread watcher([&]{while(!done.load()){if(stopped(marker)){avs_diffusion_e11_cancel();return;}std::this_thread::sleep_for(std::chrono::milliseconds(30));}});
  struct Join{std::atomic<bool>& done;std::thread& thread;~Join(){done=true;if(thread.joinable())thread.join();}} join{done,watcher};
  int rc=graph?avs_diffusion_graph_run(model,"","","",prompt,negative,w,h,steps,seed,frames,fps,threads,backend,output,nullptr,error,cap,cfg,sampler,scheduler):avs_diffusion_e11_run(model,"","","",prompt,negative,w,h,steps,seed,frames,fps,threads,backend,output,nullptr,error,cap);
  if(stopped(marker)){std::remove(output);return fail("Cancelled");}if(rc!=frames)std::remove(output);return rc;
 }catch(...){std::remove(output);return fail("Diffusion worker error");}
}

extern "C" __attribute__((visibility("default"))) int avs_diffusion_job290(const char* model,const char* prompt,const char* negative,const char* output,const char* marker,const char* policy,int w,int h,int steps,int64_t seed,int threads,int graph,float cfg,int sampler,int scheduler,char* error,int cap){return run290(model,prompt,negative,output,marker,policy,w,h,steps,seed,threads,graph,cfg,sampler,scheduler,error,cap,1,1);}
extern "C" __attribute__((visibility("default"))) int avs_diffusion_video444_290(const char* model,const char* prompt,const char* negative,const char* output,const char* marker,const char* policy,int w,int h,int steps,int64_t seed,int threads,int frames,int fps,char* error,int cap){if(frames<2)return -1;return run290(model,prompt,negative,output,marker,policy,w,h,steps,seed,threads,0,7.f,0,0,error,cap,frames,fps);}
