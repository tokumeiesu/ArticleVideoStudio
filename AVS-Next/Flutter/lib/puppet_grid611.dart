import 'core.dart';
import 'puppet_document.dart';
import 'puppet_topology610.dart';

/// Build a regular mesh from a single rectangular image Part. GridDeformer
/// nodes are separate nijilive runtime objects and are not synthesized here.
class PuppetGrid611 {
  static bool allowed(PuppetDocument doc,int part){
    if(!PuppetTopology610.allowed(doc,part))return false;
    final p=doc.parts[part],v=p.vertices,uv=puppetNumbers(p.mesh!['uvs']);
    if(v.length!=8||p.indices.length!=6)return false;
    // Only standard rectangle topology and UV correspondence. No arbitrary
    // mesh replacement, mirrored UV or texture atlas coordinate assumptions.
    if(v[0]>=v[4]||v[1]>=v[3]||v[0]!=v[2]||v[4]!=v[6]||v[1]!=v[5]||v[3]!=v[7])return false;
    const expected=[0,0,0,1,1,0,1,1];for(var i=0;i<8;i++){if(uv[i]!=expected[i])return false;}
    final idx=p.indices;return idx.join(',')=='0,1,2,2,1,3';
  }
  static PuppetDocument create(PuppetDocument doc,int part,int cols,int rows){
    if(!allowed(doc,part)||cols<2||rows<2||cols>32||rows>32)throw const FormatException('未リグの矩形Part・2～32分割のみ対応');
    final v=doc.parts[part].vertices,xy=<double>[],uv=<double>[],indices=<int>[];
    for(var x=0;x<=cols;x++){for(var y=0;y<=rows;y++){final u=x/cols,t=y/rows;xy.addAll([v[0]+(v[4]-v[0])*u,v[1]+(v[3]-v[1])*t]);uv.addAll([u,t]);}}
    for(var x=0;x<cols;x++){for(var y=0;y<rows;y++){final a=x*(rows+1)+y,b=a+1,c=a+rows+1,d=c+1;indices.addAll([a,b,c,c,b,d]);}}
    return doc.changed(part,(r){final m=r['mesh'] as Json;m['verts']=xy;m['uvs']=uv;m['indices']=indices;});
  }
}
