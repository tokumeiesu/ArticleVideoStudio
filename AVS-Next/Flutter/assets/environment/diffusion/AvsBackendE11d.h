#pragma once
#include <string>
#include <sstream>
#include <cctype>
#include <chrono>
#include <climits>
namespace avs11 {
using PhaseClock419=std::chrono::steady_clock;
inline int elapsed_ms419(PhaseClock419::time_point start,PhaseClock419::time_point end) {
    auto ms=std::chrono::duration_cast<std::chrono::milliseconds>(end-start).count();
    return ms<0?0:ms>INT_MAX?INT_MAX:static_cast<int>(ms);
}
// Reserved progress step values: -101 context, -102 generate, -103 media write.
inline void phase419(void(*cb)(int,int),int stage,PhaseClock419::time_point start,PhaseClock419::time_point end){if(cb&&stage>=1&&stage<=3)cb(-100-stage,elapsed_ms419(start,end));}
inline bool vulkan_name(const std::string& name) {
    if(name.size()<7 || name.size()>16) return false;
    const char* prefix="vulkan";
    for(size_t i=0;i<6;i++) if(std::tolower(static_cast<unsigned char>(name[i]))!=prefix[i]) return false;
    for(size_t i=6;i<name.size();i++) if(name[i]<'0'||name[i]>'9') return false;
    return true;
}
inline bool metal_name(const std::string& name) {
    if(name.size()<5||name.size()>16)return false;
    const char* prefix="metal";for(size_t i=0;i<5;i++)if(std::tolower(static_cast<unsigned char>(name[i]))!=prefix[i])return false;
    for(size_t i=5;i<name.size();i++)if(name[i]<'0'||name[i]>'9')return false;
    return true;
}
inline std::string select_backend(const std::string& policy,const std::string& devices) {
    if(policy=="cpu") return "cpu";
    if(policy!="auto"&&policy!="vulkan"&&policy!="metal") return {};
    std::istringstream rows(devices);std::string row;
    while(std::getline(rows,row)) {auto tab=row.find('\t');if(tab==std::string::npos)continue;auto name=row.substr(0,tab);if((policy=="metal"&&metal_name(name))||(policy=="vulkan"&&vulkan_name(name))||(policy=="auto"&&(metal_name(name)||vulkan_name(name))))return name;}
    return policy=="auto"?"cpu":std::string{};
}
}
