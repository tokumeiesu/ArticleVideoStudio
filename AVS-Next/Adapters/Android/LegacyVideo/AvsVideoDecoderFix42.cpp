// Experimental single-video output. Decoder surface -> PRIVATE AImage -> borrowed AHardwareBuffer.
// The AImage owns the acquired slot until the next request/close; the consumer must complete GPU reads first.
#include <media/NdkMediaCodec.h>
#include <media/NdkMediaExtractor.h>
#include <media/NdkMediaFormat.h>
#include <media/NdkImageReader.h>
#include <media/NdkImage.h>
#include <android/hardware_buffer.h>
#include <fcntl.h>
#include <unistd.h>
#include <sys/stat.h>
#include <poll.h>
#include <chrono>
#include <thread>
#include <cstdint>
#include <cstring>
#include <cstdlib>
#include <memory>
#include <stdexcept>
#include <algorithm>
namespace {
using Clock=std::chrono::steady_clock;
void need42(bool ok){if(!ok)throw std::runtime_error("GPU video decoder unsupported or failed");}
int32_t integer42(AMediaFormat* f,const char* key,int32_t fallback=0){int32_t n=0;return AMediaFormat_getInt32(f,key,&n)?n:fallback;}
struct FormatDelete{void operator()(AMediaFormat* f)const{if(f)AMediaFormat_delete(f);}};
using Format=std::unique_ptr<AMediaFormat,FormatDelete>;
struct Decoder42 {
 AMediaExtractor* extractor=nullptr;AMediaCodec* codec=nullptr;AImageReader* reader=nullptr;AImage* held=nullptr;
 int width=0,height=0;bool started=false,inputEnded=false,outputEnded=false;int64_t pts=-1,lastTarget=-1;
 ~Decoder42(){if(held)AImage_delete(held);if(codec){if(started)AMediaCodec_stop(codec);AMediaCodec_delete(codec);}if(reader)AImageReader_delete(reader);if(extractor)AMediaExtractor_delete(extractor);}
 void init(const char* path,int w,int h,int64_t start=-1){
  extractor=AMediaExtractor_new();need42(extractor!=nullptr);int fd=open(path,O_RDONLY|O_CLOEXEC);need42(fd>=0);struct stat st{};
  bool ok=fstat(fd,&st)==0&&st.st_size>0&&AMediaExtractor_setDataSourceFd(extractor,fd,0,st.st_size)==AMEDIA_OK;close(fd);need42(ok);
  Format format;for(size_t i=0;i<AMediaExtractor_getTrackCount(extractor);i++){Format f(AMediaExtractor_getTrackFormat(extractor,i));const char* mime=nullptr;if(!f||!AMediaFormat_getString(f.get(),AMEDIAFORMAT_KEY_MIME,&mime)||!mime||strncmp(mime,"video/",6))continue;
   // First video track only. Restrict to SDR AVC, 16:9, square-pixel, no rotation/crop/transfer conversion.
   need42(!strcmp(mime,"video/avc"));width=integer42(f.get(),AMEDIAFORMAT_KEY_WIDTH);height=integer42(f.get(),AMEDIAFORMAT_KEY_HEIGHT);
   int sarw=integer42(f.get(),"sar-width",1),sarh=integer42(f.get(),"sar-height",1),standard=integer42(f.get(),"color-standard"),transfer=integer42(f.get(),"color-transfer");
   need42(width>0&&height>0&&int64_t(width)*height<=8294400&&int64_t(width)*h==int64_t(height)*w&&sarw>0&&sarw==sarh&&integer42(f.get(),"rotation-degrees")==0&&(standard==0||standard==1)&&(transfer==0||transfer==3));
   need42(AMediaExtractor_selectTrack(extractor,i)==AMEDIA_OK);format=std::move(f);break;
  }
  need42(bool(format));if(start>=0)need42(AMediaExtractor_seekTo(extractor,start,AMEDIAEXTRACTOR_SEEK_PREVIOUS_SYNC)==AMEDIA_OK);need42(AImageReader_newWithUsage(width,height,AIMAGE_FORMAT_PRIVATE,AHARDWAREBUFFER_USAGE_GPU_SAMPLED_IMAGE,3,&reader)==AMEDIA_OK&&reader);
  ANativeWindow* window=nullptr;need42(AImageReader_getWindow(reader,&window)==AMEDIA_OK&&window); // borrowed from reader
  codec=AMediaCodec_createDecoderByType("video/avc");need42(codec!=nullptr);need42(AMediaCodec_configure(codec,format.get(),window,nullptr,0)==AMEDIA_OK);need42(AMediaCodec_start(codec)==AMEDIA_OK);started=true;
 }
 void acquire(int64_t expected){
  AImage* image=nullptr;int fence=-1;auto until=Clock::now()+std::chrono::seconds(2);
  while(Clock::now()<until){auto rc=AImageReader_acquireNextImageAsync(reader,&image,&fence);if(rc==AMEDIA_OK&&image)break;need42(rc==AMEDIA_IMGREADER_NO_BUFFER_AVAILABLE);std::this_thread::sleep_for(std::chrono::milliseconds(1));}
  need42(image!=nullptr);std::unique_ptr<AImage,decltype(&AImage_delete)> own(image,AImage_delete);
  if(fence>=0){pollfd p{fence,POLLIN,0};int ready=poll(&p,1,1500);close(fence);need42(ready==1&&(p.revents&POLLIN));}
  int64_t timestamp=0;need42(AImage_getTimestamp(image,&timestamp)==AMEDIA_OK&&timestamp>=0&&std::llabs(timestamp/1000-expected)<=2);
  AImageCropRect crop{};need42(AImage_getCropRect(image,&crop)==AMEDIA_OK&&crop.left==0&&crop.top==0&&crop.right==width&&crop.bottom==height);
  AHardwareBuffer* b=nullptr;need42(AImage_getHardwareBuffer(image,&b)==AMEDIA_OK&&b);AHardwareBuffer_Desc desc{};AHardwareBuffer_describe(b,&desc);need42(desc.width==uint32_t(width)&&desc.height==uint32_t(height)&&desc.layers==1&&(desc.usage&AHARDWAREBUFFER_USAGE_GPU_SAMPLED_IMAGE));
  if(held)AImage_delete(held);held=own.release();pts=expected;
 }
 AHardwareBuffer* read(int64_t target,int64_t* actual){
  need42(target>=0&&target>=lastTarget);lastTarget=target;
  if(!(held&&pts>=target&&pts-target<=150000)){
   auto until=Clock::now()+std::chrono::seconds(5);
   while(!outputEnded&&Clock::now()<until){
    for(int i=0;i<8&&!inputEnded;i++){ssize_t in=AMediaCodec_dequeueInputBuffer(codec,0);if(in<0)break;size_t cap=0;uint8_t* data=AMediaCodec_getInputBuffer(codec,in,&cap);need42(data&&cap);ssize_t n=AMediaExtractor_readSampleData(extractor,data,cap);int64_t sample=AMediaExtractor_getSampleTime(extractor);inputEnded=n<0;need42(inputEnded||(size_t(n)<=cap&&sample>=0));need42(AMediaCodec_queueInputBuffer(codec,in,0,inputEnded?0:size_t(n),inputEnded?0:uint64_t(sample),inputEnded?AMEDIACODEC_BUFFER_FLAG_END_OF_STREAM:0)==AMEDIA_OK);if(!inputEnded)AMediaExtractor_advance(extractor);}
    AMediaCodecBufferInfo info{};ssize_t out=AMediaCodec_dequeueOutputBuffer(codec,&info,2000);if(out<0)continue;
    outputEnded=(info.flags&AMEDIACODEC_BUFFER_FLAG_END_OF_STREAM)!=0;
    bool render=info.size>0&&!(info.flags&AMEDIACODEC_BUFFER_FLAG_CODEC_CONFIG)&&info.presentationTimeUs>=target;
    if(render){need42(info.presentationTimeUs-target<=150000);need42(AMediaCodec_releaseOutputBufferAtTime(codec,out,info.presentationTimeUs*1000)==AMEDIA_OK);acquire(info.presentationTimeUs);break;}
    need42(AMediaCodec_releaseOutputBuffer(codec,out,false)==AMEDIA_OK);
   }
  }
  // End padding is allowed only within the same verified 150ms tolerance, never a wrong initial frame.
  need42(held&&std::llabs(pts-target)<=150000);AHardwareBuffer* buffer=nullptr;need42(AImage_getHardwareBuffer(held,&buffer)==AMEDIA_OK&&buffer);*actual=pts;return buffer;
 }
};
}
extern "C" __attribute__((visibility("default"))) void* avs_video_decoder_open_fix42(const char* path,int w,int h){if(!path||w<=0||h<=0)return nullptr;try{auto d=std::make_unique<Decoder42>();d->init(path,w,h);return d.release();}catch(...){return nullptr;}}
extern "C" AHardwareBuffer* avs_video_decoder_frame_fix42(void* p,int64_t target,int64_t* actual){if(!p||!actual)return nullptr;try{return static_cast<Decoder42*>(p)->read(target,actual);}catch(...){return nullptr;}}
extern "C" __attribute__((visibility("default"))) void avs_video_decoder_close_fix42(void* p){delete static_cast<Decoder42*>(p);}

// Fix46: interactive open seeks before starting the codec. The old export API stays unchanged.
extern "C" __attribute__((visibility("default"))) void* avs_video_decoder_open_at_fix46(const char* path,int w,int h,int64_t target){if(!path||w<=0||h<=0||target<0)return nullptr;try{auto d=std::make_unique<Decoder42>();d->init(path,w,h,target);return d.release();}catch(...){return nullptr;}}
extern "C" __attribute__((visibility("default"))) int avs_video_decoder_prepare_fix46(void* p,int64_t target,int64_t* actual){return avs_video_decoder_frame_fix42(p,target,actual)?0:-1;}
// Render thread MUST NOT call read() or mutate decoder state. Borrow only the already acquired image.
extern "C" AHardwareBuffer* avs_video_decoder_peek_fix46(void* p,int64_t target,int64_t* actual){if(!p||!actual)return nullptr;auto* d=static_cast<Decoder42*>(p);if(!d->held||d->lastTarget!=target||std::llabs(d->pts-target)>150000)return nullptr;AHardwareBuffer* b=nullptr;if(AImage_getHardwareBuffer(d->held,&b)!=AMEDIA_OK)return nullptr;*actual=d->pts;return b;}
