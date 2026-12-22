import 'dart:ui';
import 'core.dart';
import 'puppet_document.dart';

/// Conservative topology editing: never resize existing rig bindings or unknown
/// mesh attributes. The original texture payload and node UUID stay unchanged.
class PuppetTopology610 {
  static bool allowed(PuppetDocument doc,int part) {
    final p=doc.parts[part],m=p.mesh,id=p.raw['uuid'];
    if(m==null||p.raw['type']!='Part'||id is! int||doc.parts.where((p)=>p.raw['uuid']==id).length!=1)return false;
    if(m.keys.any((k)=>!const {'verts','uvs','indices','origin'}.contains(k)))return false;
    // Advanced nodes and extensions may contain vertex-index references.
    if(doc.extensions.isNotEmpty||doc.parts.any((p)=>(!const {'Node','Part'}.contains(p.raw['type'])&&!puppetPlainPhysics637(p))||p.raw.keys.any((k)=>k.toLowerCase().contains('weld')||k.toLowerCase().contains('depth'))))return false;
    for(final p in doc.parameters){final b=p['bindings'];if(b is List&&b.any((v)=>v is Map&&v['node']==id))return false;}
    return true;
  }
  static (double,double,double)? barycentric(Offset p,Offset a,Offset b,Offset c){
    double cross(Offset x,Offset y)=>x.dx*y.dy-x.dy*y.dx;
    final d=cross(b-a,c-a);if(d.abs()<1e-10)return null;
    final v=cross(p-a,c-a)/d,w=cross(b-a,p-a)/d,u=1-v-w;
    return u>1e-5&&v>1e-5&&w>1e-5?(u,v,w):null;
  }
  static PuppetDocument insert(PuppetDocument doc,int part,Offset point){
    if(!allowed(doc,part))throw const FormatException('既存の変形・拡張を持つメッシュは頂点構成を変更できません');
    final p=doc.parts[part],xy=p.vertices,idx=p.indices,uv=puppetNumbers(p.mesh!['uvs']);
    Offset at(int i)=>Offset(xy[i*2],xy[i*2+1]);
    for(var i=0;i<idx.length;i+=3){final a=idx[i],b=idx[i+1],c=idx[i+2],weights=barycentric(point,at(a),at(b),at(c));if(weights==null)continue;
      final (u,v,w)=weights;final n=xy.length~/2;
      final tex=[for(var k=0;k<2;k++)uv[a*2+k]*u+uv[b*2+k]*v+uv[c*2+k]*w];
      return doc.changed(part,(r){final m=r['mesh'] as Json;m['verts']=[...xy,point.dx,point.dy];m['uvs']=[...uv,...tex];m['indices']=[...idx.take(i),a,b,n,b,c,n,c,a,n,...idx.skip(i+3)];});
    }
    throw const FormatException('三角形の内側を選択してください（辺上・外側は未対応）');
  }
  static PuppetDocument remove(PuppetDocument doc,int part,Set<int> selection){
    if(!allowed(doc,part))throw const FormatException('既存の変形・拡張を持つメッシュは頂点構成を変更できません');
    final p=doc.parts[part],xy=p.vertices,uv=puppetNumbers(p.mesh!['uvs']),idx=p.indices,n=xy.length~/2;
    if(selection.isEmpty||selection.any((i)=>i<0||i>=n))throw const FormatException('頂点選択不正');
    final remap=<int,int>{},out=<double>[],tex=<double>[],faces=<int>[];
    for(var i=0;i<n;i++){if(selection.contains(i))continue;remap[i]=out.length~/2;out.addAll(xy.sublist(i*2,i*2+2));tex.addAll(uv.sublist(i*2,i*2+2));}
    for(var i=0;i<idx.length;i+=3){final a=remap[idx[i]],b=remap[idx[i+1]],c=remap[idx[i+2]];if(a!=null&&b!=null&&c!=null)faces.addAll([a,b,c]);}
    if(out.length<6||faces.isEmpty)throw const FormatException('最後の三角形は削除できません');
    return doc.changed(part,(r){final m=r['mesh'] as Json;m['verts']=out;m['uvs']=tex;m['indices']=faces;});
  }
}
