part of 'mesh_editor.dart';

/// Catmull–Clark on the explicit AVSM logical partition. Triangle diagonals
/// are not edges. Corner UVs are interpolated per polygon (not across seams).
class MeshCatmullClark {
  static MeshDocument evaluate(MeshDocument d,double retain,int levels){
    if(!retain.isFinite||retain<0||retain>1||levels<1||levels>4)throw const FormatException('Catmull–Clark 設定範囲不正');
    for(var i=0;i<levels;i++){d=_step(d,retain);}return d;
  }
  static MeshDocument _step(MeshDocument d,double retain){
    const bad=FormatException('Catmull–Clark: 論理面・材質・UV・頂点接続を確認してください');
    final groups=d.logicalFaces;if(groups==null)throw const FormatException('先に論理面を保存してください（形状変更後は再保存）');
    final p=d.vertices,fs=d.faces;final loops=<List<int>>[],charts=<Map<int,Offset>>[],facePoints=<List<double>>[];
    (int,int) key(int a,int b)=>a<b?(a,b):(b,a);
    final incidence=<(int,int),List<(int,int)>>{},rails=List.generate(p.length,(_)=><(int,int)>[]),at=List.generate(p.length,(_)=><int>[]);
    List<double> avg(Iterable<List<double>> values){final a=values.toList();return List.generate(3,(j)=>a.fold<double>(0,(s,v)=>s+v[j])/a.length);}
    for(var i=0;i<groups.length;i++){
      final g=groups[i],edges=<(int,int),List<(int,int)>>{},chart=<int,Offset>{};
      for(final f in g){if(d.slotAt(f)!=d.slotAt(g.first))throw bad;final t=fs[f];for(var j=0;j<3;j++){final a=t[j],b=t[(j+1)%3];edges.putIfAbsent(key(a,b),()=>[]).add((a,b));if(d.uv!=null){final uv=d.uv![3*f+j],old=chart[a];if(old!=null&&(old-uv).distance>1e-8)throw bad;chart[a]=uv;}}}
      final next=<int,int>{};for(final h in edges.values){if(h.length==1)next[h.single.$1]=h.single.$2;}
      final start=next.keys.reduce(math.min),loop=<int>[];var a=start;do{loop.add(a);a=next[a]!;}while(a!=start);
      loops.add(loop);charts.add(chart);facePoints.add(avg(loop.map((j)=>p[j])));
      for(var j=0;j<loop.length;j++){final a=loop[j],b=loop[(j+1)%loop.length],k=key(a,b);if(!incidence.containsKey(k)){rails[a].add(k);rails[b].add(k);}incidence.putIfAbsent(k,()=>[]).add((i,a));at[a].add(i);}
    }
    if(incidence.values.any((h)=>h.length>2||h.length==2&&h[0].$2==h[1].$2))throw bad;
    final corners=loops.fold<int>(0,(s,l)=>s+l.length);if(p.length+incidence.length+loops.length>MeshDocument.maxVertices||2*corners>MeshDocument.maxFaces)throw const FormatException('Catmull–Clark 評価後のメッシュ上限');
    int other((int,int) k,int i)=>k.$1==i?k.$2:k.$1;
    double weight((int,int) k)=>incidence[k]!.length==1?1:d.weights.edgeCrease[k]??0.0;
    if(d.weights.edgeCrease.keys.any((k)=>!incidence.containsKey(k))||d.weights.edgeBevel.keys.any((k)=>!incidence.containsKey(k)))throw bad;
    final v=<List<double>>[];
    for(var i=0;i<p.length;i++){
      final r=rails[i],f=at[i],rim=r.where((k)=>incidence[k]!.length==1).toList(),n=r.length;
      if(f.isEmpty||n<2||(rim.isEmpty?(n<3||n!=f.length):(rim.length!=2||n!=f.length+1)))throw bad;
      final seen=<int>{f.first},queue=[f.first];for(var j=0;j<queue.length;j++){for(final k in r){final h=incidence[k]!;if(h.length==2&&h.any((x)=>x.$1==queue[j])){for(final x in h){if(seen.add(x.$1))queue.add(x.$1);}}}}if(seen.length!=f.length)throw bad;
      final fm=avg(f.map((j)=>facePoints[j])),rm=avg(r.map((k)=>avg([p[i],p[other(k,i)]])));
      final s=List.generate(3,(a)=>rim.isEmpty?(fm[a]+2*rm[a]+(n-3)*p[i][a])/n:(6*p[i][a]+p[other(rim[0],i)][a]+p[other(rim[1],i)][a])/8);
      final ranked=r.toList()..sort((a,b){final c=weight(b).compareTo(weight(a));return c==0?other(a,i).compareTo(other(b,i)):c;});
      final w2=weight(ranked[1]),w3=ranked.length>=3?weight(ranked[2]):0.0,wv=d.weights.vertexCrease[i]??0.0;
      v.add(List.generate(3,(a){final crease=(6*p[i][a]+p[other(ranked[0],i)][a]+p[other(ranked[1],i)][a])/8;var x=s[a]*(1-w2)+crease*w2;x=x*(1-w3)+p[i][a]*w3;x=x*(1-wv)+p[i][a]*wv;return x*(1-retain)+p[i][a]*retain;}));
    }
    final ids=<(int,int),int>{},keys=incidence.keys.toList()..sort((a,b)=>a.$1==b.$1?a.$2.compareTo(b.$2):a.$1.compareTo(b.$1));
    for(final k in keys){final h=incidence[k]!,mid=avg([p[k.$1],p[k.$2]]),s=h.length==1?mid:avg([p[k.$1],p[k.$2],facePoints[h[0].$1],facePoints[h[1].$1]]);ids[k]=v.length;final w=weight(k);v.add(List.generate(3,(a)=>(s[a]*(1-w)+mid[a]*w)*(1-retain)+mid[a]*retain));}
    final start=v.length;v.addAll(facePoints);final faces=<List<int>>[],partition=<List<int>>[],slots=<int>[],uv=d.uv==null?null:<Offset>[];
    for(var i=0;i<loops.length;i++){final l=loops[i],chart=charts[i];final center=uv==null?Offset.zero:l.fold<Offset>(Offset.zero,(s,j)=>s+chart[j]!)/l.length.toDouble();for(var j=0;j<l.length;j++){final a=l[j],b=l[(j+1)%l.length],c=l[(j+l.length-1)%l.length],ab=ids[key(a,b)]!,ca=ids[key(c,a)]!,fp=start+i;partition.add([faces.length,faces.length+1]);faces.addAll([[a,ab,fp],[a,fp,ca]]);slots.addAll(List.filled(2,d.slotAt(groups[i].first)));if(uv!=null){final u=chart[a]!,x=(u+chart[b]!)*.5,y=(u+chart[c]!)*.5;uv.addAll([u,x,center,u,center,y]);}}}
    return d.geometry(v,faces,assignments:slots,uvMapping:uv,logicalMapping:partition,weightMapping:d.weights.split(ids));
  }
}
