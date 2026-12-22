// Fixed desktop llama.cpp only. No ordinal/name-only identity fallback.
#pragma once
#include <cstdlib>
#include <string>
#include <fstream>
#include <filesystem>
#if defined(AVS_VULKAN_WORKER553)
#include "ggml-backend.h"
#include <vulkan/vulkan.h>
#include <map>
#include <vector>
#include <cstdio>
#include <cstring>
static std::string avs_lower553(std::string s){for(auto& c:s)if(c>='A'&&c<='Z')c=char(c-'A'+'a');return s;}
static std::map<int,std::string> avs_vulkan_identities553(){
#if defined(VK_EXT_pci_bus_info) && defined(VK_VERSION_1_1)
 try{
  VkApplicationInfo app{};app.sType=VK_STRUCTURE_TYPE_APPLICATION_INFO;app.apiVersion=VK_API_VERSION_1_1;
  VkInstanceCreateInfo create{};create.sType=VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO;create.pApplicationInfo=&app;
  VkInstance instance=VK_NULL_HANDLE;if(vkCreateInstance(&create,nullptr,&instance)!=VK_SUCCESS)return {};
  struct InstanceGuard{VkInstance i;~InstanceGuard(){vkDestroyInstance(i,nullptr);}} guard{instance};
  uint32_t count=0;if(vkEnumeratePhysicalDevices(instance,&count,nullptr)!=VK_SUCCESS||count==0||count>256)return {};
  std::vector<VkPhysicalDevice> physical(count);if(vkEnumeratePhysicalDevices(instance,&count,physical.data())!=VK_SUCCESS)return {};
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
  std::map<int,std::string> rows;std::map<std::string,int> used;
  const auto n=ggml_backend_dev_count();if(n>256)return {};
  int ordinal=0;
  for(size_t i=0;i<n;i++){
   auto dev=ggml_backend_dev_get(i);if(!dev)continue;
   auto kind=ggml_backend_dev_type(dev);if(kind!=GGML_BACKEND_DEVICE_TYPE_GPU&&kind!=GGML_BACKEND_DEVICE_TYPE_IGPU)continue;
   auto reg=ggml_backend_dev_backend_reg(dev);const char* raw=reg?ggml_backend_reg_name(reg):nullptr;
   if(!raw||avs_lower553(raw)!="vulkan")continue;
   const int index=ordinal++;if(index>63)return {};
   struct ggml_backend_dev_props props{};ggml_backend_dev_get_props(dev,&props);if(!props.device_id)continue;
   auto found=pci.find(avs_lower553(props.device_id));if(found==pci.end()||found->second.empty()||uuids[found->second]!=1)continue;
   rows[index]=found->second;++used[found->second];
  }
  for(auto it=rows.begin();it!=rows.end();){if(used[it->second]!=1)it=rows.erase(it);else ++it;}
  return rows;
 }catch(...){return {};}
#else
 return {};
#endif
}
static bool avs_vulkan_set_ordinal553(int index){
 auto value=std::to_string(index);
#if defined(_WIN32)
 return _putenv_s("AVS_GPU_ORDINAL544",value.c_str())==0;
#else
 return setenv("AVS_GPU_ORDINAL544",value.c_str(),1)==0;
#endif
}
#endif
struct AvsVulkanWorker553 {
 std::string identity;int index=-1;
 bool begin(){
  auto requested=std::getenv("AVS_VULKAN_IDENTITY553");if(!requested)return true;
#if defined(AVS_VULKAN_WORKER553)
  if(std::filesystem::exists("vulkan-identity553.txt")||std::filesystem::is_symlink("vulkan-identity553.txt"))return false;
  auto rows=avs_vulkan_identities553();std::string selector(requested);
  if(selector.rfind("select:",0)==0){
   auto raw=selector.substr(7);if(raw.empty()||raw.size()>2)return false;
   index=0;for(char c:raw){if(c<'0'||c>'9')return false;index=index*10+c-'0';}
   auto found=rows.find(index);if(found==rows.end())return false;identity=found->second;
  }else{
   for(const auto& row:rows)if(row.second==selector){if(index!=-1)return false;index=row.first;identity=row.second;}
  }
  return index>=0&&!identity.empty()&&avs_vulkan_set_ordinal553(index);
#else
  return false;
#endif
 }
 bool finish(){
  if(identity.empty())return true;
#if defined(AVS_VULKAN_WORKER553)
  auto rows=avs_vulkan_identities553();auto found=rows.find(index);if(found==rows.end()||found->second!=identity)return false;
  if(std::filesystem::exists("vulkan-identity553.txt")||std::filesystem::is_symlink("vulkan-identity553.txt"))return false;
  std::ofstream out("vulkan-identity553.txt",std::ios::binary);out<<identity;out.close();return bool(out);
#else
  return false;
#endif
 }
};
