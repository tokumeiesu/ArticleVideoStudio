#pragma once
#include <cstddef>
#include <string>

// llama_token_to_piece returns bytes, not necessarily complete UTF-8 code
// points. The native CPU/GPU wrappers are shared by mobile and desktop.
class AvsLlamaUtf8800 {
    unsigned char held_[4]{};
    unsigned used_=0,total_=0;
public:
    // A clean stop may leave a single incomplete suffix. Keep it private
    // instead of passing it on to the strict UTF-8 consumers.
    bool push(const char* bytes,std::size_t count,std::string& complete){
        complete.clear();
        complete.reserve(count+used_);
        for(std::size_t i=0;i<count;++i){
            const auto b=static_cast<unsigned char>(bytes[i]);
            if(!used_){
                if(b<0x80){complete.push_back(static_cast<char>(b));continue;}
                if(b>=0xc2&&b<=0xdf)total_=2;
                else if(b>=0xe0&&b<=0xef)total_=3;
                else if(b>=0xf0&&b<=0xf4)total_=4;
                else return false;
                held_[used_++]=b;
                continue;
            }
            if(b<0x80||b>0xbf)return false;
            if(used_==1&&((held_[0]==0xe0&&b<0xa0)||(held_[0]==0xed&&b>0x9f)||
                (held_[0]==0xf0&&b<0x90)||(held_[0]==0xf4&&b>0x8f)))return false;
            held_[used_++]=b;
            if(used_==total_){
                complete.append(reinterpret_cast<const char*>(held_),total_);
                used_=0;total_=0;
            }
        }
        return true;
    }
};

