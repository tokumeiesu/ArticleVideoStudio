#pragma once
// Portable AVS triangle-chart atlas. Samples at mesh vertices, not per-texel AI inference.
#include <array>
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <fstream>
#include <iomanip>
#include <locale>
#include <sstream>
#include <vector>
#include <limits>
#include <stdexcept>
#include <zlib.h>
namespace avstexture {
using P=std::array<float,3>;using F=std::array<int,3>;
inline void u32(std::vector<uint8_t>& b,uint32_t x){for(int i=0;i<4;i++)b.push_back(uint8_t(x>>(8*i)));}
inline void f32(std::vector<uint8_t>& b,float x){uint32_t n;static_assert(sizeof(float)==4);std::memcpy(&n,&x,4);u32(b,n);}
inline void be(std::vector<uint8_t>& b,uint32_t x){for(int i=3;i>=0;i--)b.push_back(uint8_t(x>>(8*i)));}
inline void pngchunk(std::vector<uint8_t>& b,const char* tag,const std::vector<uint8_t>& v){be(b,uint32_t(v.size()));auto start=b.size();b.insert(b.end(),tag,tag+4);b.insert(b.end(),v.begin(),v.end());be(b,uint32_t(crc32(0,b.data()+start,4+v.size())));}
inline std::vector<uint8_t> png(const std::vector<uint8_t>& rgb,int n){std::vector<uint8_t> raw(size_t(n)*(3*n+1));for(int y=0;y<n;y++)std::memcpy(raw.data()+size_t(y)*(3*n+1)+1,rgb.data()+size_t(y)*n*3,3*n);uLongf size=compressBound(raw.size());std::vector<uint8_t> packed(size);if(compress2(packed.data(),&size,raw.data(),raw.size(),6)!=Z_OK)throw std::runtime_error("PNG compression");packed.resize(size);std::vector<uint8_t> result={137,80,78,71,13,10,26,10},ih;be(ih,n);be(ih,n);ih.insert(ih.end(),{8,2,0,0,0});pngchunk(result,"IHDR",ih);pngchunk(result,"IDAT",packed);pngchunk(result,"IEND",{});return result;}
inline bool write(const char* obj,const float* rgb,int count,const char* output){
 if(!obj||!rgb||!output||count<12||count>65536*3||count%3)return false;
 for(int i=0;i<count;i++)if(!std::isfinite(rgb[i])||rgb[i]<0||rgb[i]>1)return false;
 std::ifstream in(obj);if(!in)return false;in.imbue(std::locale::classic());std::vector<P> v;std::vector<F> faces;std::string line;
 while(std::getline(in,line)){if(line.size()>256)return false;std::istringstream s(line);s.imbue(std::locale::classic());std::string type,extra;s>>type;if(type=="v"){P p;if(!faces.empty()||v.size()>=65536||!(s>>p[0]>>p[1]>>p[2])||(s>>extra))return false;for(float x:p)if(!std::isfinite(x)||std::abs(x)>10)return false;v.push_back(p);}else if(type=="f"){F f;if(faces.size()>=65536||!(s>>f[0]>>f[1]>>f[2])||(s>>extra))return false;for(int& i:f){if(i<1||i>int(v.size()))return false;--i;}if(f[0]==f[1]||f[1]==f[2]||f[0]==f[2])return false;faces.push_back(f);}else if(!type.empty()&&type[0]!='#')return false;}
 if(v.size()*3!=size_t(count)||faces.size()<4)return false;
 std::vector<P> normals(v.size(),P{});for(F f:faces){auto a=v[f[0]],b=v[f[1]],c=v[f[2]];P u={b[0]-a[0],b[1]-a[1],b[2]-a[2]},w={c[0]-a[0],c[1]-a[1],c[2]-a[2]},n={u[1]*w[2]-u[2]*w[1],u[2]*w[0]-u[0]*w[2],u[0]*w[1]-u[1]*w[0]};double len=std::hypot(n[0],n[1],n[2]);if(!std::isfinite(len)||len<=0)return false;for(int j:f)for(int k=0;k<3;k++)normals[j][k]+=n[k];}
 for(auto& n:normals){double len=std::hypot(n[0],n[1],n[2]);if(!std::isfinite(len)||len<=0)return false;for(float& x:n)x=float(x/len);}
 // Each triangle has its own chart, with duplicated seam vertices and dilated border.
 int tile=faces.size()<=16384?8:4,n=16;while(size_t(n/tile)*(n/tile)<faces.size())n*=2;if(n>1024)return false;int cols=n/tile;
 std::vector<uint8_t> tex(size_t(n)*n*3,128),positions,normalbytes,uv,indices;P lo=v[0],hi=v[0];
 for(size_t i=0;i<faces.size();i++){auto f=faces[i];int ox=int(i%cols)*tile,oy=int(i/cols)*tile;float a=1.5f,b=tile-1.5f,span=b-a;
  for(int y=0;y<tile;y++)for(int x=0;x<tile;x++){float u=std::clamp((x+.5f-a)/span,0.f,1.f),w=std::clamp((y+.5f-a)/span,0.f,1.f);if(u+w>1){float excess=(u+w-1)*.5f;u-=excess;w-=excess;}float t=1-u-w;for(int c=0;c<3;c++){float val=t*rgb[3*f[0]+c]+u*rgb[3*f[1]+c]+w*rgb[3*f[2]+c];tex[(size_t(oy+y)*n+ox+x)*3+c]=uint8_t(std::lround(std::clamp(val,0.f,1.f)*255));}}
  for(int j=0;j<3;j++){int k=f[j];for(int c=0;c<3;c++){f32(positions,v[k][c]);f32(normalbytes,normals[k][c]);lo[c]=std::min(lo[c],v[k][c]);hi[c]=std::max(hi[c],v[k][c]);}f32(uv,(ox+(j==1?b:a))/n);f32(uv,(oy+(j==2?b:a))/n);u32(indices,uint32_t(3*i+j));}
 }
 auto image=png(tex,n);std::vector<uint8_t> bin;std::array<size_t,5> offsets{},sizes{};const std::vector<uint8_t>* parts[]={&positions,&normalbytes,&uv,&indices,&image};for(int i=0;i<5;i++){offsets[i]=bin.size();sizes[i]=parts[i]->size();bin.insert(bin.end(),parts[i]->begin(),parts[i]->end());while(bin.size()%4)bin.push_back(0);}
 auto vc=3*faces.size();std::ostringstream js;js.imbue(std::locale::classic());js<<std::setprecision(std::numeric_limits<float>::max_digits10);
 js<<"{\"asset\":{\"version\":\"2.0\",\"generator\":\"AVS e11e3\"},\"scene\":0,\"scenes\":[{\"nodes\":[0]}],\"nodes\":[{\"mesh\":0}],\"meshes\":[{\"primitives\":[{\"attributes\":{\"POSITION\":0,\"NORMAL\":1,\"TEXCOORD_0\":2},\"indices\":3,\"material\":0}]}],\"buffers\":[{\"byteLength\":"<<bin.size()<<"}],\"bufferViews\":[";
 for(int i=0;i<5;i++){if(i)js<<',';js<<"{\"buffer\":0,\"byteOffset\":"<<offsets[i]<<",\"byteLength\":"<<sizes[i];if(i<4)js<<",\"target\":"<<(i==3?34963:34962);js<<'}';}
 js<<"],\"accessors\":[{\"bufferView\":0,\"componentType\":5126,\"count\":"<<vc<<",\"type\":\"VEC3\",\"min\":["<<lo[0]<<','<<lo[1]<<','<<lo[2]<<"],\"max\":["<<hi[0]<<','<<hi[1]<<','<<hi[2]<<"]},{\"bufferView\":1,\"componentType\":5126,\"count\":"<<vc<<",\"type\":\"VEC3\"},{\"bufferView\":2,\"componentType\":5126,\"count\":"<<vc<<",\"type\":\"VEC2\"},{\"bufferView\":3,\"componentType\":5125,\"count\":"<<vc<<",\"type\":\"SCALAR\"}],\"images\":[{\"bufferView\":4,\"mimeType\":\"image/png\"}],\"samplers\":[{\"magFilter\":9729,\"minFilter\":9729,\"wrapS\":33071,\"wrapT\":33071}],\"textures\":[{\"sampler\":0,\"source\":0}],\"materials\":[{\"pbrMetallicRoughness\":{\"baseColorTexture\":{\"index\":0},\"metallicFactor\":0,\"roughnessFactor\":1}}]}";
 std::string json=js.str();while(json.size()%4)json+=' ';std::vector<uint8_t> glb;u32(glb,0x46546c67);u32(glb,2);u32(glb,uint32_t(28+json.size()+bin.size()));u32(glb,uint32_t(json.size()));u32(glb,0x4e4f534a);glb.insert(glb.end(),json.begin(),json.end());u32(glb,uint32_t(bin.size()));u32(glb,0x004e4942);glb.insert(glb.end(),bin.begin(),bin.end());std::ofstream out(output,std::ios::binary);if(!out)return false;out.write(reinterpret_cast<const char*>(glb.data()),glb.size());out.close();return bool(out);
}
}
