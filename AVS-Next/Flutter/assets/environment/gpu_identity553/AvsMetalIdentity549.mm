// macOS only. Registry entry IDs are scoped to an OS boot, not hardware UUIDs.
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include <sys/sysctl.h>
#include <cstdio>
#include <cstring>
#include <string>
#include <cstdint>
std::string avs_metal_boot_identity549(){
 @autoreleasepool {
  NSArray<id<MTLDevice>> *devices=MTLCopyAllDevices();
  if(devices.count!=1)return {};
  const uint64_t registry=devices[0].registryID;if(!registry)return {};
  char boot[64]{};size_t size=sizeof(boot);
  if(sysctlbyname("kern.bootsessionuuid",boot,&size,nullptr,0)!=0||size!=37||boot[36]!=0)return {};
  for(size_t i=0;i<36;i++){
   char& c=boot[i];if(c>='A'&&c<='F')c+=32;
   if(i==8||i==13||i==18||i==23){if(c!='-')return {};}
   else if(!((c>='0'&&c<='9')||(c>='a'&&c<='f')))return {};
  }
  if(std::strcmp(boot,"00000000-0000-0000-0000-000000000000")==0)return {};
  char id[17]{};std::snprintf(id,sizeof(id),"%016llx",static_cast<unsigned long long>(registry));
  return std::string(boot)+":"+id;
 }
}
