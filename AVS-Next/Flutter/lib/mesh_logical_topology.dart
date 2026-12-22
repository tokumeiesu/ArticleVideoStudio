part of 'mesh_editor.dart';

/// Logical faces from explicit triangle membership or legacy inference.
/// Nonplanar or discontinuous patches remain visible as individual triangles.
class MeshLogicalFace {
  MeshLogicalFace(List<int> triangles,List<int> boundary):triangles=List.unmodifiable(triangles),boundary=List.unmodifiable(boundary);
  final List<int> triangles,boundary;
}
class MeshLogicalTopology {
  MeshLogicalTopology(this.doc){
    final fs=doc.faces,vs=doc.vertices;
    for(var i=0;i<fs.length;i++){for(var j=0;j<3;j++){final a=fs[i][j],b=fs[i][(j+1)%3];incidence.putIfAbsent(key(a,b),()=>[]).add(i);}}
    final normals=fs.map((t)=>MeshUv.unit(MeshDocument.normal(vs,t))).toList(),adj=List.generate(fs.length,(_)=><int>[]);
    bool flat(int a,int b)=>doc.slotAt(a)==doc.slotAt(b)&&MeshDocument.dot(normals[a],normals[b])>1-1e-8&&fs[b].every((i)=>MeshDocument.dot(MeshUv.sub(vs[i],vs[fs[a][0]]),normals[a]).abs()<=1e-6);
    for(final hits in incidence.values){if(hits.length==2&&flat(hits[0],hits[1])){adj[hits[0]].add(hits[1]);adj[hits[1]].add(hits[0]);}}
    // First recover a whole convex planar polygon (up to 64 triangles). This
    // avoids treating an arbitrary diagonal inside an N-gon as an actual edge.
    final visited=<int>{},used=<int>{};
    MeshLogicalFace? candidate(Set<int> ids,{bool explicit=false}){try{final (loop,_,_,_)=doc._planarPatch(ids,allowConcave:explicit);final border={for(var j=0;j<loop.length;j++)key(loop[j],loop[(j+1)%loop.length])};for(final i in ids){final t=fs[i];for(var j=0;j<3;j++){final k=key(t[j],t[(j+1)%3]);if(!border.contains(k)&&(incidence[k]!.length!=2||!incidence[k]!.every(ids.contains)))return null;}}return MeshLogicalFace(ids.toList()..sort(),loop);}on FormatException{return null;}}
    final saved=doc.logicalFaces;
    if(saved!=null){
      for(final ids in saved){final p=ids.length==1?null:candidate(ids.toSet(),explicit:true);if(p!=null){_add(p);}else{for(final i in ids){_add(MeshLogicalFace([i],fs[i]));}}}
      return;
    }
    for(var i=0;i<fs.length;i++){if(!visited.add(i))continue;final component=<int>{i},queue=[i];for(var j=0;j<queue.length;j++){for(final n in adj[queue[j]]){if(visited.add(n)){component.add(n);queue.add(n);}}}
      if(component.length>=3&&component.length<=64){final p=candidate(component);if(p!=null){_add(p);used.addAll(component);}}
    }
    // As in legacy StudioQuadRing448, only accept mutually unique pairs.
    final pairs=<MeshLogicalFace>[],counts=List<int>.filled(fs.length,0);
    for(var a=0;a<fs.length;a++){if(used.contains(a))continue;for(final b in adj[a]){if(b<=a||used.contains(b))continue;final p=candidate({a,b});if(p!=null&&p.boundary.length==4){pairs.add(p);counts[a]++;counts[b]++;}}}
    for(final p in pairs){if(p.triangles.every((i)=>counts[i]==1)){_add(p);}}
    for(var i=0;i<fs.length;i++){if(!byTriangle.containsKey(i))_add(MeshLogicalFace([i],fs[i]));}
  }
  final MeshDocument doc;
  final groups=<MeshLogicalFace>[],byTriangle=<int,MeshLogicalFace>{};
  final hidden=<(int,int)>{},incidence=<(int,int),List<int>>{};
  static (int,int) key(int a,int b)=>a<b?(a,b):(b,a);
  void _add(MeshLogicalFace p){groups.add(p);for(final i in p.triangles){byTriangle[i]=p;}final boundary={for(var j=0;j<p.boundary.length;j++)key(p.boundary[j],p.boundary[(j+1)%p.boundary.length])};for(final i in p.triangles){final t=doc.faces[i];for(var j=0;j<3;j++){final k=key(t[j],t[(j+1)%3]);if(!boundary.contains(k))hidden.add(k);}}}
  bool isHidden(List<int> e)=>hidden.contains(key(e[0],e[1]));
  Set<int> expand(int face)=>byTriangle[face]!.triangles.toSet();
  Set<int> get visibleEdges{final e=doc.edges;return {for(var i=0;i<e.length;i++)if(!isHidden(e[i]))i};}
  /// Full triangle partition, including singleton faces. Membership is
  /// topological; planar/UV compatibility is tested separately for editing.
  static List<List<int>> readPartition(Object? raw,List<List<int>> faces){
    if(raw is! List||raw.isEmpty||raw.length>faces.length)throw const FormatException('論理面グループ不正');
    final used=<int>{},out=<List<int>>[];
    for(final group in raw){
      if(group is! List||group.isEmpty||group.length>64||group.any((i)=>i is! int||i<0||i>=faces.length))throw const FormatException('論理面グループ不正');
      final ids=group.cast<int>().toList();if(!ids.every(used.add))throw const FormatException('論理面が重複しています');
      if(ids.length>1){
        final edges=<(int,int),List<bool>>{},vertices=<int>{};
        for(final i in ids){final t=faces[i];vertices.addAll(t);for(var j=0;j<3;j++){final a=t[j],b=t[(j+1)%3];edges.putIfAbsent(key(a,b),()=>[]).add(a<b);}}
        final next=<int,int>{},incoming=<int>{};
        for(final e in edges.entries){final h=e.value,k=e.key;if(h.length>2||(h.length==2&&h[0]==h[1]))throw const FormatException('論理面の接続不正');if(h.length==1){final a=h[0]?k.$1:k.$2,b=h[0]?k.$2:k.$1;if(next.containsKey(a)||!incoming.add(b))throw const FormatException('論理面の境界不正');next[a]=b;}}
        if(next.length!=ids.length+2||vertices.length!=next.length||!next.keys.every(incoming.contains))throw const FormatException('単一の多角形境界が必要です');
        final start=next.keys.first,seen=<int>{};var at=start;do{if(!seen.add(at))throw const FormatException('論理面の境界不正');at=next[at]!;}while(at!=start);
        if(seen.length!=next.length)throw const FormatException('論理面に複数の境界があります');
      }
      out.add(ids);
    }
    if(used.length!=faces.length)throw const FormatException('論理面の所属が不足しています');return out;
  }
  MeshDocument _withGroups(List<List<int>>? values){final j=doc.toJson()..remove('logical_faces')..remove('curve_recipe');if(values!=null)j['logical_faces']=values;return MeshDocument.parse(j);}
  List<List<int>> get _partition=>doc.logicalFaces??groups.map((g)=>g.triangles).toList();
  MeshDocument freeze()=>_withGroups(_partition);
  MeshDocument autoGroups()=>_withGroups(null);
  MeshDocument joinFaces(Set<int> selected){
    if(selected.length<2||selected.length>64)throw const FormatException('2～64三角形を選択してください');doc._planarPatch(selected);
    final part=_partition;final next=<List<int>>[];
    for(final g in part){if(g.any(selected.contains)&&!g.every(selected.contains))throw const FormatException('論理面全体を選択してください');if(!g.any(selected.contains))next.add(g);}
    next.add(selected.toList()..sort());return _withGroups(next);
  }
  MeshDocument triangulate(Set<int> selected){
    if(selected.isEmpty||selected.any((i)=>i<0||i>=doc.faces.length))throw const FormatException('面を選択してください');
    return _withGroups([for(final g in _partition)if(g.any(selected.contains))...g.map((i)=>[i])else g]);
  }
  List<int> slideTargets(int start){if(start<0||start>=doc.vertices.length)return [];return [for(final e in doc.edges)if(!isHidden(e)&&e.contains(start))e[0]==start?e[1]:e[0]]..sort();}
  MeshDocument _slide(Map<int,int> rails,double factor){
    if(!factor.isFinite||factor<0||factor>=1||rails.isEmpty||rails.values.any(rails.containsKey))throw const FormatException('スライド係数または接続先不正');
    if(factor==0)return doc;
    final before=doc.vertices,v=before.map((p)=>List<double>.of(p)).toList();
    for(final e in rails.entries){final a=e.key,b=e.value;if(a<0||b<0||a>=before.length||b>=before.length||!incidence.containsKey(key(a,b))||hidden.contains(key(a,b))||MeshDocument._distance2(before[a],before[b])<=1e-12)throw const FormatException('隣接する実辺を選択してください');v[a]=List.generate(3,(j)=>before[a][j]+(before[b][j]-before[a][j])*factor);}
    for(final f in doc.faces){if(!f.any(rails.containsKey))continue;final a=MeshDocument.normal(before,f),b=MeshDocument.normal(v,f);if(MeshDocument.dot(a,b)<=0||MeshDocument.dot(b,b)<=1e-12)throw const FormatException('スライドで面が反転・退化します');}
    // Keep corner UVs and the explicit grouping even when a face becomes nonplanar.
    return doc.geometry(v,doc.faces);
  }
  MeshDocument slideVertex(int start,int target,double factor)=>_slide({start:target},factor);
  /// Assign two real rails to each selected vertex. Adjacent selected edges
  /// propagate the same sign; ambiguous, branching and crossing selections fail.
  MeshDocument slideEdges(Set<int> selected,double factor){
    if(!factor.isFinite||factor.abs()>=1||selected.isEmpty)throw const FormatException('辺スライド係数不正');
    final e=doc.edges,ids=selected.toList()..sort();if(ids.any((i)=>i<0||i>=e.length))throw const FormatException('辺選択不正');doc._boundaries(doc.faces);
    final picked=ids.expand((i)=>e[i]).toSet(),connections=<int,List<int>>{},raw=<int,List<(int,int)>>{};
    for(final i in ids){final a=e[i][0],b=e[i][1],k=key(a,b),hits=incidence[k]??[];
      if(hits.length!=2||hidden.contains(k))throw const FormatException('両側が四角面の辺を選択してください');
      final q=hits.map((j)=>byTriangle[j]!).toSet().toList()..sort((x,y)=>x.triangles.first.compareTo(y.triangles.first));
      if(q.length!=2||q.any((g)=>g.boundary.length!=4))throw const FormatException('両側が四角面の辺を選択してください');
      (int,int) side(MeshLogicalFace g){final w=g.boundary,j=List.generate(4,(i)=>i).firstWhere((j)=>key(w[j],w[(j+1)%4])==k,orElse:()=>-1);if(j<0)throw const FormatException('四角面の実辺が必要です');return w[j]==a?(w[(j+3)%4],w[(j+2)%4]):(w[(j+2)%4],w[(j+3)%4]);}
      final x=side(q[0]),y=side(q[1]);if(x.$1==y.$1||x.$2==y.$2||[x.$1,x.$2,y.$1,y.$2].any(picked.contains))throw const FormatException('交差する辺・隣接ループは個別にスライドしてください');
      raw[i]=[x,y];for(final v in [a,b]){final l=connections.putIfAbsent(v,()=>[]);l.add(i);if(l.length>2)throw const FormatException('分岐する辺はスライドできません');}
    }
    final rails=<int,(int,int)>{},seen=<int>{};
    for(final root in ids){if(seen.contains(root))continue;final queue=[root];for(var j=0;j<queue.length;j++){final i=queue[j];if(!seen.add(i))continue;final a=e[i][0],b=e[i][1],x=raw[i]![0],y=raw[i]![1];
      final swap=rails.containsKey(a)?rails[a]!.$1==y.$1:rails.containsKey(b)?rails[b]!.$1==y.$2:false;
      void assign(int v,(int,int) pair){if(rails.containsKey(v)&&rails[v]!=pair)throw const FormatException('スライド方向が一致しません');rails[v]=pair;queue.addAll(connections[v]!.where((i)=>!seen.contains(i)));}
      assign(a,swap?(y.$1,x.$1):(x.$1,y.$1));assign(b,swap?(y.$2,x.$2):(x.$2,y.$2));
    }}
    return _slide({for(final e in rails.entries)e.key:factor<0?e.value.$2:e.value.$1},factor.abs());
  }
  /// Walk opposite edges through quads only. Require all incident triangles
  /// to participate, so a cut never leaves a T-junction at a triangle/N-gon.
  (Map<MeshLogicalFace,int>,Map<(int,int),int>) _ring(int index){
    final e=doc.edges;if(index<0||index>=e.length)throw const FormatException('辺を選択してください');doc._boundaries(doc.faces);
    final root=key(e[index][0],e[index][1]),adj=<(int,int),List<(MeshLogicalFace,int)>>{};
    for(final q in groups.where((g)=>g.boundary.length==4)){final v=q.boundary;for(var j=0;j<4;j++){adj.putIfAbsent(key(v[j],v[(j+1)%4]),()=>[]).add((q,j));}}
    final dirs=<(int,int),int>{root:root.$1},ring=<MeshLogicalFace,int>{},seen=<(int,int)>{},queue=[root];
    for(var i=0;i<queue.length;i++){final k=queue[i];if(!seen.add(k))continue;final hits=adj[k];if(hits==null||hits.length!=(incidence[k]?.length??0)||hits.length>2)throw const FormatException('連続した四角面の辺リングのみ対応します');
      for(final (q,j) in hits){final old=ring[q];if(old!=null){if((old-j).abs()%2!=0)throw const FormatException('辺リングが自己交差します');continue;}ring[q]=j;
        final v=q.boundary,op=key(v[(j+2)%4],v[(j+3)%4]),start=dirs[k]==v[j]?v[(j+3)%4]:v[(j+2)%4];if(dirs.containsKey(op)&&dirs[op]!=start)throw const FormatException('辺リングの向きが反転しています');dirs[op]=start;queue.add(op);
      }
    }return (ring,dirs);
  }
  Set<int> edgeRing(int index){final (_,dirs)=_ring(index);final e=doc.edges;return {for(var i=0;i<e.length;i++)if(dirs.containsKey(key(e[i][0],e[i][1])))i};}
  /// One closed boundary loop from an actual mesh edge; use the oriented
  /// incidence validated by the existing topology editor.
  Set<int> boundaryLoop(int index){
    final e=doc.edges,b=doc._boundaries(doc.faces);if(index<0||index>=e.length)throw const FormatException('境界辺を選択してください');
    final root=key(e[index][0],e[index][1]);if(!b.containsKey(root))throw const FormatException('境界辺のみ選択してください');
    final next=<int,int>{};for(final (a,z,_) in b.values){if(next.containsKey(a))throw const FormatException('境界が分岐しています');next[a]=z;}
    final start=b[root]!.$1,keys=<(int,int)>{};var at=start;
    do{final n=next[at];if(n==null||!keys.add(key(at,n)))throw const FormatException('閉じた境界が必要です');at=n;}while(at!=start);
    if(keys.length<3)throw const FormatException('閉じた境界が必要です');return {for(var i=0;i<e.length;i++)if(keys.contains(key(e[i][0],e[i][1])))i};
  }
  /// Extrude the entire logical planar region rather than a single triangle.
  /// Cap UVs are inherited exactly; the new sides use per-edge 0..1 UVs.
  MeshDocument extrudeRegion(Set<int> selected,double distance){
    if(selected.length>64||!distance.isFinite||distance<=0||distance>4)throw const FormatException('押し出し量不正');doc._boundaries(doc.faces);
    final (loop,n,_,mat)=doc._planarPatch(selected);final v=doc.vertices.map((p)=>List<double>.of(p)).toList();
    if(v.length+loop.length>MeshDocument.maxVertices||doc.faces.length+2*loop.length>MeshDocument.maxFaces)throw const FormatException('メッシュ上限');
    final ids=<int,int>{};for(final i in loop){ids[i]=v.length;v.add(List.generate(3,(k)=>v[i][k]+n[k]*distance));}
    final f=doc.faces.map((t)=>List<int>.of(t)).toList(),m=List<int>.generate(f.length,doc.slotAt),coords=doc.uv==null?null:List<Offset>.of(doc.uv!);
    final partition=<List<int>>[];
    for(final g in _partition){final rest=g.where((i)=>!selected.contains(i)).toList();if(rest.length==g.length){partition.add(rest);}else{partition.addAll(rest.map((i)=>[i]));}}
    partition.add(selected.toList()..sort());
    for(final i in selected){f[i]=f[i].map((j)=>ids[j]!).toList();}
    for(var j=0;j<loop.length;j++){final a=loop[j],b=loop[(j+1)%loop.length],x=ids[a]!,y=ids[b]!;partition.add([f.length,f.length+1]);f.addAll([[a,b,y],[a,y,x]]);m.addAll([mat,mat]);coords?.addAll([Offset.zero,const Offset(1,0),const Offset(1,1),Offset.zero,const Offset(1,1),const Offset(0,1)]);}
    doc._boundaries(f);return doc.geometry(v,f,assignments:m,uvMapping:coords,logicalMapping:partition);
  }
  MeshDocument loopCut(int index,{int cuts=1,double slide=0}){
    if(cuts<1||cuts>8||!slide.isFinite||slide.abs()>=1)throw const FormatException('カット数・スライド範囲不正');
    final (ring,dirs)=_ring(index);final vs=doc.vertices,fs=doc.faces;
    if(vs.length+dirs.length*cuts>MeshDocument.maxVertices||fs.length+ring.length*cuts*2>MeshDocument.maxFaces)throw const FormatException('メッシュ上限');
    final v=vs.map((p)=>List<double>.of(p)).toList(),points=<(int,int),List<int>>{};
    for(final entry in dirs.entries){final k=entry.key,a=entry.value,b=a==k.$1?k.$2:k.$1,ids=<int>[];for(var i=1;i<=cuts;i++){var t=i/(cuts+1);t=slide>=0?t+(1-t)*slide:t+t*slide;ids.add(v.length);v.add(List.generate(3,(j)=>vs[a][j]+(vs[b][j]-vs[a][j])*t));}points[k]=ids;}
    List<int> line(int a,int b){final k=key(a,b),ids=points[k]!;return [a,...(dirs[k]==a?ids:ids.reversed),b];}
    final replaced=ring.keys.expand((q)=>q.triangles).toSet(),f=<List<int>>[],m=<int>[],coords=doc.uv==null?null:<Offset>[],remap=<int,int>{},partition=<List<int>>[];
    for(var i=0;i<fs.length;i++){if(replaced.contains(i))continue;remap[i]=f.length;f.add(fs[i]);m.add(doc.slotAt(i));coords?.addAll(doc.uv!.skip(i*3).take(3));}
    for(final g in _partition){if(g.every(remap.containsKey)){partition.add(g.map((i)=>remap[i]!).toList());}else{partition.addAll(g.where(remap.containsKey).map((i)=>[remap[i]!]));}}
    for(final entry in ring.entries){final q=entry.key,j=entry.value,w=q.boundary;final (_,n,map,mat)=doc._planarPatch(q.triangles.toSet());final left=line(w[j],w[(j+1)%4]),right=line(w[(j+3)%4],w[(j+2)%4]);
      void add(List<int> t){if(MeshDocument.dot(MeshDocument.normal(v,t),n)<=1e-10)throw const FormatException('カット面が反転・退化します');f.add(t);m.add(mat);coords?.addAll(t.map((i)=>map(v[i])));}
      for(var i=0;i<=cuts;i++){partition.add([f.length,f.length+1]);add([left[i],left[i+1],right[i+1]]);add([left[i],right[i+1],right[i]]);}
    }
    doc._boundaries(f);return doc.geometry(v,f,assignments:m,uvMapping:coords,logicalMapping:partition);
  }
}
