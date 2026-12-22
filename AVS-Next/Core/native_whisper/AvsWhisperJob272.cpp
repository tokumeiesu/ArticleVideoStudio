// File job adapter for the unchanged Avalonia Whisper E10d callback ABI.
#include <algorithm>
#include <cstdint>
#include <fstream>
#include <iomanip>
#include <locale>
#include <mutex>
#include <sstream>
#include <string>
#include <vector>
#include <cstring>
#include <cstdio>
#ifdef _MSC_VER
#define AVS_WHISPER_EXPORT extern "C"
#else
#define AVS_WHISPER_EXPORT extern "C" __attribute__((visibility("default")))
#endif
#ifdef __ANDROID__
#include <android/api-level.h>
#endif
using poll_fn=int(*)(void*); using progress_fn=void(*)(int,void*); using segment_fn=int(*)(int64_t,int64_t,const char*,int,void*);
// Apple uses the legacy 34002 ABI; reuse the same bounded PCM/JSON job.
#ifdef AVS_WHISPER_APPLE
#define avs_whisper_e10d_transcribe avs_whisper340_transcribe
#define avs_whisper_e10d_abi avs_whisper340_abi
#define AVS_LEGACY_WHISPER_ABI 34002
#else
#define AVS_LEGACY_WHISPER_ABI 1
#endif
extern "C" int avs_whisper_e10d_transcribe(const char*,const float*,int,const char*,int,poll_fn,progress_fn,segment_fn,void*);
extern "C" int avs_whisper_e10d_abi();
#ifdef AVS_WHISPER_GPU530
extern "C" int avs_whisper530_transcribe(const char*,const float*,int,const char*,int,poll_fn,progress_fn,segment_fn,void*);
#endif
static std::mutex lease;
static uint32_t u32(const unsigned char* b){return uint32_t(b[0])|(uint32_t(b[1])<<8)|(uint32_t(b[2])<<16)|(uint32_t(b[3])<<24);}
static unsigned u16(const unsigned char* b){return unsigned(b[0])|(unsigned(b[1])<<8);}
static std::vector<float> read_pcm(const char* path){
 std::ifstream f(path,std::ios::binary|std::ios::ate);const auto length=f.tellg();
 if(length<44||length>9600000+65536)throw 1;
 f.seekg(0);unsigned char h[12];if(!f.read(reinterpret_cast<char*>(h),12)||memcmp(h,"RIFF",4)||memcmp(h+8,"WAVE",4)||uint64_t(u32(h+4))+8!=uint64_t(length))throw 1;
 bool fmt=false,data=false;std::vector<float> pcm;
 while(f.tellg()<length){unsigned char c[8];if(!f.read(reinterpret_cast<char*>(c),8))throw 1;uint32_t n=u32(c+4);const auto begin=f.tellg();if(begin<0||uint64_t(begin)+n+(n&1)>uint64_t(length))throw 1;
  if(!memcmp(c,"fmt ",4)){unsigned char v[16];if(fmt||n<16||!f.read(reinterpret_cast<char*>(v),16)||u16(v)!=1||u16(v+2)!=1||u32(v+4)!=16000||u32(v+8)!=32000||u16(v+12)!=2||u16(v+14)!=16)throw 1;fmt=true;}
  else if(!memcmp(c,"data",4)){if(!fmt||data||n%2||n<3200||n>9600000)throw 1;std::vector<unsigned char> raw(n);if(!f.read(reinterpret_cast<char*>(raw.data()),n))throw 1;pcm.resize(n/2);for(size_t i=0;i<pcm.size();++i){int v=u16(raw.data()+i*2);pcm[i]=(v>=32768?v-65536:v)/32768.f;}data=true;}
  f.seekg(begin+std::streamoff(n+(n&1)));if(!f)throw 1;
 }
 if(!fmt||!data)throw 1;return pcm;
}
struct Job {const char* cancel;int64_t frames;int64_t prior=0;int count=0;size_t chars=0;int trimmed=0,discarded=0;bool invalid=false;std::ostringstream json;};
static int poll(void* u){return std::ifstream(static_cast<Job*>(u)->cancel).good()?1:0;}
static void progress(int,void*){}
static int segment(int64_t a,int64_t b,const char* text,int n,void* u){
 auto& j=*static_cast<Job*>(u);if(!text||n<0||n>16000){j.invalid=true;return 1;}
 std::string s(text,n);for(char& c:s)if(static_cast<unsigned char>(c)<32)c=' ';const auto first=s.find_first_not_of(' ');if(first==std::string::npos)return 0;s=s.substr(first,s.find_last_not_of(' ')-first+1);
 size_t chars=0;for(unsigned char c:s)if((c&0xc0)!=0x80)++chars;
 if(chars>4000||a<j.prior||b<=a||b>(j.frames+159)/160+3000||j.chars+chars>60000){j.invalid=true;return 1;}
 for(size_t p=0;(p=s.find("-->",p))!=std::string::npos;){s.replace(p,3,"→");p+=3;}
 for(size_t p=0;p<s.size();++p){
  if(s[p]=='<'||s[p]=='>'){s.replace(p,1,s[p]=='<'?"＜":"＞");p+=2;}
 }
 // Whisper sometimes returns a segment end in its padded decoding tail.
 j.prior=b;j.chars+=chars;
 if(a*160>=j.frames){++j.discarded;return 0;}
 if(j.count>=1000){j.invalid=true;return 1;}
 const auto end=std::min(b*160,j.frames);if(end!=b*160)++j.trimmed;
 if(j.count++)j.json<<',';j.json<<"{\"start\":"<<a/100.0<<",\"end\":"<<end/16000.0<<",\"text\":\"";
 for(char c:s){if(c=='"'||c=='\\')j.json<<'\\';j.json<<c;}j.json<<"\"}";return 0;
}
AVS_WHISPER_EXPORT int avs_whisper_job272_abi(){
#ifdef __ANDROID__
 if(android_get_device_api_level()<26)return 0;
#endif
 return avs_whisper_e10d_abi()==AVS_LEGACY_WHISPER_ABI?272:0;
}
static bool language797(const char* s){if(!s)return false;for(const auto* value:{"auto","ja","en","zh","ko","fr","es","de"})if(!strcmp(s,value))return true;return false;}
static int run_job(const char* model,const char* wav,const char* output,const char* cancel,bool gpu,const char* lang){
 if(!language797(lang))return -31;
 if(!model||!wav||!output||!cancel||avs_whisper_job272_abi()!=272)return -10;
 std::unique_lock<std::mutex> lock(lease,std::try_to_lock);if(!lock.owns_lock())return -11;
 try {if(std::ifstream(output).good())return -12;auto pcm=read_pcm(wav);Job j{cancel,int64_t(pcm.size())};j.json.imbue(std::locale::classic());j.json<<std::setprecision(12);j.json<<"{\"segments\":[";if(poll(&j))return 1;
 auto transcribe=avs_whisper_e10d_transcribe;
#ifdef AVS_WHISPER_GPU530
 if(gpu)transcribe=avs_whisper530_transcribe;
#else
 if(gpu)return -29;
#endif
 const int rc=transcribe(model,pcm.data(),int(pcm.size()),lang,4,poll,progress,segment,&j);if(j.invalid)return -13;if(rc||poll(&j))return rc?rc:1;
 j.json<<"],\"tail_trimmed\":"<<j.trimmed<<",\"tail_discarded\":"<<j.discarded<<"}";std::ofstream f(output,std::ios::binary);f<<j.json.str();f.close();if(!f||poll(&j)){std::remove(output);return f?1:-14;}return 0;
 }catch(...){return -15;}
}

AVS_WHISPER_EXPORT int avs_whisper_job272(const char* model,const char* wav,const char* output,const char* cancel){return run_job(model,wav,output,cancel,false,"auto");}
AVS_WHISPER_EXPORT int avs_whisper_job797(const char* model,const char* wav,const char* output,const char* cancel,const char* lang){return run_job(model,wav,output,cancel,false,lang);}
#ifdef AVS_WHISPER_GPU530
AVS_WHISPER_EXPORT int avs_whisper_gpu530_abi(){
#ifdef __ANDROID__
 if(android_get_device_api_level()<29)return 0;
#endif
 return avs_whisper_job272_abi()==272?530:0;
}
AVS_WHISPER_EXPORT int avs_whisper_gpu530(const char* model,const char* wav,const char* output,const char* cancel){return avs_whisper_gpu530_abi()==530?run_job(model,wav,output,cancel,true,"auto"):-29;}
AVS_WHISPER_EXPORT int avs_whisper_gpu797(const char* model,const char* wav,const char* output,const char* cancel,const char* lang){return avs_whisper_gpu530_abi()==530?run_job(model,wav,output,cancel,true,lang):-29;}
#endif
