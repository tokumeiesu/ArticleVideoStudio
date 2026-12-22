#pragma once
// Shared, OS-neutral signed-distance field extraction. x fastest, then y,z.
#include <algorithm>
#include <cmath>
#include <fstream>
#include <locale>
#include <vector>
#include <utility>
#include <array>
#include <map>
#include <iomanip>
#include <stdexcept>
namespace avsvolume {
using P=std::array<double,3>; using F=std::array<int,3>;
inline P sub(P a,P b){return {a[0]-b[0],a[1]-b[1],a[2]-b[2]};}
inline P cross(P a,P b){return {a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]};}
inline double dot(P a,P b){return a[0]*b[0]+a[1]*b[1]+a[2]*b[2];}
inline bool extract(const float* values,int count,int n,float scale,const char* path,bool tripoAxes=false){
 if(!values||!path||n<4||n>(tripoAxes?64:32)||count!=n*n*n||!std::isfinite(scale)||scale<=0||scale>10)return false;
 double maxabs=0;bool inside=false;
 for(int z=0;z<n;z++)for(int y=0;y<n;y++)for(int x=0;x<n;x++){
  float v=values[(z*n+y)*n+x];if(!std::isfinite(v))return false;
  if((x==0||y==0||z==0||x==n-1||y==n-1||z==n-1)&&v<=0)return false;
  inside|=v<0;maxabs=std::max(maxabs,std::abs(double(v)));
 }
 if(!inside||maxabs==0)return false;
 // Avoid coincident vertices at exact iso samples; use a deterministic exterior bias.
 const double eps=maxabs*1e-6;std::vector<double> field(count);
 for(int i=0;i<count;i++)field[i]=values[i]<0?std::min(double(values[i]),-eps):std::max(double(values[i]),eps);
 auto point=[&](int i)->P{return {scale*(double(i%n)/(n-1)-.5),scale*(double((i/n)%n)/(n-1)-.5),scale*(double(i/(n*n))/(n-1)-.5)};};
 std::vector<P> vertices;std::vector<F> faces;std::map<std::pair<int,int>,int> ids;
 auto edge=[&](int a,int b){if(a>b)std::swap(a,b);auto key=std::make_pair(a,b);auto it=ids.find(key);if(it!=ids.end())return it->second;
  if(vertices.size()>=65536)throw std::runtime_error("vertex limit");P p=point(a),q=point(b);double t=field[a]/(field[a]-field[b]);for(int k=0;k<3;k++)p[k]+=(q[k]-p[k])*t;
  int id=int(vertices.size());vertices.push_back(p);ids.emplace(key,id);return id;};
 auto face=[&](int a,int b,int c,P outward){if(faces.size()>=130050)throw std::runtime_error("face limit");auto normal=cross(sub(vertices[b],vertices[a]),sub(vertices[c],vertices[a]));double d=dot(normal,outward);if(!std::isfinite(d)||d==0)throw std::runtime_error("degenerate face");if(d<0)std::swap(b,c);faces.push_back({a,b,c});};
 // Fixed Freudenthal decomposition; shared cube faces use identical diagonals.
 constexpr int tets[6][4]={{0,1,3,7},{0,1,5,7},{0,2,3,7},{0,2,6,7},{0,4,5,7},{0,4,6,7}};
 for(int z=0;z<n-1;z++)for(int y=0;y<n-1;y++)for(int x=0;x<n-1;x++){
  int corners[8];for(int i=0;i<8;i++)corners[i]=((z+(i>>2))*n+y+((i>>1)&1))*n+x+(i&1);
  for(auto& tet:tets){int in[4],out[4],ni=0,no=0;P ic{},oc{};for(int k:tet){int j=corners[k];if(field[j]<0)in[ni++]=j;else out[no++]=j;}if(!ni||!no)continue;
   for(int i=0;i<ni;i++){auto p=point(in[i]);for(int k=0;k<3;k++)ic[k]+=p[k]/ni;}for(int i=0;i<no;i++){auto p=point(out[i]);for(int k=0;k<3;k++)oc[k]+=p[k]/no;}auto dir=sub(oc,ic);
   if(ni==1)face(edge(in[0],out[0]),edge(in[0],out[1]),edge(in[0],out[2]),dir);
   else if(no==1)face(edge(in[0],out[0]),edge(in[1],out[0]),edge(in[2],out[0]),dir);
   else{int a=edge(in[0],out[0]),b=edge(in[0],out[1]),c=edge(in[1],out[1]),d=edge(in[1],out[0]);face(a,b,c,dir);face(a,c,d,dir);}
  }
 }
 if(vertices.size()<4||faces.size()<4)return false;
 // Every undirected edge must appear twice, in opposite directions.
 std::map<std::pair<int,int>,std::pair<int,int>> incidence;
 for(auto f:faces)for(int k=0;k<3;k++){int a=f[k],b=f[(k+1)%3];auto& e=incidence[std::minmax(a,b)];e.first++;e.second+=a<b?1:-1;}
 for(auto& e:incidence)if(e.second.first!=2||e.second.second!=0)return false;
 std::ofstream s(path);if(!s)return false;s.imbue(std::locale::classic());s<<std::setprecision(17)<<"# AVS SDF isosurface\n";
 for(auto v:vertices){if(tripoAxes)v={-v[1],v[2],-v[0]};s<<"v "<<v[0]<<' '<<v[1]<<' '<<v[2]<<'\n';}for(auto f:faces)s<<"f "<<f[0]+1<<' '<<f[1]+1<<' '<<f[2]+1<<'\n';s.close();return bool(s);
}
}
