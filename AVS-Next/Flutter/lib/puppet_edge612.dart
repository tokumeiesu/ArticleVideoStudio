import 'dart:ui';
import 'puppet_document.dart';
import 'puppet_topology610.dart';

/// Replace one shared diagonal of a strictly convex two-triangle patch.
/// Unlike nijigenerate's general edge graph, INP stores triangle indices.
class PuppetEdge612 {
  static PuppetDocument flip(PuppetDocument doc,int part,int a,int b){
    if(!PuppetTopology610.allowed(doc,part))throw const FormatException('既存リグの辺構造は変更できません');
    final p=doc.parts[part],xy=p.vertices,idx=p.indices,n=xy.length~/2;
    if(a==b||a<0||b<0||a>=n||b>=n)throw const FormatException('辺選択不正');
    final hits=<int>[],opposite=<int>[];for(var i=0;i<idx.length;i+=3){final face=idx.sublist(i,i+3);if(face.contains(a)&&face.contains(b)){hits.add(i);opposite.add(face.firstWhere((v)=>v!=a&&v!=b));}}
    if(hits.length!=2||opposite[0]==opposite[1])throw const FormatException('2面で共有する内部辺を選択してください');final c=opposite[0],d=opposite[1];
    for(var i=0;i<idx.length;i+=3){final face=idx.sublist(i,i+3);if(face.contains(c)&&face.contains(d))throw const FormatException('置換先の辺が既に存在します');}
    Offset at(int i)=>Offset(xy[i*2],xy[i*2+1]);double cross(int i,int j,int k){final x=at(j)-at(i),y=at(k)-at(i);return x.dx*y.dy-x.dy*y.dx;}
    final u=cross(a,b,c),v=cross(a,b,d),w=cross(c,d,a),z=cross(c,d,b);if(u*v>=0||w*z>=0||[u,v,w,z].any((x)=>x.abs()<1e-10))throw const FormatException('凸四角形の内部辺のみ対応');
    final first=idx.sublist(hits[0],hits[0]+3),second=idx.sublist(hits[1],hits[1]+3),sign=cross(first[0],first[1],first[2]);if(sign*cross(second[0],second[1],second[2])<=0)throw const FormatException('面の向き不一致');
    List<int> oriented(int x,int y,int z)=>cross(x,y,z)*sign>0?[x,y,z]:[x,z,y];
    final out=List<int>.of(idx)..setRange(hits[0],hits[0]+3,oriented(c,d,a))..setRange(hits[1],hits[1]+3,oriented(d,c,b));
    return doc.changed(part,(raw){raw['mesh']['indices']=out;});
  }
}
