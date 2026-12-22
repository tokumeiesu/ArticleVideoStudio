import 'core.dart';
import 'puppet_document.dart';
import 'puppet_keys609.dart';

/// Conservative subset of ngRefineWeldingMesh: insert unmatched fine boundary
/// samples lying on a coarse boundary edge. Preserve the old silhouette, UVs,
/// triangle winding and indices of all existing vertices. 687 also preserves
/// known mesh deformation keys by interpolating their vertex offsets.
class PuppetWeldRefine675 {
  static List<(int,int,int,int)> boundary(List<int> idx){
    final edges=<(int,int),List<(int,int,int,int)>>{};
    for(var t=0;t<idx.length;t+=3){for(var k=0;k<3;k++){
      final a=idx[t+k],b=idx[t+(k+1)%3],c=idx[t+(k+2)%3];
      if(a==b||b==c||c==a)continue;
      edges.putIfAbsent(a<b?(a,b):(b,a),()=>[]).add((a,b,c,t));
    }}
    return [for(final e in edges.values)if(e.length==1)e.single];
  }
  // Limit topology changes to ordinary meshes with known key formats. Unknown
  // rig/extension references and existing welds remain protected.
  static bool allowed687(PuppetDocument doc,int part){
    try{
      final p=doc.parts[part],m=p.mesh,id=p.raw['uuid'];
      if(m==null||p.raw['type']!='Part'||id is! int||doc.parts.where((n)=>n.raw['uuid']==id).length!=1||doc.extensions.isNotEmpty)return false;
      if(m.keys.any((k)=>!const {'verts','uvs','indices','origin'}.contains(k)))return false;
      if(doc.parts.any((n)=>(!const {'Node','Part'}.contains(n.raw['type'])&&!puppetPlainPhysics637(n))||n.raw.keys.any((k)=>k.toLowerCase().contains('weld')||k.toLowerCase().contains('depth')||k.toLowerCase().contains('pin')||k.toLowerCase().contains('bone'))))return false;
      for(var i=0;i<doc.parameters.length;i++){
        final bs=doc.parameters[i]['bindings'];if(bs==null)continue;if(bs is! List)return false;
        for(final b in bs){
          if(b is! Map<String,dynamic>)return false;if(b['node']!=id)continue;
          if(const {'zSort','transform.t.x','transform.t.y','transform.r.z','transform.s.x','transform.s.y'}.contains(b['param_name']))continue;
          if(b['param_name']!='deform'||b.keys.any((k)=>!const {'node','param_name','interpolate_mode','isSet','values'}.contains(k)))return false;
          final key=PuppetKey609(i,0,0);if(key.binding(doc,part)==null)return false;key.validateGrid(doc,b);
          final (nx,ny)=key.dimensions(doc);
          if(nx*ny*(p.vertices.length+256)>1000000)return false;
          for(var x=0;x<nx;x++){for(var y=0;y<ny;y++){
            final v=b['values'][x][y];if(v==null&&b['isSet'][x][y]==false)continue;
            if(v is Map&&(v.keys.length!=1||!v.containsKey('vertexOffsets')))return false;
            if(puppetNumbers(v is Map?v['vertexOffsets']:v).length!=p.vertices.length)return false;
          }}
        }
      }
      return true;
    }catch(_){return false;}
  }
  static PuppetDocument refine(PuppetDocument doc,int fine,int coarse){
    if(!allowed687(doc,coarse)||!allowed687(doc,fine))return doc;
    final f=doc.parts[fine],p=doc.parts[coarse],fw=f.worldVertices,w=p.worldVertices,xy=p.vertices,uv=puppetNumbers(p.mesh!['uvs']),idx=p.indices;
    if(w.length>4000||fw.length>4000||idx.length>6000||f.indices.length>6000)return doc;
    // Duplicated positions may describe UV seams. Do not split those meshes.
    bool unique(List<double> a){final seen=<(double,double)>{};for(var i=0;i<a.length;i+=2){if(!seen.add((a[i],a[i+1])))return false;}return true;}
    if(!unique(w)||!unique(fw))return doc;
    final samples=<int>{};for(final e in boundary(f.indices)){samples.add(e.$1);samples.add(e.$2);}
    var added=0;var coarseEdges=boundary(idx);
    final splits=<(int,int,double)>[];
    for(final i in samples.toList()..sort()){
      final x=fw[2*i],y=fw[2*i+1];var matched=false;
      for(var j=0;j<w.length;j+=2){final dx=x-w[j],dy=y-w[j+1];if(dx*dx+dy*dy<16){matched=true;break;}}
      if(matched)continue;
      (int,int,int,int)? edge;var best=1e-12,tBest=0.0;
      for(final e in coarseEdges){
        final a=e.$1,b=e.$2,c=e.$3,dx=w[2*b]-w[2*a],dy=w[2*b+1]-w[2*a+1],len=dx*dx+dy*dy;
        if(len<=1e-12)continue;
        final area=dx*(w[2*c+1]-w[2*a+1])-dy*(w[2*c]-w[2*a]);if(area.abs()<=1e-8)continue;
        final u=((x-w[2*a])*dx+(y-w[2*a+1])*dy)/len;
        if(u<=.0001||u>=.9999)continue;
        final ex=x-w[2*a]-u*dx,ey=y-w[2*a+1]-u*dy,dist=ex*ex+ey*ey;
        if(dist<best){best=dist;edge=e;tBest=u;}
      }
      if(edge==null)continue;
      // Bound work and preserve the existing model parser limits.
      if(added>=128||xy.length>=12000||idx.length>=15000)break;
      final (a,b,c,t)=edge;final n=xy.length~/2;
      for(var k=0;k<2;k++){
        xy.add(xy[a*2+k]+(xy[b*2+k]-xy[a*2+k])*tBest);
        uv.add(uv[a*2+k]+(uv[b*2+k]-uv[a*2+k])*tBest);
        w.add(w[a*2+k]+(w[b*2+k]-w[a*2+k])*tBest);
      }
      splits.add((a,b,tBest));
      idx.setRange(t,t+3,[a,n,c]);idx.addAll([n,b,c]);added++;coarseEdges=boundary(idx);
    }
    if(added==0)return doc;
    final id=p.raw['uuid'];
    final next=doc.editRoot((root){
      var i=0;void walk(Json raw){if(i++==coarse){final m=raw['mesh'] as Json;m['verts']=xy;m['uvs']=uv;m['indices']=idx;}for(final c in raw['children'] as List? ?? []){walk(c as Json);}}walk(root['nodes'] as Json);
      for(final param in root['param'] as List? ?? []){
        for(final b in param['bindings'] as List? ?? []){
          if(b['node']!=id||b['param_name']!='deform')continue;
          for(final row in b['values'] as List){for(var j=0;j<row.length;j++){
            final old=row[j];if(old==null)continue;
            final v=puppetNumbers(old is Map?old['vertexOffsets']:old);
            for(final (a,b,t) in splits){for(var k=0;k<2;k++){v.add(v[a*2+k]+(v[b*2+k]-v[a*2+k])*t);}}
            final pairs=[for(var k=0;k<v.length;k+=2)[v[k],v[k+1]]];
            row[j]=old is Map?{...old,'vertexOffsets':pairs}:pairs;
          }}
        }
      }
    });
    // Reparse to enforce the existing global size and topology contract.
    return PuppetDocument.parse(next.encode());
  }
}
