// API fixed to stable-diffusion.cpp master-802-e92e86f (not the later opaque API).
#include "stable-diffusion.h"
#include "AvsBackendE11d.h"
#if defined(AVS_DIFFUSION_GPU537)
#include "AvsGpuProof537.h"
#endif
#include <atomic>
#include <mutex>
#include <memory>
#include <cstdio>
#include <cstring>
#include <vector>
#include <cstdint>
#include <cmath>
#include <map>
#if defined(AVS_VULKAN_IDENTITY548)
#include <vulkan/vulkan.h>
#endif
#if defined(_WIN32)
#define API extern "C" __declspec(dllexport)
#else
#define API extern "C" __attribute__((visibility("default")))
#endif
namespace avs11 {bool png(const char*,const uint8_t*,int,int,int);bool avi(const char*,const uint8_t* const*,int,int,int,int,int);}
static std::mutex job, ctx_mutex;
static sd_ctx_t* active=nullptr;
static std::atomic<bool> cancelled{false};
using Progress=void(*)(int,int);
static void progress(int s,int n,float,void* p){if(p&&*static_cast<Progress*>(p))(*static_cast<Progress*>(p))(s,n);}
API int avs_diffusion_e11_abi(){return 11003;}
static std::string devices(){size_t n=sd_list_devices(nullptr,0);if(n>65535)return {};std::vector<char> buf(n+1,0);if(sd_list_devices(buf.data(),buf.size())>n)return {};return std::string(buf.data());}
// Keep the Foundation Vulkan/Metal selector unchanged for all existing builds.
static bool cuda302_name(const std::string& name){
#if defined(AVS_DIFFUSION_CUDA302)
 if(name.size()<5||name.size()>16||(name.size()>5&&name[4]=='0'))return false;
 for(size_t i=4;i<name.size();i++)if(name[i]<'0'||name[i]>'9')return false;
 for(size_t i=0;i<4;i++)if(std::tolower(static_cast<unsigned char>(name[i]))!="cuda"[i])return false;
 return true;
#else
 (void)name;return false;
#endif
}
static std::string select302(const std::string& policy,const std::string& rows){
 // An explicit Vulkan/Metal device must be present in the runtime inventory.
 if(cuda302_name(policy)||avs11::vulkan_name(policy)||(policy!="metal"&&avs11::metal_name(policy))){
  std::istringstream stream(rows);std::string row;
  while(std::getline(stream,row)){auto tab=row.find('\t');if(tab==std::string::npos)continue;auto name=row.substr(0,tab);
   auto fold=[](std::string s){for(auto& c:s)c=static_cast<char>(std::tolower(static_cast<unsigned char>(c)));return s;};
   if(fold(name)==fold(policy))return name;
  }return {};
 }
 if(policy!="cuda")return avs11::select_backend(policy,rows);
 std::istringstream stream(rows);std::string row;
 while(std::getline(stream,row)){auto tab=row.find('\t');if(tab!=std::string::npos&&cuda302_name(row.substr(0,tab))&&row.substr(0,tab).size()==5&&row[4]=='0')return row.substr(0,tab);}
 return {};
}
// No model is loaded by this probe. The returned name is a requested device, not GPU utilization evidence.
API int avs_diffusion_e11_backend(const char* policy,char* out,int cap){
 if(!policy||!out||cap<=0)return -1;out[0]=0;std::unique_lock<std::mutex> lock(job,std::try_to_lock);if(!lock.owns_lock())return -2;
 try{std::string selected=select302(policy,std::strcmp(policy,"cpu")==0?std::string{}:devices());if(selected.empty()||selected.size()>=static_cast<size_t>(cap))return -1;std::memcpy(out,selected.c_str(),selected.size()+1);return 0;}catch(...){return -1;}
}
// Desktop-only inventory ABI. Device names are runtime-local, not persistent UUIDs.
#if defined(AVS_DIFFUSION_INVENTORY546)
API int avs_diffusion_inventory546(const char* policy,char* out,int cap){
 if(!policy||!out||cap<=0)return -1;out[0]=0;
 const std::string requested(policy);if(requested!="vulkan"&&requested!="metal")return -1;
 std::unique_lock<std::mutex> lock(job,std::try_to_lock);if(!lock.owns_lock())return -2;
 try{
  const auto listed=devices();std::ostringstream result;std::vector<std::string> seen;
  const auto count=ggml_backend_dev_count();if(count>256)return -1;
  for(size_t i=0;i<count;i++){
   auto dev=ggml_backend_dev_get(i);if(!dev)continue;
   auto raw=ggml_backend_dev_name(dev);if(!raw)continue;std::string name(raw);
   auto kind=ggml_backend_dev_type(dev);
   if(kind!=GGML_BACKEND_DEVICE_TYPE_GPU&&kind!=GGML_BACKEND_DEVICE_TYPE_IGPU)continue;
   if(!(requested=="vulkan"?avs11::vulkan_name(name):avs11::metal_name(name)))continue;
   const auto folded=avs_lower537(name);
   if(select302(folded,listed)!=name)continue;
   for(const auto& prior:seen)if(prior==folded)return -1;seen.push_back(folded);
   size_t free=0,total=0;ggml_backend_dev_memory(dev,&free,&total);
   if(!total||free>total){free=0;total=0;}
   result<<name<<'\t'<<(kind==GGML_BACKEND_DEVICE_TYPE_IGPU?"shared":"gpu")<<'\t'<<free<<'\t'<<total<<'\n';
  }
  const auto text=result.str();if(seen.empty()||text.size()>=static_cast<size_t>(cap))return -1;
  std::memcpy(out,text.c_str(),text.size()+1);return 0;
 }catch(...){return -1;}
}
#endif
// A physical Vulkan UUID is usable only through a unique PCI join with the
// *same* GGML device. Never match by name, memory size or enumeration order.
#if defined(AVS_DIFFUSION_INVENTORY546)
API int avs_diffusion_identity548(const char* policy,char* out,int cap){
 if(!policy||!out||cap<=0||std::strcmp(policy,"vulkan")!=0)return -1;out[0]=0;
 std::unique_lock<std::mutex> lock(job,std::try_to_lock);if(!lock.owns_lock())return -2;
#if defined(AVS_VULKAN_IDENTITY548) && defined(VK_EXT_pci_bus_info) && defined(VK_VERSION_1_1)
 try{
  VkApplicationInfo app{};app.sType=VK_STRUCTURE_TYPE_APPLICATION_INFO;app.apiVersion=VK_API_VERSION_1_1;
  VkInstanceCreateInfo create{};create.sType=VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO;create.pApplicationInfo=&app;
  VkInstance instance=VK_NULL_HANDLE;if(vkCreateInstance(&create,nullptr,&instance)!=VK_SUCCESS)return 0;
  struct InstanceGuard{VkInstance i;~InstanceGuard(){vkDestroyInstance(i,nullptr);}} guard{instance};
  uint32_t count=0;if(vkEnumeratePhysicalDevices(instance,&count,nullptr)!=VK_SUCCESS||count==0||count>256)return 0;
  std::vector<VkPhysicalDevice> physical(count);if(vkEnumeratePhysicalDevices(instance,&count,physical.data())!=VK_SUCCESS)return 0;
  std::map<std::string,std::string> pci;std::map<std::string,int> uuids;
  for(uint32_t i=0;i<count;i++){
   uint32_t n=0;if(vkEnumerateDeviceExtensionProperties(physical[i],nullptr,&n,nullptr)!=VK_SUCCESS||n>4096)continue;
   std::vector<VkExtensionProperties> extensions(n);if(vkEnumerateDeviceExtensionProperties(physical[i],nullptr,&n,extensions.data())!=VK_SUCCESS)continue;
   bool supported=false;for(uint32_t j=0;j<n;j++)if(std::strcmp(extensions[j].extensionName,VK_EXT_PCI_BUS_INFO_EXTENSION_NAME)==0)supported=true;if(!supported)continue;
   VkPhysicalDevicePCIBusInfoPropertiesEXT bus{};bus.sType=VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_PCI_BUS_INFO_PROPERTIES_EXT;
   VkPhysicalDeviceIDProperties id{};id.sType=VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_ID_PROPERTIES;id.pNext=&bus;
   VkPhysicalDeviceProperties2 props{};props.sType=VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_PROPERTIES_2;props.pNext=&id;
   vkGetPhysicalDeviceProperties2(physical[i],&props);
   if(props.properties.apiVersion<VK_API_VERSION_1_1||bus.pciDomain>65535||bus.pciBus>255||bus.pciDevice>31||bus.pciFunction>7)continue;
   char address[16];std::snprintf(address,sizeof(address),"%04x:%02x:%02x.%x",bus.pciDomain,bus.pciBus,bus.pciDevice,bus.pciFunction);
   char hex[33]{};bool nonzero=false;for(unsigned j=0;j<VK_UUID_SIZE;j++){std::snprintf(hex+2*j,3,"%02x",unsigned(id.deviceUUID[j]));nonzero|=id.deviceUUID[j]!=0;}
   if(!nonzero)continue;std::string uuid(hex);++uuids[uuid];if(!pci.emplace(address,uuid).second)pci[address].clear();
  }
  const auto listed=devices();std::vector<std::pair<std::string,std::string>> rows;std::map<std::string,int> used;
  const auto n=ggml_backend_dev_count();if(n>256)return -1;
  for(size_t i=0;i<n;i++){
   auto dev=ggml_backend_dev_get(i);if(!dev)continue;const char* raw=ggml_backend_dev_name(dev);if(!raw)continue;
   std::string name(raw);if(!avs11::vulkan_name(name)||select302(avs_lower537(name),listed)!=name)continue;
   auto kind=ggml_backend_dev_type(dev);if(kind!=GGML_BACKEND_DEVICE_TYPE_GPU&&kind!=GGML_BACKEND_DEVICE_TYPE_IGPU)continue;
   struct ggml_backend_dev_props props{};ggml_backend_dev_get_props(dev,&props);if(!props.device_id)continue;
   auto found=pci.find(avs_lower537(props.device_id));if(found==pci.end()||found->second.empty()||uuids[found->second]!=1)continue;
   rows.emplace_back(name,found->second);++used[found->second];
  }
  std::ostringstream text;for(const auto& row:rows)if(used[row.second]==1)text<<row.first<<'\t'<<row.second<<'\n';
  const auto value=text.str();if(value.size()>=static_cast<size_t>(cap))return -1;std::memcpy(out,value.c_str(),value.size()+1);return 0;
 }catch(...){return -1;}
#else
 return 0;
#endif
}
#endif
// Only a single native Metal device and a single eligible GGML Metal device
// can be joined without relying on descriptions or enumeration order.
#if defined(AVS_METAL_IDENTITY549)
std::string avs_metal_boot_identity549();
API int avs_diffusion_metal_identity549(char* out,int cap){
 if(!out||cap<=0)return -1;out[0]=0;
 std::unique_lock<std::mutex> lock(job,std::try_to_lock);if(!lock.owns_lock())return -2;
 try{
  const auto listed=devices();std::string name;size_t count=ggml_backend_dev_count();if(count>256)return -1;
  for(size_t i=0;i<count;i++){
   auto dev=ggml_backend_dev_get(i);if(!dev)continue;const char* raw=ggml_backend_dev_name(dev);
   if(!raw||!avs11::metal_name(raw))continue;
   auto kind=ggml_backend_dev_type(dev);if(kind!=GGML_BACKEND_DEVICE_TYPE_GPU&&kind!=GGML_BACKEND_DEVICE_TYPE_IGPU)continue;
   if(!name.empty())return 0;name=raw;
  }
  if(name.empty()||select302(avs_lower537(name),listed)!=name)return 0;
  const auto id=avs_metal_boot_identity549();if(id.empty())return 0;
  const auto value=name+"\t"+id+"\n";if(value.size()>=static_cast<size_t>(cap))return -1;
  std::memcpy(out,value.c_str(),value.size()+1);return 0;
 }catch(...){return -1;}
}
#endif
API void avs_diffusion_e11_reset(){std::lock_guard<std::mutex> lock(job);cancelled=false;}
API void avs_diffusion_e11_cancel(){cancelled=true;std::lock_guard<std::mutex> lock(ctx_mutex);if(active)sd_cancel_generation(active,SD_CANCEL_ALL);}
static int run_impl(const char* model,const char* diffusion,const char* text_encoder,const char* vae,const char* prompt,const char* negative,int w,int h,int steps,int64_t seed,int frames,int fps,int threads,const char* backend,const char* output,Progress cb,char* error,int cap,bool graph,float cfg,int sampler,int scheduler){
 std::lock_guard<std::mutex> serial(job);
 auto fail=[&](const char* s){if(error&&cap>0)std::snprintf(error,cap,"%s",s);return -1;};
 if(cancelled)return fail("Cancelled");
 if(graph&&(frames!=1||!std::isfinite(cfg)||cfg<1||cfg>20||sampler<0||sampler>1||scheduler<0||scheduler>1))return fail("Invalid graph sampling options");
 if(!backend|| (std::strcmp(backend,"cpu")!=0&&!avs11::vulkan_name(backend)&&!avs11::metal_name(backend)&&!cuda302_name(backend)))return fail("Invalid backend");
 if(!model||!diffusion||!text_encoder||!vae||!prompt||!negative||!output||(!*model&&!*diffusion)||!*prompt||w<64||w>(frames==1?1024:512)||h<64||h>(frames==1?1024:512)||w%64||h%64||steps<1||steps>(frames==1?60:30)||frames<1||frames>33||fps<1||fps>30||threads<1||threads>8)return fail("Invalid generation options");
 sd_ctx_t* ctx=nullptr;sd_image_t* result=nullptr;int count=0;sd_audio_t* audio=nullptr;
 struct Cleanup{sd_ctx_t*&ctx;sd_image_t*&r;int&n;sd_audio_t*&a;~Cleanup(){ {std::lock_guard<std::mutex> lock(ctx_mutex);active=nullptr;}sd_set_progress_callback(nullptr,nullptr);if(r)free_sd_images(r,n);if(a)free_sd_audio(a);if(ctx)free_sd_ctx(ctx);} } cleanup{ctx,result,count,audio};
 try{
  sd_ctx_params_t p;sd_ctx_params_init(&p);p.model_path=model;p.diffusion_model_path=diffusion;p.t5xxl_path=text_encoder;p.vae_path=vae;p.n_threads=threads;p.enable_mmap=true;p.eager_load=false;
  // Explicit runtime/parameter placement; no silent retry with a different backend.
  if(std::strcmp(backend,"cpu")!=0){auto available=devices();std::istringstream rows(available);std::string row;bool found=false;while(std::getline(rows,row))if(row.substr(0,row.find('\t'))==backend&&row.find('\t')!=std::string::npos)found=true;if(!found)return fail("Requested GPU device not listed");}
  p.backend=backend;p.params_backend=backend;p.auto_fit=false;
  sd_set_progress_callback(progress,&cb);auto phaseStart419=avs11::PhaseClock419::now();ctx=new_sd_ctx(&p);if(!ctx)return fail("Model/context creation failed");avs11::phase419(cb,1,phaseStart419,avs11::PhaseClock419::now());
  {std::lock_guard<std::mutex> lock(ctx_mutex);active=ctx;if(cancelled)sd_cancel_generation(ctx,SD_CANCEL_ALL);}
  if(cancelled)return fail("Cancelled");bool ok=false;phaseStart419=avs11::PhaseClock419::now();
#if defined(AVS_DIFFUSION_GPU537)
  AvsGpuProof537 proof{backend};
  struct EvalGuard{~EvalGuard(){sd_set_backend_eval_callback(nullptr,nullptr);}} eval_guard;
  if(std::strcmp(backend,"cpu")!=0)sd_set_backend_eval_callback(avs_gpu_observe537,&proof);
#endif
  if(frames==1){if(!sd_ctx_supports_image_generation(ctx))return fail("Model does not support image generation");sd_img_gen_params_t g;sd_img_gen_params_init(&g);g.prompt=prompt;g.negative_prompt=negative;g.width=w;g.height=h;g.seed=seed;g.batch_count=1;g.sample_params.sample_steps=steps;g.sample_params.sample_method=sd_get_default_sample_method(ctx);g.sample_params.scheduler=sd_get_default_scheduler(ctx,g.sample_params.sample_method);if(graph){g.sample_params.guidance.txt_cfg=cfg;g.sample_params.sample_method=sampler==0?EULER_SAMPLE_METHOD:EULER_A_SAMPLE_METHOD;g.sample_params.scheduler=scheduler==0?DISCRETE_SCHEDULER:KARRAS_SCHEDULER;}g.vae_tiling_params.enabled=true;ok=generate_image(ctx,&g,&result,&count);}
  else{if(!sd_ctx_supports_video_generation(ctx))return fail("Model does not support video generation");sd_vid_gen_params_t g;sd_vid_gen_params_init(&g);g.prompt=prompt;g.negative_prompt=negative;g.width=w;g.height=h;g.seed=seed;g.video_frames=frames;g.fps=fps;g.sample_params.sample_steps=steps;g.sample_params.sample_method=sd_get_default_sample_method(ctx);g.sample_params.scheduler=sd_get_default_scheduler(ctx,g.sample_params.sample_method);g.vae_tiling_params.enabled=true;ok=generate_video(ctx,&g,&result,&count,&audio);}
  if(cancelled)return fail("Cancelled");if(!ok||!result||count<1||count>33||(frames==1&&count!=1)||(frames>1&&count<2))return fail("No valid generation result");
#if defined(AVS_DIFFUSION_GPU537)
  if(std::strcmp(backend,"cpu")!=0&&!proof.completed)return fail("Requested GPU model matrix completion not observed");
#endif
  avs11::phase419(cb,2,phaseStart419,avs11::PhaseClock419::now());
  if(audio&&audio->sample_count>0)return fail("Audio-video generation not supported by AVI writer");
  auto width=result[0].width,height=result[0].height,channels=result[0].channel;if(width<1||height<1||width!=static_cast<unsigned>(w)||height!=static_cast<unsigned>(h)||(channels!=3&&channels!=4))return fail("Unexpected frame format");
  std::vector<const uint8_t*> pointers;for(int i=0;i<count;i++){if(!result[i].data||result[i].width!=width||result[i].height!=height||result[i].channel!=channels)return fail("Invalid generated frame");pointers.push_back(result[i].data);}
  phaseStart419=avs11::PhaseClock419::now();bool written=frames==1?avs11::png(output,pointers[0],width,height,channels):avs11::avi(output,pointers.data(),count,width,height,channels,fps);if(!written)return fail("Output encoding failed");if(cancelled)return fail("Cancelled");avs11::phase419(cb,3,phaseStart419,avs11::PhaseClock419::now());return count;
 }catch(const std::exception& ex){return fail(ex.what());}catch(...){return fail("Native diffusion error");}
}

// Keep the Foundation ABI/default behavior and add a separately versioned graph entry.
API int avs_diffusion_graph_abi(){return 1;}
API int avs_diffusion_e11_run(const char* model,const char* diffusion,const char* text_encoder,const char* vae,const char* prompt,const char* negative,int w,int h,int steps,int64_t seed,int frames,int fps,int threads,const char* backend,const char* output,Progress cb,char* error,int cap){return run_impl(model,diffusion,text_encoder,vae,prompt,negative,w,h,steps,seed,frames,fps,threads,backend,output,cb,error,cap,false,0,0,0);}
API int avs_diffusion_graph_run(const char* model,const char* diffusion,const char* text_encoder,const char* vae,const char* prompt,const char* negative,int w,int h,int steps,int64_t seed,int frames,int fps,int threads,const char* backend,const char* output,Progress cb,char* error,int cap,float cfg,int sampler,int scheduler){return run_impl(model,diffusion,text_encoder,vae,prompt,negative,w,h,steps,seed,frames,fps,threads,backend,output,cb,error,cap,true,cfg,sampler,scheduler);}
