// AVS-owned one-shot GPU process; no external endpoint or CPU fallback.
#include <iostream>
#include <string>
#include <cstdint>
#include <cstring>
#include <cstdlib>
#include <filesystem>
#include <thread>
#include <chrono>
#include "../gpu_identity553/AvsMetalWorker553.h"
#ifdef _WIN32
#include <windows.h>
#endif
extern "C" int avs_whisper_gpu530_abi();
extern "C" int avs_whisper_gpu797(const char*,const char*,const char*,const char*,const char*);
// The legacy CPU CLI is a separate verified runtime. Never silently call it.
extern "C" int avs_whisper_e10d_abi(){return 1;}
extern "C" int avs_whisper_e10d_transcribe(const char*,const float*,int,const char*,int,int(*)(void*),void(*)(int,void*),int(*)(int64_t,int64_t,const char*,int,void*),void*){return -29;}
static void watch_owner(){
#ifdef _WIN32
 const auto* value=_wgetenv(L"AVS_WHISPER_OWNER_HEARTBEAT");
#else
 const auto* value=std::getenv("AVS_WHISPER_OWNER_HEARTBEAT");
#endif
 if(!value||!*value)return;
 const std::filesystem::path path(value);
 auto check=[path]{std::error_code ec;auto stamp=std::filesystem::last_write_time(path,ec);
 if(ec||std::filesystem::file_time_type::clock::now()-stamp>std::chrono::seconds(45))std::_Exit(74);};
 check();std::thread([check]{for(;;){std::this_thread::sleep_for(std::chrono::seconds(1));check();}}).detach();
}
static int run(const std::string& model,const std::string& wav,const std::string& lang){
 watch_owner();AvsMetalWorker553 physical;if(!physical.begin()){std::cerr<<"Metal physical identity unavailable or changed\n";return 5;}
 if(avs_whisper_gpu530_abi()!=530)return 2;
 if(wav!="audio.wav" && wav!="probe.wav")return 2;
 const int rc=avs_whisper_gpu797(model.c_str(),wav.c_str(),"gpu-result.json","gpu-cancel",lang.c_str());
 if(rc){std::cerr<<"AVS Whisper GPU inference failed: "<<rc<<'\n';return 3;}
 if(!physical.finish())return 5;
 return 0;
}
#ifdef _WIN32
static std::string utf8(const wchar_t* s){int n=WideCharToMultiByte(CP_UTF8,WC_ERR_INVALID_CHARS,s,-1,nullptr,0,nullptr,nullptr);if(n<=0)throw 1;std::string out(n,'\0');if(!WideCharToMultiByte(CP_UTF8,WC_ERR_INVALID_CHARS,s,-1,out.data(),n,nullptr,nullptr))throw 1;out.pop_back();return out;}
int wmain(int argc,wchar_t** argv){try{if(argc==2&&std::wstring(argv[1])==L"--help"){std::cout<<"AVS Whisper GPU ABI 530\n";return avs_whisper_gpu530_abi()==530?0:2;}if(argc!=3&&argc!=4)return 2;return run(utf8(argv[1]),utf8(argv[2]),argc==4?utf8(argv[3]):"auto");}catch(...){return 2;}}
#else
int main(int argc,char** argv){if(argc==2&&!strcmp(argv[1],"--help")){std::cout<<"AVS Whisper GPU ABI 530\n";return avs_whisper_gpu530_abi()==530?0:2;}if(argc!=3&&argc!=4)return 2;return run(argv[1],argv[2],argc==4?argv[3]:"auto");}
#endif
