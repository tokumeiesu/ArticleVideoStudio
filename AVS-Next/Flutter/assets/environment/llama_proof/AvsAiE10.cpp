#include "llama.h"
#include "AvsLlamaUtf8800.h"
#include "AvsLlamaChat801.h"
#ifdef _MSC_VER
#define AVS_HIDDEN
#else
#define AVS_HIDDEN __attribute__((visibility("hidden")))
#endif
#include <algorithm>
#include <memory>
#include <mutex>
#include <string>
#include <vector>
#include <cstdint>
#include <cstring>
#include <cctype>
#include <cstdlib>

namespace {
using poll_fn=int(*)(void*);using emit_fn=int(*)(const void*,int,void*);
struct callbacks {poll_fn poll;void* user;};
bool aborted(void* p){auto& c=*static_cast<callbacks*>(p);return c.poll(c.user)!=0;}
bool loading(float,void* p){return !aborted(p);}
std::mutex engine;
#if defined(AVS_LLAMA_GPU529)
// Observe a completed matrix multiplication whose output buffer is owned by
// the explicitly selected device. Not a utilization measurement or proof of
// all operations offloaded. The pinned scheduler synchronizes before ask=false.
static int avs_gpu_ordinal544(){
    int wanted=0;
#ifdef AVS_DESKTOP_DEVICE544
    if(const char* raw=std::getenv("AVS_GPU_ORDINAL544")){
        if(!*raw)return -1;
        for(const char* p=raw;*p;++p){if(*p<'0'||*p>'9'||wanted>6)return -1;wanted=wanted*10+(*p-'0');}
        if(wanted>63)return -1;
    }
#endif
    return wanted;
}
struct GpuProof529 {ggml_backend_dev_t device;bool completed=false;ggml_tensor* pending=nullptr;};
bool observe529(ggml_tensor* t,bool ask,void* user){
    auto& proof=*static_cast<GpuProof529*>(user);
    if(!ask){if(t&&t==proof.pending)proof.completed=true;proof.pending=nullptr;return true;}
    if(proof.completed||!t||(t->op!=GGML_OP_MUL_MAT&&t->op!=GGML_OP_MUL_MAT_ID)||!t->buffer||t->view_src)return false;
    auto type=ggml_backend_buffer_get_type(t->buffer);
    if(!type||ggml_backend_buft_get_device(type)!=proof.device)return false;
    proof.pending=t;return true;
}
#endif
}
extern "C" AVS_HIDDEN int avs_ai_e10_abi(){return 10001;}
extern "C" AVS_HIDDEN int avs_llama274_generate_internal(const char* path,const char* system,const char* input,int chat,int context,int limit,int threads,poll_fn poll,emit_fn emit,void* user,int gpu){
    if(!path||!system||!input||!poll||!emit||context<256||context>16384||limit<1||limit>(context>4096?4096:512)||limit>=context)return -1;
    std::lock_guard<std::mutex> lock(engine);
    callbacks cb{poll,user};if(aborted(&cb))return -2;
    try{
        // Job-scoped backend; model/context/sampler destruct before backend.
        struct Backend {Backend(){llama_backend_init();} ~Backend(){llama_backend_free();}} backend;
        auto params=llama_model_default_params();params.n_gpu_layers=0;
#if defined(AVS_LLAMA_GPU529)
        ggml_backend_dev_t selected[2]={nullptr,nullptr};
        if(gpu){
            if(!llama_supports_gpu_offload())return -29;
            const int wanted=avs_gpu_ordinal544();if(wanted<0)return -29;int ordinal=0;
            for(size_t i=0;i<ggml_backend_dev_count();++i){
                auto dev=ggml_backend_dev_get(i);if(!dev)continue;
                const auto type=ggml_backend_dev_type(dev);
                if(type!=GGML_BACKEND_DEVICE_TYPE_GPU&&type!=GGML_BACKEND_DEVICE_TYPE_IGPU)continue;
                auto reg=ggml_backend_dev_backend_reg(dev);if(!reg)continue;
                auto name=ggml_backend_reg_name(reg);if(!name)continue;
                std::string lower(name);for(auto& c:lower)c=static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
                if(lower==AVS_LLAMA_GPU529 && ordinal++==wanted){selected[0]=dev;break;}
            }
            if(!selected[0])return -29;
            params.devices=selected;params.n_gpu_layers=999;
        }else{params.devices=selected;}
#else
        if(gpu)return -29;
#endif
        params.progress_callback=loading;params.progress_callback_user_data=&cb;
        std::unique_ptr<llama_model,decltype(&llama_model_free)> model(llama_model_load_from_file(path,params),llama_model_free);
        if(!model||aborted(&cb))return -3;if(llama_model_has_encoder(model.get()))return -4;
        std::string prompt(input);
        if(chat){const char* tmpl=llama_model_chat_template(model.get(),nullptr);if(!tmpl)return -5;llama_chat_message messages[]={{"system",system},{"user",input}};std::vector<char> rendered(262144);int n=llama_chat_apply_template(tmpl,messages,2,true,rendered.data(),rendered.size());if(n<=0||n>=static_cast<int>(rendered.size()))return -5;prompt.assign(rendered.data(),n);
            char arch[40]{};
            if(llama_model_meta_val_str(model.get(),"general.architecture",arch,sizeof(arch))>0)
                avs::applyQwen3NonThinking(arch,tmpl,prompt);
        }
        const auto* vocab=llama_model_get_vocab(model.get());std::vector<llama_token> tokens(context);int n=llama_tokenize(vocab,prompt.data(),static_cast<int>(prompt.size()),tokens.data(),context,true,true);if(n<=0||n>context-limit)return -6;
        // Allocate only the context tier required by the actual templated token count.
        // Mobile callers retain their existing fixed 4096-token ABI.
        int allocated=context;
        if(context==16384){allocated=4096;while(allocated<n+limit)allocated*=2;}
        auto cp=llama_context_default_params();cp.n_ctx=allocated;cp.n_batch=std::min(allocated,512);cp.n_ubatch=std::min(allocated,128);cp.n_threads=cp.n_threads_batch=std::clamp(threads,1,4);cp.abort_callback=aborted;cp.abort_callback_data=&cb;
        #if defined(AVS_LLAMA_GPU529)
        GpuProof529 proof{selected[0]};
        if(gpu){cp.cb_eval=observe529;cp.cb_eval_user_data=&proof;cp.offload_kqv=true;cp.op_offload=true;}
        else{cp.offload_kqv=false;cp.op_offload=false;}
#endif
        std::unique_ptr<llama_context,decltype(&llama_free)> ctx(llama_init_from_model(model.get(),cp),llama_free);if(!ctx)return -7;
        std::unique_ptr<llama_sampler,decltype(&llama_sampler_free)> sampler(llama_sampler_init_greedy(),llama_sampler_free);if(!sampler)return -8;
        auto decode=[&](llama_batch batch){
#if defined(AVS_LLAMA_GPU529)
            proof.completed=false;proof.pending=nullptr;
#endif
            if(aborted(&cb)||llama_decode(ctx.get(),batch)!=0)return -9;
#if defined(AVS_LLAMA_GPU529)
            if(gpu&&!proof.completed)return -30;
#endif
            return 0;
        };
        for(int i=0;i<n;i+=512){int rc=decode(llama_batch_get_one(tokens.data()+i,std::min(512,n-i)));if(rc)return rc;}
        AvsLlamaUtf8800 utf8;std::string complete;
        for(int i=0;i<limit;i++){
            if(aborted(&cb))return -2;auto token=llama_sampler_sample(sampler.get(),ctx.get(),-1);if(llama_vocab_is_eog(vocab,token))return 0;
            char piece[8192];int len=llama_token_to_piece(vocab,token,piece,sizeof(piece),0,false);if(len<0||len>static_cast<int>(sizeof(piece)))return -10;
            if(!utf8.push(piece,static_cast<size_t>(len),complete))return -12;
            for(size_t off=0;off<complete.size();){
                size_t end=std::min(off+size_t(8192),complete.size());
                while(end<complete.size()&&(static_cast<unsigned char>(complete[end])&0xc0)==0x80)--end;
                if(emit(complete.data()+off,static_cast<int>(end-off),user))return -2;
                off=end;
            }
            if(i+1<limit){int rc=decode(llama_batch_get_one(&token,1));if(rc)return rc;}
        }return 1;
    }catch(...){return -11;}
}
