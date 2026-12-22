part of 'mesh_editor.dart';

// Selected-element bevel by clipping supporting planes of a closed convex
// polyhedron. Unlike a general offset-strip bevel, width is perpendicular
// cut depth at the bisector. Multiple tangent planes approximate a circular
// fillet; intersecting caps are clipped as part of the same convex solid. No silent remapping.
class MeshConvexBevel {
  static const bad=FormatException('ベベルには閉じた凸多面体・凸平面の保存論理面・有効な切断が必要です');
  static Set<int> angleEdges(MeshDocument d,double degrees){
    if(!degrees.isFinite||degrees<0||degrees>180)throw bad;
    final topology=d.logicalTopology,edges=d.edges,limit=math.cos(degrees*math.pi/180);
    final result=<int>{};for(var i=0;i<edges.length;i++){
      if(topology.isHidden(edges[i]))continue;
      final h=topology.incidence[MeshWeights.key(edges[i][0],edges[i][1])];if(h==null||h.length!=2)continue;
      if(MeshDocument.dot(MeshUv.unit(MeshDocument.normal(d.vertices,d.faces[h[0]])),MeshUv.unit(MeshDocument.normal(d.vertices,d.faces[h[1]])))<limit-1e-8)result.add(i);
    }return result;
  }
  static MeshDocument modifier(MeshDocument d,int mode,double width,int segments){
    if(d.logicalFaces==null||mode<0||mode>2||!width.isFinite||width<.001||width>1||segments<1||segments>8)throw bad;
    // Validate the same convex input even when the selector has no targets.
    d._boundaries(d.faces,closed:true);
    final at=List<int>.filled(d.vertices.length,0),incidence=<(int,int),List<List<double>>>{};
    if(d.vertices.length*d.logicalFaces!.length>2000000)throw bad;
    for(final g in d.logicalFaces!){final (loop,n,_,_)=d._planarPatch(g.toSet());if(d.vertices.any((p)=>MeshDocument.dot(MeshUv.sub(p,d.vertices[loop.first]),n)>1e-7))throw bad;for(var i=0;i<loop.length;i++){at[loop[i]]++;final k=MeshWeights.key(loop[i],loop[(i+1)%loop.length]);incidence.putIfAbsent(k,()=>[]).add(n);}}
    if(at.any((n)=>n<3)||incidence.values.any((n)=>n.length!=2))throw bad;
    final edges=d.edges,selection=<int>{},limit=mode==1?math.cos(math.pi/6):1.0;
    for(var i=0;i<edges.length;i++){final k=MeshWeights.key(edges[i][0],edges[i][1]),h=incidence[k];if(h==null)continue;if(mode==2?(d.weights.edgeBevel[k]??0)>0:MeshDocument.dot(h[0],h[1])<limit-1e-8)selection.add(i);}
    if(selection.isEmpty)return d;
    return apply(d,selection,width,edge:true,weighted:mode==2,segments:segments);
  }
  static MeshDocument apply(MeshDocument d,Set<int> selection,double width,{required bool edge,bool weighted=false,int material=0,int segments=1}){
    if(segments<1||segments>8||(!edge&&segments!=1)||d.logicalFaces==null||selection.isEmpty||selection.length>64||!width.isFinite||width<.001||width>1||material<0||material>d.slots.length)throw bad;
    d._boundaries(d.faces,closed:true);
    final p=d.vertices,groups=d.logicalFaces!,all=d.edges,valid=MeshWeights.logicalEdges(d.faces,groups);
    if(p.length*groups.length>2000000)throw const FormatException('凸ベベルの検査容量上限');
    final v=p.map((x)=>List<double>.of(x)).toList(),polys=<({List<int> ids,List<Offset> uv,int slot})>[],normals=<List<double>>[];
    final at=List.generate(p.length,(_)=><int>[]),incidence=<(int,int),List<int>>{};
    double dot(List<double> a,List<double> b)=>MeshDocument.dot(a,b);
    List<double> sub(List<double> a,List<double> b)=>MeshUv.sub(a,b);
    for(final g in groups){
      final (loop,n,map,slot)=d._planarPatch(g.toSet());
      if(p.any((q)=>dot(sub(q,p[loop.first]),n)>1e-7))throw bad;
      final i=polys.length;polys.add((ids:loop,uv:loop.map((j)=>map(p[j])).toList(),slot:slot));normals.add(n);
      for(var j=0;j<loop.length;j++){final a=loop[j],b=loop[(j+1)%loop.length];at[a].add(i);incidence.putIfAbsent(MeshWeights.key(a,b),()=>[]).add(i);}
    }
    if(at.any((x)=>x.length<3)||incidence.values.any((x)=>x.length!=2))throw bad;
    final selectedEdges=<(int,int)>{},selectedVertices=<int>{},removed=<int>{};
    final planes=<({List<double> n,double level,Set<int> targets})>[];
    for(final i in selection.toList()..sort()){
      if(i<0||i>=(edge?all.length:p.length))throw bad;
      final k=edge?MeshWeights.key(all[i][0],all[i][1]):null;
      if(k!=null&&!valid.contains(k))throw bad;
      final weight=weighted?(edge?d.weights.edgeBevel[k]??0.0:d.weights.vertexBevel[i]??0.0):1.0;
      if(weight==0)continue;
      if(k!=null)selectedEdges.add(k);else selectedVertices.add(i);
      final targets=k==null?{i}:{k.$1,k.$2};
      removed.addAll(targets);
      final faces=k==null?at[i]:incidence[k]!;
      if(k!=null&&dot(normals[faces[0]],normals[faces[1]])>1-1e-8)throw bad;
      final n=MeshUv.unit(List.generate(3,(a)=>faces.fold<double>(0,(s,j)=>s+normals[j][a])));
      void addPlane(List<double> normal,double depth){
        final support=dot(p[targets.first],normal),level=support-depth;
        if(targets.any((j)=>(dot(p[j],normal)-support).abs()>1e-7)||p.asMap().entries.any((e)=>!targets.contains(e.key)&&dot(e.value,normal)>=level-1e-8))throw const FormatException('ベベル幅が大きすぎるか、選択が支持面を構成しません');
        planes.add((n:normal,level:level,targets:targets));
      }
      if(k==null||segments==1){addPlane(n,width*weight);}
      else{
        final a=normals[faces[0]],b=normals[faces[1]],theta=math.acos(dot(a,b).clamp(-1.0,1.0).toDouble()),half=math.cos(theta/2),sinTheta=math.sin(theta);
        if(half<=1e-6||sinTheta.abs()<=1e-6||1-half<=1e-8)throw bad;
        // Tangent planes of an inscribed circular fillet. Width is the
        // continuous bisector depth, independent of the segment count.
        for(var j=1;j<=segments;j++){
          final t=j/(segments+1),direction=MeshUv.unit(List.generate(3,(axis)=>(a[axis]*math.sin((1-t)*theta)+b[axis]*math.sin(t*theta))/sinTheta));
          final depth=width*weight*(dot(direction,n)-half)/(1-half);
          if(depth<=1e-8)throw bad;
          addPlane(direction,depth);
        }
      }
    }
    if(planes.isEmpty)throw const FormatException('正のベベルウェイトを持つ要素を選択してください');
    // Consume only explicitly beveled attributes. Reject all other attributes
    // touching removed endpoints instead of silently changing their meaning.
    bool touched((int,int) k)=>removed.contains(k.$1)||removed.contains(k.$2);
    if(d.weights.edgeCrease.keys.any(touched)||d.weights.vertexCrease.keys.any(removed.contains)||d.weights.edgeBevel.keys.any((k)=>touched(k)&&!selectedEdges.contains(k))||d.weights.vertexBevel.keys.any((k)=>removed.contains(k)&&!selectedVertices.contains(k)))throw const FormatException('切断対象に他のクリース・ウェイトがあります。対象属性を先に解除してください');
    if(planes.length>256||planes.length*groups.length>200000)throw const FormatException('ベベルの処理容量上限');
    var applied=0;
    for(final plane in planes){
      const epsilon=1e-8;
      final cache=<(int,int),int>{},rim=<(int,int),(int,int,int)>{},paired=<(int,int)>{},next=<({List<int> ids,List<Offset> uv,int slot})>[];
      double dist(int i)=>dot(v[i],plane.n)-plane.level;
      // A plane may be redundant after earlier cuts. Do not add duplicate faces.
      if(!polys.any((poly)=>poly.ids.any((i)=>dist(i)>epsilon)))continue;
      for(final poly in polys){
        final ids=poly.ids,coords=poly.uv,out=<int>[],uv=<Offset>[];
        if(!ids.any((i)=>dist(i)<-epsilon))continue;
        for(var j=0;j<ids.length;j++){
          final a=ids[j],b=ids[(j+1)%ids.length],da=dist(a),db=dist(b);
          if(da>epsilon&&a<p.length&&!plane.targets.contains(a))throw bad;
          if(da<=epsilon){out.add(a);uv.add(coords[j]);}
          if((da< -epsilon&&db>epsilon)||(da>epsilon&&db< -epsilon)){
            final t=da/(da-db),k=MeshWeights.key(a,b),id=cache.putIfAbsent(k,(){if(v.length>=MeshDocument.maxVertices*2)throw bad;final i=v.length;v.add(List.generate(3,(axis)=>v[a][axis]+(v[b][axis]-v[a][axis])*t));return i;});
            out.add(id);uv.add(coords[j]+(coords[(j+1)%ids.length]-coords[j])*t);
          }
        }
        if(out.length<3)throw bad;
        // Retain existing on-plane vertices, including shared endpoints of
        // equal-width adjacent bevels. Cancel internal on-plane edges.
        for(var j=0;j<out.length;j++){
          final a=out[j],b=out[(j+1)%out.length];if(dist(a).abs()>epsilon||dist(b).abs()>epsilon)continue;
          final k=MeshWeights.key(a,b),old=rim.remove(k);
          if(old==null){if(paired.contains(k))throw bad;rim[k]=(a,b,0);}
          else{if(old.$1!=b||old.$2!=a)throw bad;paired.add(k);}
        }
        next.add((ids:out,uv:uv,slot:poly.slot));
      }
      final loop=d._capLoop(rim.values);
      final u=MeshUv.unit(sub(v[loop[1]],v[loop[0]])),w=MeshUv.cross(plane.n,u);
      final projected=loop.map((i)=>Offset(dot(sub(v[i],v[loop[0]]),u),dot(sub(v[i],v[loop[0]]),w))).toList();
      final lo=Offset(projected.map((q)=>q.dx).reduce(math.min),projected.map((q)=>q.dy).reduce(math.min)),hi=Offset(projected.map((q)=>q.dx).reduce(math.max),projected.map((q)=>q.dy).reduce(math.max));
      final extent=math.max(hi.dx-lo.dx,hi.dy-lo.dy);if(extent<=1e-8)throw bad;
      var area=0.0;for(var i=0;i<projected.length;i++){final a=projected[i],b=projected[(i+1)%projected.length];area+=a.dx*b.dy-a.dy*b.dx;}if(area<=1e-8)throw bad;
      next.add((ids:loop,uv:projected.map((q)=>(q-lo)/extent).toList(),slot:material));polys..clear()..addAll(next);applied++;
    }
    if(applied==0)throw bad;
    final used=polys.expand((x)=>x.ids).toSet().toList()..sort(),ids={for(var i=0;i<used.length;i++)used[i]:i};
    if(used.length>MeshDocument.maxVertices)throw bad;
    final f=<List<int>>[],partition=<List<int>>[],slots=<int>[],uv=d.uv==null?null:<Offset>[];
    for(final poly in polys){
      final g=<int>[],size=poly.ids.length;if(size-2>64)throw bad;
      // Prefer the legacy fan; rotate its anchor if a clipped polygon has
      // collinear boundary points. Preserve every shared boundary edge.
      var anchor=-1;
      for(var start=0;start<size;start++){
        var ok=true;for(var j=1;j+1<size;j++){
          final a=poly.ids[start],b=poly.ids[(start+j)%size],c=poly.ids[(start+j+1)%size],n=MeshUv.cross(sub(v[b],v[a]),sub(v[c],v[a]));
          if(dot(n,n)<=1e-12){ok=false;break;}
        }if(ok){anchor=start;break;}
      }
      if(anchor<0)throw const FormatException('ベベル面が細かすぎます。幅・セグメントを調整してください');
      for(var j=1;j+1<size;j++){
        if(f.length>=MeshDocument.maxFaces)throw bad;final b=(anchor+j)%size,c=(anchor+j+1)%size;
        g.add(f.length);f.add([ids[poly.ids[anchor]]!,ids[poly.ids[b]]!,ids[poly.ids[c]]!]);slots.add(poly.slot);uv?.addAll([poly.uv[anchor],poly.uv[b],poly.uv[c]]);
      }partition.add(g);
    }
    d._boundaries(f,closed:true);
    Map<(int,int),double> remapEdges(Map<(int,int),double> source,Set<(int,int)> consumed)=>{for(final k in source.keys)if(!consumed.contains(k))MeshWeights.key(ids[k.$1]!,ids[k.$2]!):source[k]!};
    Map<int,double> remapVertices(Map<int,double> source,Set<int> consumed)=>{for(final k in source.keys)if(!consumed.contains(k))ids[k]!:source[k]!};
    final marks=MeshWeights(edgeCrease:remapEdges(d.weights.edgeCrease,{}),vertexCrease:remapVertices(d.weights.vertexCrease,{}),edgeBevel:remapEdges(d.weights.edgeBevel,selectedEdges),vertexBevel:remapVertices(d.weights.vertexBevel,selectedVertices));
    return d.geometry(used.map((i)=>v[i]).toList(),f,assignments:slots,uvMapping:uv,logicalMapping:partition,weightMapping:marks);
  }
}
