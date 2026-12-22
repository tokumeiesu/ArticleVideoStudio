// Included only in the verified GPU build of the pinned whisper.cpp source.
// Observe scheduler assignment and completion, rather than inferring GPU use from logs.
#include <cstdlib>
namespace {
struct AvsWhisperProof530 { ggml_backend_sched_t sched; ggml_backend_dev_t device; bool completed=false; ggml_tensor * pending=nullptr; };
static bool avs_whisper_observe530(ggml_tensor * t,bool ask,void * u) {
    auto & p=*static_cast<AvsWhisperProof530*>(u);
    if (!ask) { if(t && t==p.pending) p.completed=true; p.pending=nullptr; return true; }
    if(p.completed || !t || t->op!=GGML_OP_MUL_MAT) return false;
    auto backend=ggml_backend_sched_get_tensor_backend(p.sched,t);
    if(!backend || ggml_backend_get_device(backend)!=p.device) return false;
    p.pending=t; return true;
}
static ggml_backend_dev_t avs_whisper_device530(int * ordinal) {
    int wanted=0;
#ifdef AVS_DESKTOP_DEVICE544
    if(const char* raw=std::getenv("AVS_GPU_ORDINAL544")){
        if(!*raw)return nullptr;
        for(const char* p=raw;*p;++p){if(*p<'0'||*p>'9'||wanted>6)return nullptr;wanted=wanted*10+(*p-'0');}
        if(wanted>63)return nullptr;
    }
#endif
    int index=0, matching=0;
    for(size_t i=0;i<ggml_backend_dev_count();++i) {
        auto dev=ggml_backend_dev_get(i);
        if(!dev || ggml_backend_dev_type(dev)!=GGML_BACKEND_DEVICE_TYPE_GPU) continue;
        auto reg=ggml_backend_dev_backend_reg(dev);
        const char * name=reg?ggml_backend_reg_name(reg):nullptr;
        std::string lower=name?name:"";
        for(auto & c:lower) if(c>='A' && c<='Z') c=char(c-'A'+'a');
        if(lower==AVS_WHISPER_GPU530 && matching++==wanted) { *ordinal=index; return dev; }
        ++index;
    }
    return nullptr;
}
}
// This private entry point stays in the whisper static library; it is not a public ABI.
extern "C" int avs_whisper530_device_index() { int i=-1; return avs_whisper_device530(&i)?i:-1; }
extern "C" int avs_whisper530_full(whisper_context * ctx,whisper_full_params params,const float * pcm,int count) {
    int ordinal=-1;auto dev=avs_whisper_device530(&ordinal);
    if(!dev || !ctx || !ctx->state) return -29;
    auto & state=*ctx->state;
    bool found=false;
    for(auto backend:state.backends) if(backend && ggml_backend_get_device(backend)==dev) found=true;
    if(!found) return -29;
    AvsWhisperProof530 proof{state.sched_encode.sched,dev};
    if(!proof.sched) return -29;
    struct Guard {ggml_backend_sched_t s; ~Guard(){ggml_backend_sched_set_eval_callback(s,nullptr,nullptr);}} guard{proof.sched};
    ggml_backend_sched_set_eval_callback(proof.sched,avs_whisper_observe530,&proof);
    int rc=whisper_full(ctx,params,pcm,count);
    if(rc) return rc;
    return proof.completed?0:-30;
}
