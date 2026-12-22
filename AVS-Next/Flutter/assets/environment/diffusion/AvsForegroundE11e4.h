#pragma once
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <vector>
// OS-neutral U2Netp preparation and alpha-aware TripoSR framing.
namespace avsforeground {
constexpr int MaskSize=320, ImageSize=512;
inline bool dimensions(int w,int h,int count){return w>=2&&h>=2&&w<=2048&&h<=2048&&count==w*h;}
inline float sample(const float* p,int w,int h,double x,double y){
 x=std::clamp(x,0.,double(w-1));y=std::clamp(y,0.,double(h-1));int a=int(x),b=int(y),c=std::min(a+1,w-1),d=std::min(b+1,h-1);double u=x-a,v=y-b;
 return float((1-v)*((1-u)*p[b*w+a]+u*p[b*w+c])+v*((1-u)*p[d*w+a]+u*p[d*w+c]));
}
inline bool input(const uint32_t* pixels,int count,int w,int h,float* result,int capacity){
 constexpr int n=MaskSize*MaskSize;if(!pixels||!result||!dimensions(w,h,count)||capacity!=3*n)return false;
 std::vector<float> plane(count);float maximum=0;const float mean[]={.485f,.456f,.406f},sd[]={.229f,.224f,.225f};
 for(int c=0;c<3;c++){for(int i=0;i<count;i++)plane[i]=float((pixels[i]>>(16-8*c))&255);
 for(int y=0;y<MaskSize;y++)for(int x=0;x<MaskSize;x++){float v=sample(plane.data(),w,h,(x+.5)*w/MaskSize-.5,(y+.5)*h/MaskSize-.5);result[c*n+y*MaskSize+x]=v;maximum=std::max(maximum,v);}}
 if(maximum<=0)maximum=1;for(int c=0;c<3;c++)for(int i=0;i<n;i++)result[c*n+i]=(result[c*n+i]/maximum-mean[c])/sd[c];return true;
}
inline bool frame(const uint32_t* pixels,int count,int w,int h,const float* mask,int maskCount,uint32_t* result,int capacity){
 constexpr int n=ImageSize*ImageSize,m=MaskSize*MaskSize;if(!pixels||!result||!dimensions(w,h,count)||capacity!=n||((mask==nullptr)!=(maskCount==0))||(mask&&maskCount!=m))return false;
 std::vector<float> normalized;if(mask){float lo=1,hi=0;for(int i=0;i<m;i++){if(!std::isfinite(mask[i])||mask[i]<0||mask[i]>1)return false;lo=std::min(lo,mask[i]);hi=std::max(hi,mask[i]);}if(hi-lo<1e-5f)return false;normalized.resize(m);for(int i=0;i<m;i++)normalized[i]=(mask[i]-lo)/(hi-lo);}
 std::vector<float> alpha(count);int l=w,t=h,r=-1,b=-1,foreground=0;
 for(int y=0;y<h;y++)for(int x=0;x<w;x++){int i=y*w+x;float a=(pixels[i]>>24)/255.f;if(mask)a*=sample(normalized.data(),MaskSize,MaskSize,(x+.5)*MaskSize/w-.5,(y+.5)*MaskSize/h-.5);alpha[i]=a;if(a>=.5f){l=std::min(l,x);r=std::max(r,x);t=std::min(t,y);b=std::max(b,y);foreground++;}}
 if(foreground<4||r-l<1||b-t<1)return false;
 // Small margin for antialiasing, clamped to the source; 85% subject framing.
 l=std::max(0,l-1);t=std::max(0,t-1);r=std::min(w-1,r+1);b=std::min(h-1,b+1);int cw=r-l+1,ch=b-t+1;
 int ow=std::max(1,int(std::lround(ImageSize*.85*cw/std::max(cw,ch)))),oh=std::max(1,int(std::lround(ImageSize*.85*ch/std::max(cw,ch))));int ox=(ImageSize-ow)/2,oy=(ImageSize-oh)/2;
 std::fill(result,result+n,0xff808080u);std::vector<float> plane(count);for(int c=0;c<3;c++){int shift=16-8*c;for(int i=0;i<count;i++)plane[i]=((pixels[i]>>shift)&255)*alpha[i]+128*(1-alpha[i]);
 for(int y=0;y<oh;y++)for(int x=0;x<ow;x++){double sx=std::clamp(l+(x+.5)*cw/ow-.5,double(l),double(r)),sy=std::clamp(t+(y+.5)*ch/oh-.5,double(t),double(b));uint32_t v=uint32_t(std::clamp(std::lround(sample(plane.data(),w,h,sx,sy)),0L,255L));auto& p=result[(oy+y)*ImageSize+ox+x];p=(p&~(255u<<shift))|(v<<shift);}}
 return true;
}
}
