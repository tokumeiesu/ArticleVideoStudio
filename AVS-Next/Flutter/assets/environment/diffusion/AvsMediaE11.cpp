// Platform-neutral media writer and depth-grid mesh. Android builds use the same C ABI.
#include <cstdint>
#include <cstdio>
#include <cmath>
#include <cstring>
#include <fstream>
#include <vector>
#include <locale>
#include <algorithm>
#include <memory>
#include <zlib.h>
#if defined(_WIN32)
#define API extern "C" __declspec(dllexport)
#else
#define API extern "C" __attribute__((visibility("default")))
#endif
namespace avs11 {
static void le(std::ostream& s,uint32_t v,int n=4){for(int i=0;i<n;i++)s.put(char(v>>(8*i)));}
static void be(std::ostream& s,uint32_t v){for(int i=3;i>=0;i--)s.put(char(v>>(8*i)));}
static void tag(std::ostream& s,const char* t){s.write(t,4);}
static void chunk(std::ostream& s,const char* t,const std::vector<uint8_t>& data){be(s,(uint32_t)data.size());tag(s,t);if(!data.empty())s.write((const char*)data.data(),data.size());uLong crc=crc32(0,(const Bytef*)t,4);if(!data.empty())crc=crc32(crc,data.data(),data.size());be(s,(uint32_t)crc);}
bool png(const char* path,const uint8_t* rgb,int w,int h,int c){
 if(!path||!rgb||w<1||h<1||w>1024||h>1024||(c!=3&&c!=4))return false;
 std::vector<uint8_t> raw((size_t)(w*3+1)*h);for(int y=0;y<h;y++){auto* dest=raw.data()+(size_t)y*(w*3+1)+1;auto* src=rgb+(size_t)y*w*c;if(c==3)std::memcpy(dest,src,size_t(w)*3);else for(int x=0;x<w;x++)std::memcpy(dest+x*3,src+x*4,3);}
 uLongf n=compressBound(raw.size());std::vector<uint8_t> out(n);if(compress2(out.data(),&n,raw.data(),raw.size(),6)!=Z_OK)return false;out.resize(n);
 std::ofstream f(path,std::ios::binary);if(!f)return false;f.write("\x89PNG\r\n\x1a\n",8);std::vector<uint8_t> ih(13);for(int i=0;i<4;i++){ih[i]=uint8_t(w>>(24-8*i));ih[i+4]=uint8_t(h>>(24-8*i));}ih[8]=8;ih[9]=2;chunk(f,"IHDR",ih);chunk(f,"IDAT",out);chunk(f,"IEND",{});f.close();return bool(f);
}
// Uncompressed AVI with idx1, BGR bottom-up 24-bit frames, constant frame rate.
// This deliberately does not claim Android MediaCodec playback support.
bool avi(const char* path,const uint8_t* const* frames,int count,int w,int h,int c,int fps){
 if(!path||!frames||count<1||count>33||w<1||h<1||w>512||h>512||(c!=3&&c!=4)||fps<1||fps>30)return false;
 const uint32_t stride=(w*3+3)&~3, bytes=stride*h;for(int i=0;i<count;i++)if(!frames[i])return false;
 std::ofstream f(path,std::ios::binary);if(!f)return false;
 auto four=[&](const char*t){tag(f,t);};auto u=[&](uint32_t v){le(f,v);};auto shortv=[&](uint32_t v){le(f,v,2);};
 auto begin=[&](const char*t){four(t);auto p=f.tellp();u(0);return p;};auto end=[&](std::streampos p){auto e=f.tellp();f.seekp(p);u((uint32_t)(e-p-std::streamoff(4)));f.seekp(e);};
 auto riff=begin("RIFF");four("AVI ");auto hdrl=begin("LIST");four("hdrl");four("avih");u(56);u(1000000/fps);u(bytes*fps);u(0);u(0x10);u(count);u(0);u(1);u(bytes);u(w);u(h);for(int i=0;i<4;i++)u(0);
 auto strl=begin("LIST");four("strl");four("strh");u(56);four("vids");four("DIB ");u(0);shortv(0);shortv(0);u(0);u(1);u(fps);u(0);u(count);u(bytes);u(0xffffffff);u(0);shortv(0);shortv(0);shortv(w);shortv(h);
 four("strf");u(40);u(40);u(w);u(h);shortv(1);shortv(24);u(0);u(bytes);for(int i=0;i<4;i++)u(0);end(strl);end(hdrl);
 auto movi=begin("LIST");auto base=f.tellp();four("movi");std::vector<uint32_t> offsets;std::vector<uint8_t> frameBytes(bytes);
 for(int i=0;i<count;i++){offsets.push_back((uint32_t)(f.tellp()-base));four("00db");u(bytes);for(int y=h-1;y>=0;y--){auto* row=frameBytes.data()+size_t(h-1-y)*stride;for(int x=0;x<w;x++){auto p=frames[i]+((size_t)y*w+x)*c;row[x*3]=p[2];row[x*3+1]=p[1];row[x*3+2]=p[0];}}f.write((const char*)frameBytes.data(),frameBytes.size());if(!f)return false;}
 end(movi);four("idx1");u(count*16);for(auto off:offsets){four("00db");u(0x10);u(off);u(bytes);}end(riff);f.close();return bool(f);
}
}
API int avs_media_e11_abi(){return 11001;}
API int avs_depth_e11(const float* depth,int count,int w,int h,float scale,const char* path){
 try{if(!depth||!path||w<2||h<2||w>256||h>256||count!=w*h||!std::isfinite(scale)||scale<=0||scale>10)return -1;
 for(int i=0;i<count;i++)if(!std::isfinite(depth[i])||depth[i]<0||depth[i]>1)return -2;
 std::ofstream f(path);f.imbue(std::locale::classic());if(!f)return -3;f<<"# AVS depth-grid surface; not a full reconstructed 3D object\n";
 const float denom=float(std::max(w-1,h-1));for(int y=0;y<h;y++)for(int x=0;x<w;x++)f<<"v "<<(x-(w-1)*.5f)/denom<<' '<<((h-1)*.5f-y)/denom<<' '<<depth[y*w+x]*scale<<'\n';
 for(int y=0;y<h-1;y++)for(int x=0;x<w-1;x++){int a=y*w+x+1,b=a+1,c=a+w,d=c+1;f<<"f "<<a<<' '<<c<<' '<<b<<'\n'<<"f "<<b<<' '<<c<<' '<<d<<'\n';}f.close();return f?0:-3;}catch(...){return -4;}
}

// Portable reader for the exact AVS-generated DIB AVI subset; no general AVI decoder.
// Query with frame=-1; otherwise return planar BT.601 limited-range I420.
// Validated reader owns one open file and one reusable frame buffer. The caller
// serializes reads and keeps the source immutable until close (as in encoder jobs).
struct AviReader421 {
 std::ifstream f; int w=0,h=0,stride=0,bytes=0,count=0; std::vector<uint8_t> bgr;
 int open(const char* path,int width,int height,int fps){
  w=width;h=height;
  if(!path||w<2||h<2||w>512||h>512||(w&1)||(h&1)||fps<1||fps>30)return -1;
  f.open(path,std::ios::binary|std::ios::ate);if(!f)return -2;auto len=f.tellg();if(len<224||len>64*1024*1024)return -2;f.seekg(0);
  std::vector<uint8_t> head(224);if(!f.read((char*)head.data(),head.size()))return -2;
  auto u=[&](size_t i){return uint32_t(head[i])|(uint32_t(head[i+1])<<8)|(uint32_t(head[i+2])<<16)|(uint32_t(head[i+3])<<24);};
  auto t=[&](size_t i,const char* s){return std::memcmp(head.data()+i,s,4)==0;};
  stride=(w*3+3)&~3;bytes=stride*h;
  // Layout emitted by avi(): RIFF, hdrl(avih,strl(strh,strf)), movi, idx1.
  if(!t(0,"RIFF")||u(4)!=uint64_t(len)-8||!t(8,"AVI ")||!t(12,"LIST")||u(16)!=192||!t(20,"hdrl")||!t(24,"avih")||u(28)!=56||u(32)!=1000000u/fps||u(56)!=1||u(64)!=uint32_t(w)||u(68)!=uint32_t(h)||!t(88,"LIST")||u(92)!=116||!t(96,"strl")||!t(100,"strh")||u(104)!=56||!t(108,"vids")||!t(112,"DIB ")||u(128)!=1||u(132)!=uint32_t(fps)||!t(164,"strf")||u(168)!=40||u(172)!=40||u(176)!=uint32_t(w)||u(180)!=uint32_t(h)||u(184)!=0x00180001||u(188)!=0||u(192)!=uint32_t(bytes)||!t(212,"LIST")||!t(220,"movi"))return -3;
  count=int(u(48));if(count<2||count>33||u(140)!=uint32_t(count)||u(216)!=uint32_t(4+count*(8+bytes)))return -3;
  auto read32=[&](){uint8_t b[4];if(!f.read((char*)b,4))throw 1;return uint32_t(b[0])|(uint32_t(b[1])<<8)|(uint32_t(b[2])<<16)|(uint32_t(b[3])<<24);};
  auto checktag=[&](const char* s){char b[4];return bool(f.read(b,4))&&std::memcmp(b,s,4)==0;};
  for(int i=0;i<count;i++){f.seekg(224+int64_t(i)*(8+bytes));if(!checktag("00db")||read32()!=uint32_t(bytes))return -4;}
  f.seekg(224+int64_t(count)*(8+bytes));if(!checktag("idx1")||read32()!=uint32_t(count*16)||uint64_t(len)!=uint64_t(232+int64_t(count)*(8+bytes+16)))return -4;
  for(int i=0;i<count;i++)if(!checktag("00db")||read32()!=0x10||read32()!=uint32_t(4+i*(8+bytes))||read32()!=uint32_t(bytes))return -4;
  bgr.resize(bytes);return count;
 }
 int read(int frame,uint8_t* yplane,size_t ys,uint8_t* uplane,uint8_t* vplane,size_t cs,bool nv12){
  if(frame<0||frame>=count||!yplane||!uplane||(!nv12&&!vplane)||ys<size_t(w)||cs<size_t(nv12?w:w/2)||ys>1048576||cs>1048576)return -1;
  // Verify the target chunk again. A failed read never writes output planes.
  f.clear();f.seekg(224+int64_t(frame)*(8+bytes));uint8_t head[8];
  if(!f.read((char*)head,8)||std::memcmp(head,"00db",4)!=0||(uint32_t(head[4])|(uint32_t(head[5])<<8)|(uint32_t(head[6])<<16)|(uint32_t(head[7])<<24))!=uint32_t(bytes)||!f.read((char*)bgr.data(),bytes))return -4;
  auto clamp=[](double x){return uint8_t(std::clamp(int(std::lround(x)),0,255));};
  for(int y=0;y<h;y+=2)for(int x=0;x<w;x+=2){double su=0,sv=0;for(int dy=0;dy<2;dy++)for(int dx=0;dx<2;dx++){const auto* p=bgr.data()+(h-1-y-dy)*stride+(x+dx)*3;double b=p[0],g=p[1],r=p[2];yplane[(y+dy)*ys+x+dx]=clamp(16+.256788*r+.504129*g+.097906*b);su+=128-.148223*r-.290993*g+.439216*b;sv+=128+.439216*r-.367788*g-.071427*b;}size_t pos=(y/2)*cs+(nv12?x:x/2);uplane[pos]=clamp(su/4);if(nv12)uplane[pos+1]=clamp(sv/4);else vplane[pos]=clamp(sv/4);}
  return count;
 }
};
API void* avs_avi_open421(const char* path,int w,int h,int fps,int* count){
 if(!count)return nullptr;*count=0;try{auto reader=std::make_unique<AviReader421>();int n=reader->open(path,w,h,fps);if(n<0)return nullptr;*count=n;return reader.release();}catch(...){return nullptr;}
}
API void avs_avi_close421(void* handle){delete static_cast<AviReader421*>(handle);}
API int avs_avi_nv12_read421(void* handle,int frame,uint8_t* y,size_t ys,size_t yc,uint8_t* uv,size_t us,size_t uc){
 if(!handle)return -1;auto& r=*static_cast<AviReader421*>(handle);int w=r.w,h=r.h;
 if(frame<0||!y||!uv||ys<size_t(w)||us<size_t(w)||ys>1048576||us>1048576||yc<ys*size_t(h-1)+w||uc<us*size_t(h/2-1)+w)return -1;
 try{return r.read(frame,y,ys,uv,nullptr,us,true);}catch(...){return -5;}
}
API int avs_avi_i420_read421(void* handle,int frame,uint8_t* out,int capacity){
 if(!handle||!out)return -1;auto& r=*static_cast<AviReader421*>(handle);int pixels=r.w*r.h;
 if(capacity!=pixels*3/2)return -1;try{return r.read(frame,out,r.w,out+pixels,out+pixels+pixels/4,r.w/2,false);}catch(...){return -5;}
}
// Legacy entry points remain available to Android and existing clients.
API int avs_avi_i420_e11d2(const char* path,int w,int h,int fps,int frame,uint8_t* out,int capacity){
 try{if(frame< -1)return -1;AviReader421 r;int n=r.open(path,w,h,fps);if(n<0||frame==-1)return n;if(!out||capacity!=w*h*3/2)return -1;int pixels=w*h;return r.read(frame,out,w,out+pixels,out+pixels+pixels/4,w/2,false);}catch(...){return -5;}
}
API int avs_avi_nv12_420(const char* path,int w,int h,int fps,int frame,uint8_t* y,size_t ys,size_t yc,uint8_t* uv,size_t us,size_t uc){
 int n;std::unique_ptr<void,decltype(&avs_avi_close421)> handle(avs_avi_open421(path,w,h,fps,&n),avs_avi_close421);return avs_avi_nv12_read421(handle.get(),frame,y,ys,yc,uv,us,uc);
}

// Depth Anything V2 float32 NCHW ImageNet normalization; input is decoded ARGB.
API int avs_depth_input_e11e(const int32_t* argb,int count,float* out,int capacity){
 constexpr int n=518*518;
 if(!argb||!out||count!=n||capacity!=3*n)return -1;
 constexpr float mean[3]={.485f,.456f,.406f},sd[3]={.229f,.224f,.225f};
 for(int c=0;c<3;c++)for(int i=0;i<n;i++){
  uint32_t p=uint32_t(argb[i]);float value=float((p>>(16-8*c))&255)/255.f;
  out[c*n+i]=(value-mean[c])/sd[c];
 }
 return 0;
}
// Resample relative inverse-depth to a bounded grid; larger inverse depth is nearer.
// Output is a relief surface, not a metric or watertight reconstruction.
API int avs_depth_relief_e11e(const float* depth,int count,int sw,int sh,int w,int h,float scale,const char* path){
 try{
  if(!depth||!path||sw<2||sh<2||sw>1024||sh>1024||count!=sw*sh||w<2||h<2||w>256||h>256)return -1;
  float lo=depth[0],hi=lo;for(int i=0;i<count;i++){if(!std::isfinite(depth[i]))return -2;lo=std::min(lo,depth[i]);hi=std::max(hi,depth[i]);}
  double range=double(hi)-lo;if(range<=1e-8)return -2;
  std::vector<float> grid(size_t(w)*h);
  for(int y=0;y<h;y++)for(int x=0;x<w;x++){
   double u=double(x)*(sw-1)/(w-1),v=double(y)*(sh-1)/(h-1);int a=int(u),b=int(v),c=std::min(a+1,sw-1),d=std::min(b+1,sh-1);
   double tx=u-a,ty=v-b;double z=(1-ty)*((1-tx)*depth[b*sw+a]+tx*depth[b*sw+c])+ty*((1-tx)*depth[d*sw+a]+tx*depth[d*sw+c]);
   grid[y*w+x]=float(std::clamp((z-lo)/range,0.,1.));
  }
  return avs_depth_e11(grid.data(),int(grid.size()),w,h,scale,path);
 }catch(...){return -4;}
}

#include "AvsVolumeMeshE11e2.h"
API int avs_volume_sdf_e11e2(const float* values,int count,int n,float scale,const char* path){
 try{return avsvolume::extract(values,count,n,scale,path)?0:-1;}catch(...){return -2;}
}

// TripoSR's activated density is inside-positive; extract the negated level set.
API int avs_triposr_density_e11e2b(const float* density,int count,int n,float scale,const char* path){
 try{if(!density||(n!=32&&n!=48&&n!=64)||count!=n*n*n)return -1;std::vector<float> field(count);for(int i=0;i<count;i++){if(!std::isfinite(density[i])||density[i]<0)return -1;field[i]=25.f-density[i];}return avsvolume::extract(field.data(),count,n,scale,path,true)?0:-1;}catch(...){return -2;}
}

#include "AvsTexturedMeshE11e3.h"
API int avs_textured_glb_e11e3(const char* obj,const float* rgb,int count,const char* output){
 try{return avstexture::write(obj,rgb,count,output)?0:-1;}catch(...){return -2;}
}

#include "AvsForegroundE11e4.h"
API int avs_foreground_input_e11e4(const uint32_t* p,int count,int w,int h,float* out,int capacity){try{return avsforeground::input(p,count,w,h,out,capacity)?0:-1;}catch(...){return -2;}}
API int avs_foreground_frame_e11e4(const uint32_t* p,int count,int w,int h,const float* mask,int maskCount,uint32_t* out,int capacity){try{return avsforeground::frame(p,count,w,h,mask,maskCount,out,capacity)?0:-1;}catch(...){return -2;}}
