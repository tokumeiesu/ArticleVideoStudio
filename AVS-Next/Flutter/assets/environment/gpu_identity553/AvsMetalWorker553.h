// Desktop only. A singleton join is intentional; never join GPUs by description or ordinal.
#pragma once
#include <cstdlib>
#include <string>
#include <fstream>
#include <filesystem>
#if defined(AVS_METAL_WORKER553)
#include "ggml-backend.h"
std::string avs_metal_boot_identity549();
static std::string avs_metal_worker_identity553(){
    size_t count=ggml_backend_dev_count(); if(count>256)return {};
    size_t matching=0;
    for(size_t i=0;i<count;++i){
        auto dev=ggml_backend_dev_get(i);if(!dev)continue;
        auto kind=ggml_backend_dev_type(dev);
        if(kind!=GGML_BACKEND_DEVICE_TYPE_GPU
#if defined(AVS_METAL_WORKER553_IGPU)
           &&kind!=GGML_BACKEND_DEVICE_TYPE_IGPU
#endif
        )continue;
        auto reg=ggml_backend_dev_backend_reg(dev);const char* raw=reg?ggml_backend_reg_name(reg):nullptr;
        std::string name=raw?raw:"";for(auto& c:name)if(c>='A'&&c<='Z')c=char(c-'A'+'a');
        if(name=="metal")++matching;
    }
    return matching==1?avs_metal_boot_identity549():std::string{};
}
#endif
struct AvsMetalWorker553 {
    std::string identity;
    bool begin(){
        auto requested=std::getenv("AVS_METAL_IDENTITY553");if(!requested)return true;
#if defined(AVS_METAL_WORKER553)
        auto ordinal=std::getenv("AVS_GPU_ORDINAL544");
        if(!ordinal||std::string(ordinal)!="0"||std::filesystem::exists("metal-identity553.txt")||std::filesystem::is_symlink("metal-identity553.txt"))return false;
        identity=avs_metal_worker_identity553();
        return !identity.empty()&&(std::string(requested)=="select"||std::string(requested)==identity);
#else
        return false;
#endif
    }
    bool finish(){
        if(identity.empty())return true;
#if defined(AVS_METAL_WORKER553)
        if(avs_metal_worker_identity553()!=identity)return false;
        if(std::filesystem::exists("metal-identity553.txt")||std::filesystem::is_symlink("metal-identity553.txt"))return false;
        std::ofstream out("metal-identity553.txt",std::ios::binary);out<<identity;out.close();return bool(out);
#else
        return false;
#endif
    }
};
