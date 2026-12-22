#include <iostream>
#include <fstream>
#include <string>
#include <cstring>
#include <cstdlib>
#include <filesystem>
#include <thread>
#include <chrono>
#include "../gpu_identity553/AvsMetalWorker553.h"
#include "../gpu_identity553/AvsVulkanWorker553.h"
#ifdef _WIN32
#include <windows.h>
#endif
using poll_fn=int(*)(void*);using emit_fn=int(*)(const void*,int,void*);
extern "C" int avs_llama274_generate_internal(const char*,const char*,const char*,int,int,int,int,poll_fn,emit_fn,void*,int);
static void watch_owner(){
#ifdef _WIN32
 const auto* value=_wgetenv(L"AVS_LLAMA_OWNER_HEARTBEAT");
#else
 const auto* value=std::getenv("AVS_LLAMA_OWNER_HEARTBEAT");
#endif
 if(!value||!*value)return;
 const std::filesystem::path path(value);
 auto check=[path]{std::error_code ec;auto stamp=std::filesystem::last_write_time(path,ec);
 if(ec||std::filesystem::file_time_type::clock::now()-stamp>std::chrono::seconds(15))std::_Exit(74);};
 check();std::thread([check]{for(;;){std::this_thread::sleep_for(std::chrono::seconds(1));check();}}).detach();
}
static std::string read_prompt(const char* name){
 std::ifstream f(name,std::ios::binary|std::ios::ate);auto len=f.tellg();if(len<0||len>262144)throw 1;
 std::string s(static_cast<size_t>(len),'\0');f.seekg(0);if(!f.read(s.data(),len)||s.find('\0')!=std::string::npos)throw 1;return s;
}
static int poll(void*){return std::filesystem::exists("proof-cancel");}
static int emit(const void* p,int n,void* u){auto& s=*static_cast<std::string*>(u);if(!p||n<0||n>8192||s.size()+size_t(n)>196608||poll(nullptr))return 1;s.append(static_cast<const char*>(p),n);return 0;}
static int run(const std::string& model,const std::string& limit){
 watch_owner();AvsVulkanWorker553 vulkan;if(!vulkan.begin()){std::cerr<<"Vulkan physical identity unavailable or changed\n";return 5;}AvsMetalWorker553 physical;if(!physical.begin()){std::cerr<<"Metal physical identity unavailable or changed\n";return 5;}try{size_t pos=0;int count=std::stoi(limit,&pos);if(pos!=limit.size()||count<1||count>4096||std::filesystem::exists("proof-text")||poll(nullptr))return 2;
 auto system=read_prompt("proof-system"),prompt=read_prompt("proof-prompt");if(system.size()+prompt.size()>262144)return 2;
 std::string text;int rc=avs_llama274_generate_internal(model.c_str(),system.c_str(),prompt.c_str(),1,16384,count,4,poll,emit,&text,1);
 if(rc<0||rc>1||text.empty()||poll(nullptr)){if(rc==-6)std::cerr<<"LLM context exceeded: templated input plus requested output must fit 16384 tokens\n";std::cerr<<"AVS LLM GPU proof failed: "<<rc<<'\n';return 3;}
 if(!physical.finish()||!vulkan.finish())return 5;
 std::ofstream out("proof-text",std::ios::binary);out.write(text.data(),text.size());out.close();if(!out||poll(nullptr)){std::filesystem::remove("proof-text");return 3;}return rc==0?0:4;
 }catch(...){return 2;}
}
#ifdef _WIN32
static std::string utf8(const wchar_t* s){int n=WideCharToMultiByte(CP_UTF8,WC_ERR_INVALID_CHARS,s,-1,nullptr,0,nullptr,nullptr);if(n<=0)throw 1;std::string out(n,'\0');if(!WideCharToMultiByte(CP_UTF8,WC_ERR_INVALID_CHARS,s,-1,out.data(),n,nullptr,nullptr))throw 1;out.pop_back();return out;}
int wmain(int argc,wchar_t** argv){try{if(argc==2&&std::wstring(argv[1])==L"--help"){std::cout<<"AVS LLM graph proof 538\n";return 0;}if(argc!=3)return 2;return run(utf8(argv[1]),utf8(argv[2]));}catch(...){return 2;}}
#else
int main(int argc,char** argv){if(argc==2&&!strcmp(argv[1],"--help")){std::cout<<"AVS LLM graph proof 538\n";return 0;}if(argc!=3)return 2;return run(argv[1],argv[2]);}
#endif
