#pragma once
#include "ggml.h"
#include "ggml-backend.h"
#include <string>
#include <cctype>
// Single-device upstream eval callback: ask=false follows backend synchronization.
// This is model graph evidence, not a driver trace or all-operations GPU proof.
struct AvsGpuProof537 {std::string device; bool completed=false; ggml_tensor* pending=nullptr;};
static std::string avs_lower537(std::string s){for(auto& c:s)c=static_cast<char>(std::tolower(static_cast<unsigned char>(c)));return s;}
static bool avs_gpu_observe537(ggml_tensor* t,bool ask,void* data){
 auto& p=*static_cast<AvsGpuProof537*>(data);
 if(!ask){if(t&&p.pending==t)p.completed=true;p.pending=nullptr;return true;}
 p.pending=nullptr;
 if(p.completed||!t||t->op!=GGML_OP_MUL_MAT||!t->buffer||t->view_src)return false;
 auto type=ggml_backend_buffer_get_type(t->buffer);auto dev=type?ggml_backend_buft_get_device(type):nullptr;
 if(!dev)return false;
 auto name=ggml_backend_dev_name(dev);auto kind=ggml_backend_dev_type(dev);
 if(!name||(kind!=GGML_BACKEND_DEVICE_TYPE_GPU&&kind!=GGML_BACKEND_DEVICE_TYPE_IGPU)||avs_lower537(name)!=avs_lower537(p.device))return false;
 p.pending=t;return true;
}
