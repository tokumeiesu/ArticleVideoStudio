#import "AvsAac367.h"
#import "AvsAac367Packet.h"
#import <AudioToolbox/AudioToolbox.h>
// Temporary input starvation is not EOS. AudioConverter propagates this
// application-defined status; zero packets + noErr is reserved for real EOS.
static const OSStatus noInput367=0x6176734e;
typedef struct {const uint8_t *bytes;uint32_t total,cursor;BOOL eos;} Input367;
static OSStatus feed367(AudioConverterRef converter,UInt32 *count,AudioBufferList *io,AudioStreamPacketDescription **desc,void *context){
 (void)converter;Input367 *in=context;uint32_t start=in->cursor;
 uint32_t n=avs367_pcm_take(in->total,&in->cursor,*count);*count=n;
 io->mNumberBuffers=1;io->mBuffers[0].mNumberChannels=2;io->mBuffers[0].mDataByteSize=n*8;
 io->mBuffers[0].mData=n?(void*)(in->bytes+(size_t)start*8):NULL;if(desc)*desc=NULL;
 return n||in->eos?noErr:noInput367;
}
@interface AvsAac367 () {
 AudioConverterRef _converter;CMAudioFormatDescriptionRef _format;
 NSMutableData *_out;NSData *_heldInput;uint32_t _leading;
 int64_t _packets,_frames;BOOL _done,_failed;
}
@end
@implementation AvsAac367
- (instancetype)init{
 if(!(self=[super init]))return nil;
 AudioStreamBasicDescription src={0},dst={0};
 src.mSampleRate=48000;src.mFormatID=kAudioFormatLinearPCM;src.mFormatFlags=kAudioFormatFlagIsFloat|kAudioFormatFlagIsPacked;src.mBytesPerPacket=8;src.mFramesPerPacket=1;src.mBytesPerFrame=8;src.mChannelsPerFrame=2;src.mBitsPerChannel=32;
 dst.mSampleRate=48000;dst.mFormatID=kAudioFormatMPEG4AAC;dst.mFormatFlags=kMPEG4Object_AAC_LC;dst.mChannelsPerFrame=2;
 UInt32 size=sizeof(dst);if(AudioFormatGetProperty(kAudioFormatProperty_FormatInfo,0,NULL,&size,&dst)||AudioConverterNew(&src,&dst,&_converter))return nil;
 UInt32 bitrate=192000;if(AudioConverterSetProperty(_converter,kAudioConverterEncodeBitRate,sizeof(bitrate),&bitrate))return nil;
 size=sizeof(dst);if(AudioConverterGetProperty(_converter,kAudioConverterCurrentOutputStreamDescription,&size,&dst)||dst.mFormatID!=kAudioFormatMPEG4AAC||dst.mSampleRate!=48000||dst.mChannelsPerFrame!=2||dst.mFramesPerPacket!=1024)return nil;
 AudioConverterPrimeInfo prime={0};size=sizeof(prime);if(AudioConverterGetProperty(_converter,kAudioConverterPrimeInfo,&size,&prime)||prime.leadingFrames>48000)return nil;_leading=prime.leadingFrames;
 UInt32 max=0;size=sizeof(max);if(AudioConverterGetProperty(_converter,kAudioConverterPropertyMaximumOutputPacketSize,&size,&max)||!max||max>65536)return nil;
 _out=[NSMutableData dataWithLength:max];
 // Require the actual converter cookie before creating the passthrough track.
 // If an OS/encoder cannot provide it until later, the direct mode fails closed.
 size=0;if(AudioConverterGetPropertyInfo(_converter,kAudioConverterCompressionMagicCookie,&size,NULL)||!size||size>65536)return nil;
 NSMutableData *cookie=[NSMutableData dataWithLength:size];
 if(AudioConverterGetProperty(_converter,kAudioConverterCompressionMagicCookie,&size,cookie.mutableBytes)||!size||size>cookie.length||CMAudioFormatDescriptionCreate(kCFAllocatorDefault,&dst,0,NULL,size,cookie.bytes,NULL,&_format))return nil;
 return self;
}
- (CMAudioFormatDescriptionRef)format{return _format;}
- (NSArray *)convert:(const uint8_t *)pcm size:(size_t)n eos:(BOOL)eos{
 if(!_converter||_failed||_done||(!eos&&(!pcm||!n||n%8||n>48000*8))||(eos&&n))return nil;
 // Keep the previous input alive until this invocation returns, including
 // across callback boundaries; converter-owned pointers never refer to Dart.
 __attribute__((objc_precise_lifetime)) NSData *previous=_heldInput;_heldInput=n?[NSData dataWithBytes:pcm length:n]:nil;
 Input367 in={_heldInput.bytes,(uint32_t)(n/8),0,eos};NSMutableArray *result=[NSMutableArray array];
 BOOL stopped=NO;
 for(unsigned iteration=0;iteration<128;iteration++){
  uint32_t before=in.cursor;UInt32 count=1;AudioStreamPacketDescription pd={0};
  AudioBufferList output={0};output.mNumberBuffers=1;output.mBuffers[0].mNumberChannels=2;output.mBuffers[0].mDataByteSize=(UInt32)_out.length;output.mBuffers[0].mData=_out.mutableBytes;
  OSStatus status=AudioConverterFillComplexBuffer(_converter,feed367,&in,&count,&output,&pd);
  if((status&&status!=noInput367)||count>1||output.mBuffers[0].mDataByteSize>_out.length)break;
  if(count){
   uint32_t written=output.mBuffers[0].mDataByteSize;int64_t pts=0;
   if(!avs367_packet_valid(pd.mStartOffset,pd.mDataByteSize,written,pd.mVariableFramesInPacket)||!avs367_packet_pts(_packets,_leading,&pts))break;
   CMBlockBufferRef block=NULL;CMSampleBufferRef sample=NULL;
   OSStatus err=CMBlockBufferCreateWithMemoryBlock(kCFAllocatorDefault,NULL,pd.mDataByteSize,kCFAllocatorDefault,NULL,0,pd.mDataByteSize,kCMBlockBufferAssureMemoryNowFlag,&block);
   if(!err)err=CMBlockBufferReplaceDataBytes((const uint8_t*)_out.bytes+pd.mStartOffset,block,0,pd.mDataByteSize);
   pd.mStartOffset=0;
   if(!err)err=CMAudioSampleBufferCreateReadyWithPacketDescriptions(kCFAllocatorDefault,block,_format,1,CMTimeMake(pts,48000),&pd,&sample);
   if(block)CFRelease(block);
   if(err||!sample){if(sample)CFRelease(sample);break;}
   [result addObject:CFBridgingRelease(sample)];_packets++;
  }
  if((!eos&&status==noInput367)||(eos&&!status&&!count)) {stopped=in.cursor==in.total;break;}
  if(!count&&in.cursor==before)break;
 }
 // Keep previous alive until all callback invocations have returned.
 (void)previous.length;
 if(!stopped){_failed=YES;return nil;}
 _frames+=in.total;
 if(eos){int64_t end=0;if(!avs367_packet_pts(_packets,_leading,&end)||end<_frames){_failed=YES;return nil;}_done=YES;}
 return result;
}
- (NSArray *)encode:(const uint8_t *)pcm size:(size_t)n{return [self convert:pcm size:n eos:NO];}
- (NSArray *)finish{return [self convert:NULL size:0 eos:YES];}
- (void)close{if(_converter){AudioConverterDispose(_converter);_converter=NULL;}if(_format){CFRelease(_format);_format=NULL;}_heldInput=nil;_done=YES;}
- (void)dealloc{[self close];}
@end
