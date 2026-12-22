#include <cassert>
#include <cstdint>
#include <cstring>
#include <fstream>
#include <string>
using poll_fn=int(*)(void*);
using progress_fn=void(*)(int,void*);
using segment_fn=int(*)(int64_t,int64_t,const char*,int,void*);
extern "C" int avs_whisper_e10d_abi(){return 1;}
extern "C" int avs_whisper_e10d_transcribe(const char* mode,const float*,int,const char*,int,poll_fn,progress_fn,segment_fn emit,void* job){
 if(!std::strcmp(mode,"reverse"))return emit(25,15,"bad",3,job);
 if(!std::strcmp(mode,"past-cap"))return emit(0,3502,"too far",7,job);
 if(!std::strcmp(mode,"overlap")){if(emit(0,105,"first",5,job))return 1;return emit(100,120,"second",6,job);}
 if(emit(0,105,"first",5,job))return 1;
 if(emit(105,900,"second",6,job))return 1;
 return emit(900,1000,"pad",3,job);
}
extern "C" int avs_whisper_job797(const char*,const char*,const char*,const char*,const char*);
int main(int argc,char** argv){
 assert(argc==4);
 assert(avs_whisper_job797("good",argv[1],argv[2],argv[3],"ja")==0);
 std::ifstream f(argv[2]);std::string s;std::getline(f,s);
 assert(s=="{\"segments\":[{\"start\":0,\"end\":1.05,\"text\":\"first\"},{\"start\":1.05,\"end\":5.0004375,\"text\":\"second\"}],\"tail_trimmed\":1,\"tail_discarded\":1}");
 const auto fail=std::string(argv[2])+".invalid";
 for(const auto* mode:{"reverse","past-cap","overlap"}){
  assert(avs_whisper_job797(mode,argv[1],fail.c_str(),argv[3],"ja")==-13);
  assert(!std::ifstream(fail).good());
 }
}

