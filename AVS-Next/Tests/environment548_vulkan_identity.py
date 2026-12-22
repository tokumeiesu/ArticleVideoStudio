"""Compile and run the actual bridge against simulated GGML/Vulkan API headers.
No driver or hardware availability claim. Verify identity join, not ordinal matching.
"""
import ctypes as C, pathlib,runpy,subprocess,tempfile,threading,unittest
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1];A=ROOT/'Flutter/assets/environment/diffusion'
F=runpy.run_path(str(ROOT/'Tests/environment540_image_devices.py'));D=F['D'];G=D['generate'].__globals__
VK='''#pragma once
#include <cstdint>
#include <cstring>
#define VK_EXT_pci_bus_info 1
#define VK_VERSION_1_1 1
#define VK_API_VERSION_1_1 4198400
#define VK_EXT_PCI_BUS_INFO_EXTENSION_NAME "VK_EXT_pci_bus_info"
#define VK_UUID_SIZE 16
#define VK_SUCCESS 0
#define VK_NULL_HANDLE nullptr
#define VK_STRUCTURE_TYPE_APPLICATION_INFO 1
#define VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO 2
#define VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_PCI_BUS_INFO_PROPERTIES_EXT 3
#define VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_ID_PROPERTIES 4
#define VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_PROPERTIES_2 5
using VkInstance=void*;using VkPhysicalDevice=void*;
struct VkApplicationInfo{int sType;uint32_t apiVersion;};
struct VkInstanceCreateInfo{int sType;const VkApplicationInfo* pApplicationInfo;};
struct VkExtensionProperties{char extensionName[256];};
struct VkPhysicalDevicePCIBusInfoPropertiesEXT{int sType;uint32_t pciDomain,pciBus,pciDevice,pciFunction;};
struct VkPhysicalDeviceIDProperties{int sType;void* pNext;uint8_t deviceUUID[16];};
struct VkPhysicalDeviceProperties2{int sType;void* pNext;struct{uint32_t apiVersion;} properties;};
inline int vkCreateInstance(const VkInstanceCreateInfo*,void*,VkInstance* i){*i=(void*)1;return 0;}
inline void vkDestroyInstance(VkInstance,void*){}
inline int vkEnumeratePhysicalDevices(VkInstance,uint32_t* n,VkPhysicalDevice* p){*n=2;if(p){p[0]=(void*)2;p[1]=(void*)1;}return 0;}
inline int vkEnumerateDeviceExtensionProperties(VkPhysicalDevice,const char*,uint32_t* n,VkExtensionProperties* p){*n=1;if(p)std::strcpy(p[0].extensionName,VK_EXT_PCI_BUS_INFO_EXTENSION_NAME);return 0;}
inline void vkGetPhysicalDeviceProperties2(VkPhysicalDevice p,VkPhysicalDeviceProperties2* props){auto id=(VkPhysicalDeviceIDProperties*)props->pNext;auto bus=(VkPhysicalDevicePCIBusInfoPropertiesEXT*)id->pNext;props->properties.apiVersion=VK_API_VERSION_1_1;bus->pciBus=(uintptr_t)p;id->deviceUUID[15]=(uintptr_t)p;}
'''
GGML=F['F']['GGML']+'''
struct ggml_backend_dev_props {const char* device_id;};
inline void ggml_backend_dev_get_props(Device* d,ggml_backend_dev_props* p){p->device_id=!std::strcmp(d->name,"Vulkan0")?"0000:01:00.0":!std::strcmp(d->name,"Vulkan1")?"0000:02:00.0":nullptr;}
'''
class Identity(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  cls.tmp=tempfile.TemporaryDirectory();cls.addClassCleanup(cls.tmp.cleanup);p=pathlib.Path(cls.tmp.name);cls.p=p
  (p/'ggml.h').write_text(GGML);(p/'ggml-backend.h').write_text('#include "ggml.h"\n');(p/'stable-diffusion.h').write_text(F['HEADER']);(p/'vulkan').mkdir();(p/'vulkan/vulkan.h').write_text(VK)
  cls.lib=p/'lib.so';subprocess.run(['c++','-std=c++17','-shared','-fPIC','-pthread','-DAVS_DIFFUSION_GPU537=1','-DAVS_DIFFUSION_INVENTORY546=1','-DAVS_VULKAN_IDENTITY548=1','-I'+str(p),str(A/'AvsDiffusionE11.cpp'),str(A/'AvsMediaE11.cpp'),'-lz','-o',str(cls.lib)],check=True,timeout=60)
  cls.model=p/'model';cls.model.write_bytes(b'fixture model only')
 def req(self):return dict(prompt='sample',negative='',width=256,height=256,steps=1,seed=42)
 def test_pci_join_reversed_vulkan_order(self):
  self.assertEqual(D['vulkan_identity548'](self.lib),{'vulkan0':'0'*31+'1','vulkan1':'0'*31+'2'})
  self.assertEqual(D['graphics_inventory548'](self.lib,'vulkan')[1]['uuid'],'0'*31+'2')
  self.assertNotIn('uuid',D['graphics_inventory548'](self.lib,'metal')[0])
 def test_generate_uuid_and_reject_mapping_change(self):
  ident='0'*31+'2';out=self.p/'image.png';out.unlink(missing_ok=True)
  self.assertEqual(D['generate'](self.lib,self.model,self.req(),out,threading.Event(),'vulkan',vulkan_uuid=ident),'Vulkan1');D['png_check'](out,256,256);out.unlink()
  with patch.dict(G,{'resolve_vulkan548':unittest.mock.Mock(side_effect=['Vulkan1','Vulkan0'])}):
   with self.assertRaisesRegex(ValueError,'mapping changed'):D['generate'](self.lib,self.model,self.req(),out,threading.Event(),'vulkan',vulkan_uuid=ident)
  self.assertFalse(out.exists())
 def test_missing_invalid_and_wrong_backend(self):
  for ident in ['0'*32,'0'*31+'3','Vulkan1']:
   with self.assertRaises(ValueError):D['resolve_vulkan548'](self.lib,ident)
  with self.assertRaises(ValueError):D['generate'](self.lib,self.model,self.req(),self.p/'bad.png',threading.Event(),'metal',vulkan_uuid='0'*31+'2')
 def test_unavailable_ambiguous_or_remapped(self):
  ident='0'*31+'2'
  with patch.dict(G,{'vulkan_identity548':lambda lib:{'vulkan0':ident}}):self.assertEqual(D['resolve_vulkan548'](self.lib,ident),'Vulkan0')
  for ids in ({},{'vulkan0':ident,'vulkan1':ident}):
   with patch.dict(G,{'vulkan_identity548':lambda lib:ids}):
    with self.assertRaises(ValueError):D['resolve_vulkan548'](self.lib,ident)
if __name__=='__main__':unittest.main(verbosity=2)
