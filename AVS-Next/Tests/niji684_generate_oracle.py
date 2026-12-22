"""Regenerate oracle fixture from the supplied nijiexpose source ZIP (requires g++)."""
from pathlib import Path
import random, subprocess,json, sys, zipfile, tarfile, io, tempfile
ROOT=Path(__file__).resolve().parents[1]
archive=Path(sys.argv[1]) if len(sys.argv)>1 else Path("/mnt/data/nijiexpose-main.zip")
with zipfile.ZipFile(archive) as z:
    packed=z.read("nijiexpose-main/vendor/nicxlive.tar.gz")
with tarfile.open(fileobj=io.BytesIO(packed),mode="r:gz") as t:
    src=t.extractfile(next(m for m in t.getmembers() if m.name.endswith("/core/param/binding_impl.hpp"))).read().decode()
work=tempfile.TemporaryDirectory();tmp=Path(work.name)
fn=src.split('    void reInterpolate() override {',1)[1].split('    std::vector<std::vector<bool>>& getIsSet()',1)[0]
code='''#include <vector>
#include <cmath>
#include <algorithm>
#include <cstdint>
#include <iostream>
#include <iomanip>
using T=float;
struct Vec2u{uint32_t x,y;};
float lerpValue(float a,float b,float t){return a*(1.0f-t)+b*t;}
struct Parameter{std::vector<float> axes[2];size_t axisPointCount(int i){return axes[i].size();}float axisPointValue(int i,uint32_t j){return axes[i][j];}};
struct Binding{Parameter* parameter;std::vector<std::vector<float>> values;std::vector<std::vector<bool>> isSetFlags;void clear(){throw 1;}void reInterpolate(){'''+fn+'''};int main(){int n;std::cin>>n;while(n--){Parameter p;int nx,ny;std::cin>>nx>>ny;for(int i=0;i<2;i++){p.axes[i].resize(i?ny:nx);for(auto& a:p.axes[i])std::cin>>a;}Binding b{&p,std::vector<std::vector<float>>(nx,std::vector<float>(ny)),std::vector<std::vector<bool>>(nx,std::vector<bool>(ny))};for(int x=0;x<nx;x++)for(int y=0;y<ny;y++){int set;float v;std::cin>>set>>v;b.values[x][y]=v;b.isSetFlags[x][y]=set;}b.reInterpolate();for(auto& row:b.values)for(float v:row)std::cout<<std::setprecision(9)<<v<<" ";std::cout<<"\\n";}}'''
source=tmp/'oracle.cpp';exe=tmp/'oracle';source.write_text(code);subprocess.run(['g++','-std=c++17','-O2',str(source),'-o',str(exe)],check=True)
r=random.Random(684);cases=[];lines=[]
for i in range(128):
    nx=r.randint(1,7);ny=r.randint(1,7);xs=[v/16 for v in sorted(r.sample(range(17),nx))];ys=[v/16 for v in sorted(r.sample(range(17),ny))];a=[[r.randint(-32,32)/4 if r.random()<.35 else None for y in ys] for x in xs];a[0][0]=a[0][0] if a[0][0] is not None else 0.5
    cases.append(dict(x=xs,y=ys,authored=a));lines.append(' '.join(map(str,[nx,ny,*xs,*ys,*[q for row in a for v in row for q in (int(v is not None),v if v is not None else 0)]])))
output=subprocess.check_output([str(exe)],input=str(len(lines))+'\n'+'\n'.join(lines)+'\n',text=True,timeout=10)
for c,line in zip(cases,output.splitlines(),strict=True):
    nx,ny=len(c['x']),len(c['y']);vs=list(map(float,line.split()));assert len(vs)==nx*ny;c['expected']=[vs[x*ny:(x+1)*ny] for x in range(nx)]
    for x,row in enumerate(c['authored']):
        for y,v in enumerate(row):
            if v is not None:assert abs(v-c['expected'][x][y])<1e-6
(ROOT/'Flutter/test/niji684_oracle.json').write_text(json.dumps(cases,separators=(',',':'))+'\n');print('Compiled upstream oracle:',len(cases),'grids',sum(len(c['x'])*len(c['y']) for c in cases),'cells')
