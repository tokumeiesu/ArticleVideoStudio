#pragma once
// AVS bounded memory-only camera preview. RGB input is already flipped by upstream.
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdlib>
#include <vector>
namespace avs699 {
constexpr int maxWidth=320,maxHeight=240,maxBytes=maxWidth*maxHeight*4;
struct Image {
  int width=0,height=0;
  std::vector<uint8_t> rgba;
  bool capture(const uint8_t* src,int w,int h,int channels) {
    if(!src||w<1||h<1||w>8192||h>8192||(channels!=3&&channels!=4))return false;
    const double scale=std::min({1.0,double(maxWidth)/w,double(maxHeight)/h});
    width=std::max(1,int(w*scale));height=std::max(1,int(h*scale));
    rgba.resize(size_t(width)*height*4);
    for(int y=0;y<height;++y)for(int x=0;x<width;++x){
      const auto i=(size_t(y*h/height)*w+x*w/width)*channels,j=(size_t(y)*width+x)*4;
      std::copy_n(src+i,3,rgba.data()+j);rgba[j+3]=255;
    }
    return true;
  }
  void pixel(int x,int y,bool point=false){
    if(x<0||y<0||x>=width||y>=height)return;
    auto i=(size_t(y)*width+x)*4;rgba[i]=point?255:0;rgba[i+1]=point?0:255;rgba[i+2]=0;
  }
  // Reject coordinates outside the visible image instead of drawing an unbounded line.
  bool xy(float x,float y,int& ix,int& iy)const{
    if(!std::isfinite(x)||!std::isfinite(y)||x<0||x>1||y<0||y>1)return false;
    ix=int(std::lround(x*(width-1)));iy=int(std::lround(y*(height-1)));return true;
  }
  void line(float x,float y,float u,float v){
    int a,b,c,d;if(!xy(x,y,a,b)||!xy(u,v,c,d))return;
    int dx=std::abs(c-a),sx=a<c?1:-1,dy=-std::abs(d-b),sy=b<d?1:-1,e=dx+dy;
    for(;;){pixel(a,b);if(a==c&&b==d)break;int k=2*e;if(k>=dy){e+=dy;a+=sx;}if(k<=dx){e+=dx;b+=sy;}}
  }
  void dot(float x,float y){int a,b;if(xy(x,y,a,b))pixel(a,b,true);}
  // Single-consumer copy, no ownership crosses the ABI boundary.
  int take(uint8_t* dst,int capacity,int* w,int* h){
    if(rgba.empty())return 0;
    if(!dst||!w||!h||capacity<0||size_t(capacity)<rgba.size())return -1;
    std::copy(rgba.begin(),rgba.end(),dst);*w=width;*h=height;
    const int n=int(rgba.size());rgba.clear();return n;
  }
};
}
