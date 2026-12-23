part of 'mesh_editor.dart';

/// Fixed-topology local-space sculpt brush, port of StudioMeshSculptFix67.
/// Each stroke is transactional; geometry, UVs and material indices stay aligned.
enum SculptMaskFilter874{
  smooth('マスクを滑らかに'),sharpen('マスクをシャープに'),
  grow('マスクを拡張'),shrink('マスクを縮小');
  const SculptMaskFilter874(this.label);
  final String label;
}

/// Sculpt Mask > Filter. Iterations are Jacobi passes: no pass reads
/// values already written by that pass, regardless of vertex order.
List<double> sculptMaskFilter874(MeshDocument doc,List<double> mask,
    SculptMaskFilter874 kind,int iterations){
  if(iterations<1||iterations>100||mask.length!=doc.vertices.length||
      mask.any((v)=>!v.isFinite||v<0||v>1)){
    throw const FormatException('マスクまたは反復回数が無効です');
  }
  final neighbors=List.generate(mask.length,(_)=><int>[]);
  final topology=doc.logicalTopology;
  for(final e in doc.edges){
    if(topology.isHidden(e))continue;
    neighbors[e[0]].add(e[1]);neighbors[e[1]].add(e[0]);
  }
  var old=List<double>.of(mask);
  var next=List<double>.filled(mask.length,0);
  for(var pass=0;pass<iterations;pass++){
    for(var i=0;i<mask.length;i++){
      final near=neighbors[i],v=old[i];
      if(near.isEmpty){next[i]=v;continue;}
      switch(kind){
        case SculptMaskFilter874.grow:
          next[i]=near.fold<double>(v,(m,j)=>math.max(m,old[j]));
        case SculptMaskFilter874.shrink:
          next[i]=near.fold<double>(v,(m,j)=>math.min(m,old[j]));
        case SculptMaskFilter874.smooth:
        case SculptMaskFilter874.sharpen:
          final mean=near.fold<double>(0,(s,j)=>s+old[j])/near.length;
          next[i]=kind==SculptMaskFilter874.smooth?mean:
            (v+(v > .5 ? .05 : -.05)+(mean-v)*.5).clamp(0.0,1.0).toDouble();
      }
    }
    (old,next)=(next,old);
  }
  return List.unmodifiable(old);
}

enum SculptCavityMix875{
  mix('ミックス'),multiply('乗算'),divide('除算'),add('加算'),subtract('減算');
  const SculptCavityMix875(this.label);
  final String label;
}

double _mixSculptMask875(double old,double generated,double mixFactor,SculptCavityMix875 mode){
  final mixed=switch(mode){
    SculptCavityMix875.mix=>generated,
    SculptCavityMix875.multiply=>old*generated,
    SculptCavityMix875.divide=>generated>1e-5?old/generated:0.0,
    SculptCavityMix875.add=>old+generated,
    SculptCavityMix875.subtract=>old-generated
  };
  return (old+(mixed.clamp(0.0,1.0)-old)*mixFactor).clamp(0.0,1.0).toDouble();
}

/// Initialize sets through shared edges (Loose Parts) or material slots.
List<int> sculptInitializeFaceSets878(MeshDocument doc,List<int> sets,{
    required bool materials,Set<int>? visibleFaces}){
  if(sets.length!=doc.faces.length||sets.any((s)=>s<1))throw const FormatException('面セットが無効です');
  final n=sets.length,assigned=List<int>.of(sets);
  bool visible(int i)=>visibleFaces?.contains(i)??true;
  final reserved={for(var i=0;i<n;i++)if(!visible(i))sets[i]};
  var next=1;
  int available(){
    while(reserved.contains(next))next++;
    final id=next++;reserved.add(id);return id;
  }
  if(materials){
    final bySlot=<int,int>{};
    for(var i=0;i<n;i++){
      if(!visible(i))continue;
      final slot=doc.slotAt(i);
      assigned[i]=bySlot.putIfAbsent(slot,(){
        final id=slot+1;
        if(reserved.add(id))return id;
        return available();
      });
    }
  }else{
    final seen=List<bool>.filled(n,false),topology=doc.logicalTopology;
    for(var i=0;i<n;i++){
      if(seen[i]||!visible(i))continue;
      final id=available(),queue=[i];seen[i]=true;
      for(var j=0;j<queue.length;j++){
        final f=queue[j],v=doc.faces[f];assigned[f]=id;
        for(var k=0;k<3;k++){
          final edge=MeshLogicalTopology.key(v[k],v[(k+1)%3]);
          for(final neighbor in topology.incidence[edge]??const <int>[]){
            if(!seen[neighbor]&&visible(neighbor)){seen[neighbor]=true;queue.add(neighbor);}
          }
        }
      }
    }
  }
  return List.unmodifiable(assigned);
}

/// One simultaneous vertex-neighbor ring, computed per logical polygon.
/// At a three-way junction Shrink deterministically adopts the last adjacent
/// polygon in mesh order, using the snapshot rather than a just-edited label.
List<int> sculptResizeFaceSet878(MeshDocument doc,List<int> sets,int active,{
    required bool grow,Set<int>? visibleFaces}){
  if(sets.length!=doc.faces.length||sets.any((s)=>s<1)||!sets.contains(active)){
    throw const FormatException('面セットが無効です');
  }
  final groups=doc.logicalTopology.groups.toList()
    ..sort((a,b)=>a.triangles.first.compareTo(b.triangles.first));
  final byVert=List.generate(doc.vertices.length,(_)=><int>[]);
  final corners=<List<int>>[];
  for(var i=0;i<groups.length;i++){
    final v=groups[i].triangles.expand((t)=>doc.faces[t]).toSet().toList();corners.add(v);
    for(final j in v)byVert[j].add(i);
  }
  final result=List<int>.of(sets);
  for(var i=0;i<groups.length;i++){
    final faces=groups[i].triangles,old=sets[faces.first];
    if(!faces.every((t)=>sets[t]==old&&(visibleFaces?.contains(t)??true)))continue;
    if(grow==(old==active))continue;
    var candidate=-1;
    for(final v in corners[i]){
      for(final neighbor in byVert[v]){
        if(neighbor==i)continue;
        final label=sets[groups[neighbor].triangles.first];
        if(grow?label==active:label!=active){candidate=math.max(candidate,neighbor);}
      }
    }
    if(candidate<0)continue;
    final label=grow?active:sets[groups[candidate].triangles.first];
    for(final t in faces)result[t]=label;
  }
  return List.unmodifiable(result);
}

/// Assign every triangle of a qualifying logical polygon to the same set.
List<int> sculptFaceSetsFromMask877(MeshDocument doc,List<int> sets,List<double> mask,{Set<int>? visibleFaces}){
  if(sets.length!=doc.faces.length||sets.any((i)=>i<1||i>=0x40000000)||
      mask.length!=doc.vertices.length||mask.any((v)=>!v.isFinite||v<0||v>1)){
    throw const FormatException('面セットまたはマスクが無効です');
  }
  final next=sets.reduce(math.max)+1,result=List<int>.of(sets);
  for(final polygon in doc.logicalTopology.groups){
    if(polygon.triangles.every((i)=>visibleFaces?.contains(i)??true)&&polygon.triangles.any((i)=>doc.faces[i].any((v)=>mask[v]>.5))){
      for(final i in polygon.triangles)result[i]=next;
    }
  }
  return List.unmodifiable(result);
}

/// Mesh boundary seeds are the endpoints of single-face edges. Spread the
/// original Blender-style squared falloff by topological rings, not 3D
/// distance; a nearby disconnected surface is never reached by the brush.
List<double> sculptBoundaryMask876(MeshDocument doc,List<double> mask,{
    int steps=1,double mixFactor=1,SculptCavityMix875 mode=SculptCavityMix875.mix,List<int>? faceSets}){
  final n=doc.vertices.length;
  if(mask.length!=n||mask.any((v)=>!v.isFinite||v<0||v>1)||steps<1||steps>20||
     !mixFactor.isFinite||mixFactor<0||mixFactor>1){
    throw const FormatException('境界マスクの設定が範囲外です');
  }
  if(faceSets!=null&&(faceSets.length!=doc.faces.length||faceSets.any((i)=>i<1))){
    throw const FormatException('面セットが無効です');
  }
  if(mixFactor==0)return List.unmodifiable(mask);
  final topology=doc.logicalTopology;
  final neighbors=List.generate(n,(_)=><int>[]);
  final depth=List<int>.filled(n,-1),queue=<int>[];
  for(final e in doc.edges){
    if(topology.isHidden(e))continue;
    final a=e[0],b=e[1];
    neighbors[a].add(b);neighbors[b].add(a);
    if(faceSets==null&&topology.incidence[MeshLogicalTopology.key(a,b)]?.length==1){
      for(final i in e){if(depth[i]<0){depth[i]=0;queue.add(i);}}
    }
  }
  if(faceSets!=null){
    final first=List<int>.filled(n,0);
    for(var i=0;i<faceSets.length;i++){for(final j in doc.faces[i]){
      final label=faceSets[i];
      if(first[j]==0){first[j]=label;}
      else if(first[j]!=label&&depth[j]<0){depth[j]=0;queue.add(j);}
    }}
  }
  for(var head=0;head<queue.length;head++){
    final i=queue[head],next=depth[i]+1;
    if(next>=steps)continue;
    for(final j in neighbors[i]){if(depth[j]<0){depth[j]=next;queue.add(j);}}
  }
  return List.unmodifiable(List<double>.generate(n,(i){
    final p=depth[i]<0?0.0:1-depth[i]/steps;
    return _mixSculptMask875(mask[i],p*p,mixFactor,mode);
  }));
}

/// Outer-vs-inner ring centroids and a signed normal projection, as in
/// Blender's base-mesh Mask From Cavity. The result is a session mask.
List<double> sculptCavityMask875(MeshDocument doc,List<double> mask,{
    double strength=.5,int blur=2,bool invert=false,double mixFactor=1,
    SculptCavityMix875 mode=SculptCavityMix875.mix}){
  final p=doc.vertices,n=p.length;
  if(mask.length!=n||mask.any((v)=>!v.isFinite||v<0||v>1)||
     !strength.isFinite||strength<0||strength>5||blur<0||blur>25||
     !mixFactor.isFinite||mixFactor<0||mixFactor>1){
    throw const FormatException('くぼみマスクの設定が範囲外です');
  }
  if(mixFactor==0)return List.unmodifiable(mask);
  final topology=doc.logicalTopology;
  final neighbors=List.generate(n,(_)=><int>[]);
  for(final e in doc.edges){
    if(topology.isHidden(e))continue;
    neighbors[e[0]].add(e[1]);neighbors[e[1]].add(e[0]);
  }
  final normals=List.generate(n,(_)=>[0.0,0.0,0.0]);
  for(final f in doc.faces){
    final a=MeshDocument.normal(p,f);
    for(final i in f){for(var k=0;k<3;k++){normals[i][k]+=a[k];}}
  }
  for(var i=0;i<n;i++)normals[i]=MeshSculpt.unit(normals[i]);
  final queued=List<int>.filled(n,0),ranks=List<int>.filled(n,0),visited=List<int>.filled(n,-1);
  final radius=blur+1;
  return List.unmodifiable(List<double>.generate(n,(i){
    final center=p[i],all=[0.0,0.0,0.0],inside=[0.0,0.0,0.0],normal=[0.0,0.0,0.0];
    var tail=1,inner=0,distance=0.0;
    queued[0]=i;ranks[0]=0;visited[i]=i;
    for(var head=0;head<tail;head++){
      final j=queued[head],depth=ranks[head],v=p[j];
      final x=v[0]-center[0],y=v[1]-center[1],z=v[2]-center[2];
      distance+=math.sqrt(x*x+y*y+z*z);
      for(var k=0;k<3;k++)all[k]+=v[k];
      if(depth>=radius)continue;
      inner++;
      for(var k=0;k<3;k++){inside[k]+=v[k];normal[k]+=normals[j][k];}
      for(final nb in neighbors[j]){
        if(visited[nb]==i)continue;
        visited[nb]=i;queued[tail]=nb;ranks[tail]=depth+1;tail++;
      }
    }
    var cavity=0.0;
    if(tail>inner&&distance>1e-12){
      final unit=MeshDocument.unit(normal,normals[i]);
      final delta=List.generate(3,(k)=>all[k]/tail-inside[k]/inner);
      cavity=MeshDocument.dot(delta,unit)/(distance/tail);
    }
    // Automasking returns strength applied to the brush, while Mask From
    // Cavity displays and protects its complement as a stored mask.
    final factor=(.5+25*strength*cavity).clamp(0.0,1.0).toDouble();
    return _mixSculptMask875(mask[i],invert?factor:1-factor,mixFactor,mode);
  }));
}

enum MeshSculptMode { draw, subtract, smooth, flatten, pinch, grab, clay, claySub }
class MeshSculpt {
  MeshSculpt(this.source,{this.visibleFaces877}):neighbors=List.generate(source.vertices.length,(_)=><int>{}){
    if(source.hasModifiers)throw const FormatException('先にモディファイアを適用または解除してください');
    for(var i=0;i<source.faces.length;i++){
      if(!visible877(i))continue;
      final f=source.faces[i];for(var j=0;j<3;j++){neighbors[f[j]].add(f[(j+1)%3]);neighbors[f[j]].add(f[(j+2)%3]);}
    }
  }
  final MeshDocument source;
  final Set<int>? visibleFaces877;
  bool visible877(int face)=>visibleFaces877?.contains(face)??true;
  int? faceAt877(MeshView view,Size size,Offset point)=>_pick(source.vertices,view,size,point)?.$1;
  final List<Set<int>> neighbors;
  static double dot(List<double> a,List<double> b)=>MeshDocument.dot(a,b);
  static List<double> sub(List<double> a,List<double> b)=>MeshUv.sub(a,b);
  static List<double> reflect(List<double> p,int mask)=>List.generate(3,(i)=>(mask&(1<<i))!=0?-p[i]:p[i]);
  static double distance2(List<double> a,List<double> b){final d=sub(a,b);return dot(d,d);}
  static List<double> unit(List<double> n)=>MeshDocument.unit(n,[0,0,0]);
  static void validate(double radius,double strength,int symmetry){if(!radius.isFinite||radius<.05||radius>2||!strength.isFinite||strength<0||strength>1||symmetry<0||symmetry>7)throw const FormatException('スカルプト設定不正');}
  /// Immutable candidate, seeded at the hit triangle. Reflect brush, not mesh.
  List<List<double>> _dab(List<List<double>> p,int face,List<double> center,MeshSculptMode mode,double radius,double strength,int symmetry,{List<double>? mask,bool? paintMask,List<double>? grabDelta}){
    if(strength==0||!visible877(face))return p;
    final normals=List.generate(p.length,(_)=>[0.0,0.0,0.0]);
    for(var face=0;face<source.faces.length;face++){if(!visible877(face))continue;final f=source.faces[face],n=MeshDocument.normal(p,f);for(final i in f){for(var k=0;k<3;k++){normals[i][k]+=n[k];}}}
    for(var i=0;i<p.length;i++){normals[i]=unit(normals[i]);}
    final hitNormal=unit(MeshDocument.normal(p,source.faces[face])),r2=radius*radius;
    final weights=List<double>.filled(p.length,0),centers=List<List<double>?>.filled(p.length,null),planes=List<List<double>?>.filled(p.length,null),mirror=List<int>.filled(p.length,0);
    for(var mask=0;mask<8;mask++){
      if((mask&symmetry)!=mask)continue;
      final c=reflect(center,mask),n=reflect(hitNormal,mask);
      bool eligible(int i)=>distance2(p[i],c)<r2&&dot(normals[i],n)>.05;
      int? seed;var nearest=r2;
      for(final i in (mask==0?source.faces[face]:Iterable<int>.generate(p.length))){final d=distance2(p[i],c);if(d<nearest&&eligible(i)){nearest=d;seed=i;}}
      if(seed==null)continue;
      final queue=<int>[seed],visited=<int>{seed};
      for(var q=0;q<queue.length;q++){
        final i=queue[q],t=1-math.sqrt(distance2(p[i],c))/radius,w=t*t*(3-2*t);
        if(w>weights[i]){weights[i]=w;centers[i]=c;planes[i]=n;mirror[i]=mask;}
        for(final j in neighbors[i]){if(!visited.contains(j)&&eligible(j)){visited.add(j);queue.add(j);}}
      }
    }
    if(paintMask!=null){
      for(var i=0;i<weights.length;i++){
        final w=weights[i]*strength;
        final old=mask![i];
        mask[i]=paintMask?old+(1-old)*w:old*(1-w);
      }
      return p;
    }
    final out=List.generate(p.length,(i){final v=p[i],w=weights[i]*strength*(1-(mask?[i]??0));if(w<=0)return List<double>.of(v);final c=centers[i]!,n=planes[i]!;
      List<double> delta;
      switch(mode){
        case MeshSculptMode.draw: case MeshSculptMode.subtract:
          delta=normals[i].map((x)=>x*radius*.12*w*(mode==MeshSculptMode.draw?1:-1)).toList();break;
        case MeshSculptMode.clay: case MeshSculptMode.claySub:
          final sign=mode==MeshSculptMode.clay?1.0:-1.0;
          final distance=dot(sub(v,c),n)*sign;
          // Build or carve toward an offset of the local tangent plane;
          // unlike Draw, vertices already past the target are untouched.
          final amount=(radius*.16-distance).clamp(0.0,radius*.22)*w*.65;
          delta=n.map((x)=>x*amount*sign).toList();break;
        case MeshSculptMode.smooth:
          delta=List.generate(3,(k)=>(neighbors[i].fold<double>(0,(s,j)=>s+p[j][k])/neighbors[i].length-v[k])*w*.35);break;
        case MeshSculptMode.flatten:
          final d=dot(sub(v,c),n);delta=n.map((x)=>-x*d*w*.5).toList();break;
        case MeshSculptMode.grab:
          if(grabDelta==null)return List<double>.of(v);
          delta=reflect(grabDelta,mirror[i]).map((x)=>x*w).toList();
          break;
        case MeshSculptMode.pinch:
          final d=sub(c,v),z=dot(d,n);delta=List.generate(3,(k)=>(d[k]-n[k]*z)*w*.25);break;
      }
      return List.generate(3,(k)=>(symmetry&(1<<k))!=0&&v[k].abs()<1e-6?v[k]:v[k]+delta[k]);
    });
    if(out.any((v)=>v.any((x)=>!x.isFinite||x< -4||x>4)))throw const FormatException('頂点座標上限を超えます');
    for(final f in source.faces){final a=MeshDocument.normal(p,f),b=MeshDocument.normal(out,f);if(dot(a,b)<=0||dot(b,b)<=1e-12)throw const FormatException('面が反転・退化します。強度を下げてください');}
    return out;
  }
  MeshDocument _finish(List<List<double>> p)=>List.generate(p.length,(i)=>distance2(p[i],source.vertices[i])).every((d)=>d==0)?source:source.geometry(p,source.faces);
  MeshDocument dab(int face,List<double> center,{required MeshSculptMode mode,double radius=.5,double strength=.5,int symmetry=0}){
    validate(radius,strength,symmetry);if(face<0||face>=source.faces.length||center.length!=3||center.any((x)=>!x.isFinite))throw const FormatException('表面位置不正');
    return _finish(_dab(source.vertices,face,center,mode,radius,strength,symmetry));
  }
  /// Pick current candidate geometry (not stale initial depth) for each dab.
  (int,List<double>)? _pick(List<List<double>> p,MeshView view,Size size,Offset at){
    if(!(Offset.zero&size).contains(at))return null;
    final camera=p.map((v)=>view.transform(source.transform(v))).toList(),screen=camera.map((v)=>view.project(v,size)).toList();
    double depth=double.negativeInfinity;(int,List<double>)? hit;
    for(var i=0;i<source.faces.length;i++){if(!visible877(i))continue;final f=source.faces[i],a=screen[f[0]],b=screen[f[1]],c=screen[f[2]],den=MeshKnife.cross(a,b,c);if(den.abs()<1e-8)continue;
      final w=[MeshKnife.cross(at,b,c)/den,MeshKnife.cross(a,at,c)/den,MeshKnife.cross(a,b,at)/den];if(w.any((x)=>x< -1e-7||x>1+1e-7))continue;
      final z=List.generate(3,(j)=>camera[f[j]][2]*w[j]).fold<double>(0,(s,x)=>s+x);if(z<=depth)continue;depth=z;
      hit=(i,List.generate(3,(k)=>List.generate(3,(j)=>p[f[j]][k]*w[j]).fold<double>(0,(s,x)=>s+x)));
    }return hit;
  }
  MeshDocument stroke(MeshView view,Size size,List<(Offset,double)> points,{required MeshSculptMode mode,double radius=.5,double strength=.5,int symmetry=0,bool pressure=true,List<double>? mask}){
    return _finish(_stroke873(view,size,points,mode:mode,radius:radius,strength:strength,symmetry:symmetry,pressure:pressure,mask:mask));
  }
  List<double> maskStroke873(MeshView view,Size size,List<(Offset,double)> points,List<double> mask,{required bool paint,double radius=.5,double strength=.5,int symmetry=0,bool pressure=true}){
    final result=List<double>.of(mask);
    _stroke873(view,size,points,mode:MeshSculptMode.draw,radius:radius,strength:strength,symmetry:symmetry,pressure:pressure,mask:result,paintMask:paint);
    return List.unmodifiable(result);
  }
  List<List<double>> _stroke873(MeshView view,Size size,List<(Offset,double)> points,{required MeshSculptMode mode,required double radius,required double strength,required int symmetry,required bool pressure,List<double>? mask,bool? paintMask}){
    validate(radius,strength,symmetry);
    if(mask!=null&&(mask.length!=source.vertices.length||mask.any((x)=>!x.isFinite||x<0||x>1)))throw const FormatException('マスクデータが無効です');
    if(size.isEmpty||!size.width.isFinite||!size.height.isFinite||points.isEmpty||points.length>2048||points.any((p)=>!p.$1.dx.isFinite||!p.$1.dy.isFinite||!p.$2.isFinite||p.$2<0||p.$2>1))throw const FormatException('ストローク入力不正');
    if(mode==MeshSculptMode.grab){
      final from=points.first,to=points.last;
      if(from.$1==to.$1||strength==0||pressure&&from.$2==0)return source.vertices;
      final seed=_pick(source.vertices,view,size,from.$1);
      if(seed==null)return source.vertices;
      final scale=92*math.min(size.width/960,size.height/540)*view.zoom;
      if(scale<=1e-8||!scale.isFinite)throw const FormatException('ビュー倍率が無効です');
      final cursor=to.$1-from.$1,screen=[cursor.dx/scale,-cursor.dy/scale,0.0];
      List<double> axis(int i)=>view.transform(source.transform(List.generate(3,(j)=>i==j?1.0:0.0)));
      final u=axis(0),v=axis(1),w=axis(2);
      final x=MeshUv.cross(v,w),y=MeshUv.cross(w,u),z=MeshUv.cross(u,v);
      final det=dot(u,x);
      if(det.abs()<1e-10)throw const FormatException('オブジェクトの拡縮が無効です');
      final delta=[dot(screen,x)/det,dot(screen,y)/det,dot(screen,z)/det];
      // One start footprint and total translation; path/event rate does not
      // change the captured vertices, even after the pointer leaves the mesh.
      return _dab(source.vertices,seed.$1,seed.$2,mode,radius,
        strength*(pressure?from.$2:1),symmetry,mask:mask,grabDelta:delta);
    }
    var p=source.vertices;int dabs=0;
    void sample(Offset at,double force){if(++dabs>128||dabs*(source.faces.length*4+source.vertices.length*8)>6000000)throw const FormatException('スカルプト計算上限：ストロークを短くしてください');if(pressure&&force==0)return;final hit=_pick(p,view,size,at);if(hit!=null)p=_dab(p,hit.$1,hit.$2,mode,radius,strength*(pressure?force:1),symmetry,mask:mask,paintMask:paintMask);}
    // Uniform distance resampling across input events, independent of event rate.
    final spacing=6.0;var remaining=spacing,prev=points.first;sample(prev.$1,prev.$2);
    for(final next in points.skip(1)){final delta=next.$1-prev.$1,len=delta.distance;if(!len.isFinite)throw const FormatException('ストローク距離不正');var along=remaining;while(along<=len){final t=along/len;sample(prev.$1+delta*t,prev.$2+(next.$2-prev.$2)*t);along+=spacing;}remaining=along-len;prev=next;}
    return p;
  }
}

/// Direction uses the object's local axes, like Blender's Sculpt Symmetry
/// panel; the chosen half replaces the other half around the local origin.
/// Cut intersections and mirrored boundary vertices are shared, not doubled.
class MeshSculptSymmetrize872 {
  static MeshDocument apply(MeshDocument source,int axis,int side,double tolerance){
    if(axis<0||axis>2||(side!=1&&side!=-1)||!tolerance.isFinite||tolerance<0||tolerance>.1){
      throw const FormatException('方向または結合距離が範囲外です');
    }
    if(source.hasModifiers||source.skin!=null||source.shapeKeys852.isNotEmpty||
        source.curveRecipe!=null||source.uvSeams.isNotEmpty||!source.weights.isEmpty){
      throw const FormatException('スキン・シェイプキー・カーブ・UVシーム・メッシュウェイト・モディファイア付きは未対応です');
    }
    final snapped=[for(final p in source.vertices)
      [for(var i=0;i<3;i++) i==axis&&p[i].abs()<=tolerance?0.0:p[i]]];
    for(var i=0;i<source.faces.length;i++){
      final f=source.faces[i],old=MeshDocument.normal(source.vertices,f),now=MeshDocument.normal(snapped,f);
      if(MeshDocument.dot(old,now)<=0||MeshDocument.dot(now,now)<=1e-12){
        throw const FormatException('結合距離を小さくしてください。面がつぶれるか反転します');
      }
    }
    final half=source.geometry(snapped,source.faces).bisect(axis,0,side);
    if(!half.vertices.any((p)=>side*p[axis]>0)){
      throw const FormatException('指定側にコピー元のメッシュがありません');
    }
    final v=[for(final p in half.vertices)List<double>.of(p)];
    final f=[for(final p in half.faces)List<int>.of(p)];
    final material=List<int>.generate(f.length,half.slotAt),uv=half.uv==null?null:List<Offset>.of(half.uv!);
    final reflected=<int,int>{};
    int mirror(int i)=>reflected.putIfAbsent(i,(){
      if(v[i][axis]==0)return i;
      if(v.length>=MeshDocument.maxVertices)throw const FormatException('対称化後の頂点数が上限を超えます');
      final q=List<double>.of(v[i]);q[axis]=-q[axis];v.add(q);return v.length-1;
    });
    for(var i=0;i<half.faces.length;i++){
      final t=half.faces[i];
      if(t.every((j)=>v[j][axis]==0))continue;
      if(f.length>=MeshDocument.maxFaces)throw const FormatException('対称化後の面数が上限を超えます');
      f.add([mirror(t[0]),mirror(t[2]),mirror(t[1])]);material.add(half.slotAt(i));
      if(uv!=null)uv.addAll([half.uv![3*i],half.uv![3*i+2],half.uv![3*i+1]]);
    }
    source._boundaries(f);
    return source.geometry(v,f,assignments:material,uvMapping:uv);
  }
}

/// Embeds exactly the same transactional sculpt editor and document as the modal.
class NomadSculptWorkspace893 extends StatelessWidget {
  const NomadSculptWorkspace893({super.key,required this.source,required this.initialView,
    required this.onApply, this.enabled=true,this.guard,this.onUndo,this.onRedo});
  final MeshDocument source;
  final MeshView initialView;
  final Future<void> Function(MeshDocument) onApply;
  final bool enabled;
  final Object? guard;
  final VoidCallback? onUndo,onRedo;
  @override Widget build(BuildContext context)=>_MeshSculptDialog(source,initialView,
    nomad893:true,enabled893:enabled,onApply893:onApply,guard893:guard,onUndo893:onUndo,onRedo893:onRedo);
}

class _MeshSculptDialog extends StatefulWidget{
  const _MeshSculptDialog(this.source,this.initialView,{this.nomad893=false,this.enabled893=true,this.onApply893,this.guard893,this.onUndo893,this.onRedo893});
  final MeshDocument source;final MeshView initialView;
  final bool nomad893,enabled893;
  final Object? guard893;
  final VoidCallback? onUndo893,onRedo893;
  final Future<void> Function(MeshDocument)? onApply893;
  @override State<_MeshSculptDialog> createState()=>_MeshSculptDialogState();
}
class _MeshSculptDialogState extends State<_MeshSculptDialog>{
  late MeshDocument preview=widget.source;late MeshView view=widget.initialView;
  @override void didUpdateWidget(covariant _MeshSculptDialog oldWidget){
    super.didUpdateWidget(oldWidget);
    if(widget.nomad893&&!identical(oldWidget.source,widget.source)){
      preview=widget.source;committed893=null;
      mask873=preview.editableMask898;
      faceSets877=List.filled(preview.faces.length,1,growable:false);
      liveGrab880=null;pointer=null;strokeSize=null;backgroundOrbit893=false;
      touches893.clear();multitouch893=false;points.clear();undo.clear();redo.clear();error='';
    }
  }
  late List<double> mask873=preview.editableMask898;
  bool? paintMask873;
  late List<int> faceSets877=List.filled(preview.faces.length,1,growable:false);
  int? isolated877;
  bool pickIsolate877=false;
  String? pickResize878;
  Set<int> hidden879=const {};
  bool pickHide879=false;
  (Offset,Size)? hover879;
  final focus879=FocusNode(debugLabel:'Sculpt face-set visibility');

  Set<int>? get visible877=>isolated877==null&&hidden879.isEmpty?null:{
    for(var i=0;i<faceSets877.length;i++)
      if((isolated877==null||faceSets877[i]==isolated877)&&!hidden879.contains(faceSets877[i]))i
  };
  Set<int> get hiddenEffective879=>{...hidden879,
    if(isolated877!=null)for(final id in faceSets877)if(id!=isolated877)id
  };
  void visibility879(Set<int> hidden,int? isolated){
    if(isolated==isolated877&&hidden.length==hidden879.length&&hidden.containsAll(hidden879))return;
    push(undo);hidden879=Set.unmodifiable(hidden);isolated877=isolated;redo.clear();error='';
  }
  void hideFace879(int label)=>visibility879({...hiddenEffective879,label},null);
  void invertVisible879()=>visibility879(faceSets877.toSet().difference(hiddenEffective879),null);
  KeyEventResult visibilityKeys879(FocusNode _,KeyEvent event){
    if(event.logicalKey!=LogicalKeyboardKey.keyH||pointer!=null)return KeyEventResult.ignored;
    final keys=HardwareKeyboard.instance;
    if(keys.isControlPressed||keys.isMetaPressed||keys.isAltPressed&&keys.isShiftPressed||
        (hover879==null&&!keys.isAltPressed&&!(keys.isShiftPressed&&hiddenEffective879.isNotEmpty))){
      return KeyEventResult.ignored;
    }
    if(event is KeyDownEvent){
      setState((){
        pickHide879=false;pickIsolate877=false;pickResize878=null;
        if(keys.isAltPressed||keys.isShiftPressed&&hiddenEffective879.isNotEmpty){
          visibility879({},null);return;
        }
        final (point,size)=hover879!;
        final face=MeshSculpt(preview,visibleFaces877:visible877).faceAt877(view,size,point);
        if(face==null)return;
        final label=faceSets877[face];
        if(keys.isShiftPressed){
          if(faceSets877.any((i)=>i!=label))visibility879({},label);
        }else{
          hideFace879(label);
        }
      });
    }
    return KeyEventResult.handled;
  }
  @override void dispose(){focus879.dispose();super.dispose();}
  final undo=<(MeshDocument,List<double>,List<int>,int?,Set<int>)>[],redo=<(MeshDocument,List<double>,List<int>,int?,Set<int>)>[],points=<(Offset,double)>[];
  Future<void> faceMenu877(String action)async{
    if(pointer!=null)return;
    if(action=='init878'){
      final category=await showDialog<String>(context:context,builder:(ctx)=>SimpleDialog(
        title: Text(avsMessage822(context,'gui.d8da6911efe7adb2')),
        children:[
          SimpleDialogOption(onPressed:()=>Navigator.pop(ctx,'loose'),child: Text(avsMessage822(context,'gui.55679956910784bd'))),
          SimpleDialogOption(onPressed:()=>Navigator.pop(ctx,'material'),child: Text(avsMessage822(context,'gui.1ec9de77397871ad'))),
          SimpleDialogOption(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),
        ]));
      if(category==null||!mounted||pointer!=null)return;
      setState((){
        final next=sculptInitializeFaceSets878(preview,faceSets877,materials:category=='material',visibleFaces:visible877);
        if(List.generate(next.length,(i)=>faceSets877[i]!=next[i]).any((v)=>v)){
          push(undo);faceSets877=next;
          if(!next.contains(isolated877))isolated877=null;
          redo.clear();
        }
        pickIsolate877=false;pickHide879=false;pickResize878=null;error='';
      });
      return;
    }
    setState((){
      pickHide879=false;
      if(action=='grow878'||action=='shrink878'){
        pickResize878=pickResize878==action?null:action;
        pickIsolate877=false;error='';return;
      }
      pickResize878=null;
      if(action=='isolate'){pickIsolate877=!pickIsolate877;return;}
      pickIsolate877=false;
      if(action=='all'){visibility879({},null);return;}
      if(action=='toggle879'){
        if(hiddenEffective879.isNotEmpty){visibility879({},null);}
        else {pickIsolate877=true;}
        return;
      }
      if(action=='hide879'){pickHide879=true;return;}
      if(action=='invert879'){invertVisible879();return;}
      final next=sculptFaceSetsFromMask877(preview,faceSets877,mask873,visibleFaces:visible877);
      if(List.generate(next.length,(i)=>faceSets877[i]==next[i]).every((v)=>v)){
        error='0.5を超えるマスクを塗った面がありません';return;
      }
      push(undo);faceSets877=next;isolated877=null;hidden879=const {};redo.clear();error='';
    });
  }
  void setMask873(List<double> next){
    if(mask873.length==next.length&&List.generate(next.length,(i)=>mask873[i]==next[i]).every((same)=>same))return;
    final updated=widget.nomad893?preview.withSculptMask898(next):preview;
    push(undo);preview=updated;mask873=List.unmodifiable(next);redo.clear();
  }
  Future<void> maskMenu873(String action)async{
    if(pointer!=null)return;
    if(action=='boundary876'||action=='faceboundary877'){
      final useSets=action=='faceboundary877';
      var mode=SculptCavityMix875.mix;
      double mix=1;
      int steps=1;
      final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>
        StatefulBuilder(builder:(context,update)=>AlertDialog(
          title:Text(useSets?avsMessage822(context,'gui.4ac279389dc12617'):avsMessage822(context,'gui.1d6ae64b3c01b00c')),
          content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
            DropdownButton<SculptCavityMix875>(value:mode,onChanged:(v)=>update(()=>mode=v!),
              items:[for(final m in SculptCavityMix875.values)DropdownMenuItem(value:m,child:Text(m.label))]),
            Text(avsMessage822(context,'gui.73c91f8491cb5554')+mix.toStringAsFixed(2)),
            Slider(value:mix,max:1,divisions:100,onChanged:(v)=>update(()=>mix=v)),
            Text(avsMessage822(context,'gui.c0cf10d3f49adccd')+steps.toString()),
            Slider(value:steps.toDouble(),min:1,max:20,divisions:19,onChanged:(v)=>update(()=>steps=v.round())),
            Text(useSets?avsMessage822(context,'gui.3434f4266536d00c'):avsMessage822(context,'gui.d3a2e2a39f1ab35c'))
          ])),
          actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),
            FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.1f53082835bae518')))])));
      if(confirmed!=true||!mounted||pointer!=null)return;
      setState((){
        setMask873(sculptBoundaryMask876(preview,mask873,steps:steps,mixFactor:mix,mode:mode,faceSets:useSets?faceSets877:null));
        error='';
      });
      return;
    }
    if(action=='cavity875'){
      double mix=1,contrast=.5;
      int blur=2;
      bool invert=false;
      var mode=SculptCavityMix875.mix;
      final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>
        StatefulBuilder(builder:(context,update)=>AlertDialog(
          title: Text(avsMessage822(context,'gui.67ee920417e42b5a')),
          content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
            DropdownButton<SculptCavityMix875>(value:mode,onChanged:(v)=>update(()=>mode=v!),
              items:[for(final m in SculptCavityMix875.values)DropdownMenuItem(value:m,child:Text(m.label))]),
            Text(avsMessage822(context,'gui.73c91f8491cb5554')+mix.toStringAsFixed(2)),
            Slider(value:mix,max:1,divisions:100,onChanged:(v)=>update(()=>mix=v)),
            Text(avsMessage822(context,'gui.f0ef3135408cd13f')+contrast.toStringAsFixed(2)),
            Slider(value:contrast,max:5,divisions:100,onChanged:(v)=>update(()=>contrast=v)),
            Text(avsMessage822(context,'gui.eedc6f0d6af61e82')+blur.toString()),
            Slider(value:blur.toDouble(),max:25,divisions:25,onChanged:(v)=>update(()=>blur=v.round())),
            SwitchListTile(title: Text(avsMessage822(context,'gui.3db1541871005637')),value:invert,onChanged:(v)=>update(()=>invert=v))
          ])),
          actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),
            FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.1f53082835bae518')))])));
      if(confirmed!=true||!mounted||pointer!=null)return;
      setState((){
        setMask873(sculptCavityMask875(preview,mask873,strength:contrast,blur:blur,invert:invert,
          mixFactor:mix,mode:mode));
        error='';
      });
      return;
    }
    final filter=SculptMaskFilter874.values.where((f)=>f.name==action).firstOrNull;
    if(filter!=null){
      int count=1;
      final iterations=await showDialog<int>(context:context,builder:(ctx)=>
        StatefulBuilder(builder:(context,update)=>AlertDialog(
          title:Text(filter.label),
          content:Column(mainAxisSize:MainAxisSize.min,children:[
            Text(avsMessage822(context,'gui.bc378ba2ce13b9ec')+count.toString()),
            Slider(value:count.toDouble(),min:1,max:100,divisions:99,
              label:count.toString(),onChanged:(v)=>update(()=>count=v.round()))
          ]),
          actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),
            FilledButton(onPressed:()=>Navigator.pop(ctx,count),child: Text(avsMessage822(context,'gui.428fb50814fd9a4f')))])));
      if(iterations==null||!mounted||pointer!=null)return;
      setState((){
        setMask873(sculptMaskFilter874(preview,mask873,filter,iterations));
        error='';
      });
      return;
    }
    setState((){
      setMask873([for(final v in mask873) switch(action){'fill'=>1.0,'clear'=>0.0,_=>1-v}]);
      error='';
    });
  }
  late MeshSculptMode mode=widget.nomad893?MeshSculptMode.clay:MeshSculptMode.draw;double radius=.5,strength=.5;int symmetry=0;bool pressure=true,orbit=false;int? pointer;Size? strokeSize;String error='';
  MeshDocument? liveGrab880;
  bool get grabbing880=>!orbit&&paintMask873==null&&mode==MeshSculptMode.grab;
  void updateGrab880(){
    try{
      liveGrab880=MeshSculpt(preview,visibleFaces877:visible877).stroke(view,strokeSize!,points,
        mode:MeshSculptMode.grab,radius:radius,strength:strength,symmetry:symmetry,pressure:pressure,mask:mask873);
      error='';
    }on FormatException catch(e){liveGrab880=null;error=e.message;}
  }
  int symDirection872=0;
  double mergeTolerance872=.0001;
  void symmetrize872(){
    if(pointer!=null)return;
    setState((){
      try{
        final unit=modelingAxisVector(symDirection872~/2);
        final axis=unit.indexWhere((v)=>v!=0);
        final next=MeshSculptSymmetrize872.apply(preview,axis,
          (symDirection872.isEven?-1:1)*unit[axis].toInt(),mergeTolerance872);
        if(jsonEncode(next.toJson())!=jsonEncode(preview.toJson())){
          push(undo);preview=next;mask873=List.filled(next.vertices.length,0.0,growable:false);faceSets877=List.filled(next.faces.length,1,growable:false);isolated877=null;hidden879=const {};pickIsolate877=false;pickHide879=false;pickResize878=null;redo.clear();
        }
        error='';
      }on FormatException catch(e){error=e.message;}
    });
  }
  Widget symPanel872(bool busy)=>ExpansionTile(
    title: Text(avsMessage822(context,'gui.21505136d544b53e')),
    tilePadding:const EdgeInsets.symmetric(horizontal:6),
    visualDensity:VisualDensity.compact,
    children:[Wrap(spacing:12,crossAxisAlignment:WrapCrossAlignment.center,children:[
       Text(avsMessage822(context,'gui.91103926c84faa84')),
      DropdownButton<int>(value:symDirection872,onChanged:busy?null:(n)=>setState(()=>symDirection872=n!),
        items:[for(var i=0;i<6;i++)DropdownMenuItem(value:i,child:Text('${i.isEven?'−':'+'}${'XYZ'[i~/2]} → ${i.isEven?'+':'−'}${'XYZ'[i~/2]}'))]),
       Text(avsMessage822(context,'gui.d67a9a79d008c115')),
      SizedBox(width:140,child:Slider(value:mergeTolerance872,min:0,max:.01,divisions:100,
        onChanged:busy?null:(n)=>setState(()=>mergeTolerance872=n))),
      Text(mergeTolerance872.toStringAsFixed(4)),
      OutlinedButton(onPressed:busy?null:symmetrize872,child: Text(avsMessage822(context,'gui.85aed84502814ee2')))
    ])]);
  double force(PointerEvent e){if(e.kind!=ui.PointerDeviceKind.stylus&&e.kind!=ui.PointerDeviceKind.invertedStylus)return 1;final span=e.pressureMax-e.pressureMin;return span>1e-6?((e.pressure-e.pressureMin)/span).clamp(0.0,1.0).toDouble():1;}
  void push(List<(MeshDocument,List<double>,List<int>,int?,Set<int>)> list){list.add((preview,List.unmodifiable(mask873),List.unmodifiable(faceSets877),isolated877,Set.unmodifiable(hidden879)));while(list.length>8)list.removeAt(0);}
  void step(List<(MeshDocument,List<double>,List<int>,int?,Set<int>)> from,List<(MeshDocument,List<double>,List<int>,int?,Set<int>)> to){
    if(pointer!=null||from.isEmpty)return;
    setState((){push(to);final (mesh,mask,sets,isolated,hidden)=from.removeLast();preview=mesh;mask873=mask;faceSets877=sets;isolated877=isolated;hidden879=hidden;pickIsolate877=false;pickHide879=false;pickResize878=null;error='';});
  }
  void start(PointerDownEvent e,Size size){if(pointer!=null||e.buttons!=kPrimaryButton&&e.kind==ui.PointerDeviceKind.mouse)return;
    focus879.requestFocus();
    if(pickIsolate877||pickHide879){
      setState((){
        final f=MeshSculpt(preview,visibleFaces877:visible877).faceAt877(view,size,e.localPosition);
        if(f!=null){final label=faceSets877[f];if(pickHide879){hideFace879(label);}else{visibility879({},label);}}
        pickIsolate877=false;pickHide879=false;
      });
      return;
    }
    if(pickResize878!=null){
      setState((){
        final grow=pickResize878=='grow878';
        pickResize878=null;
        final f=MeshSculpt(preview,visibleFaces877:visible877).faceAt877(view,size,e.localPosition);
        if(f==null)return;
        final next=sculptResizeFaceSet878(preview,faceSets877,faceSets877[f],grow:grow,visibleFaces:visible877);
        if(List.generate(next.length,(i)=>faceSets877[i]!=next[i]).any((v)=>v)){
          push(undo);faceSets877=next;
          if(!next.contains(isolated877))isolated877=null;
          redo.clear();error='';
        }else{error='変更できる面セットの境界がありません';}
      });
      return;
    }
    setState((){pointer=e.pointer;strokeSize=size;liveGrab880=null;error='';points..clear()..add((e.localPosition,force(e)));});}
  void move(PointerMoveEvent e,Size size){if(pointer!=e.pointer)return;setState((){if(strokeSize!=size){pointer=null;liveGrab880=null;points.clear();error='表示サイズ変更のため取り消しました';return;}if(orbit){view=view.edit(yaw:view.yaw+e.delta.dx*.5,pitch:(view.pitch+e.delta.dy*.5).clamp(-89.0,89.0).toDouble());return;}if(grabbing880){
      if(points.length==2)points.removeLast();
      points.add((e.localPosition,force(e)));updateGrab880();return;
    }
    if(points.length>=2048){pointer=null;points.clear();error='ストローク点数上限';return;}if((points.last.$1-e.localPosition).distance>=.5)points.add((e.localPosition,force(e)));});}
  void finish(int id,{bool cancel=false}){
    if(pointer!=id)return;
    setState((){
      if(!cancel&&!orbit){
        try{
          final engine=MeshSculpt(preview,visibleFaces877:visible877);
          if(paintMask873!=null){
            setMask873(engine.maskStroke873(view,strokeSize!,points,mask873,paint:paintMask873!,
              radius:radius,strength:strength,symmetry:symmetry,pressure:pressure));
          }else{
            final result=liveGrab880??engine.stroke(view,strokeSize!,points,mode:mode,radius:radius,strength:strength,
              symmetry:symmetry,pressure:pressure,mask:mask873);
            if(!identical(result,preview)){push(undo);preview=result;redo.clear();}
            else{error='変形した頂点がありません。マスク、半径とメッシュ密度を確認してください';}
          }
        }on FormatException catch(e){error=e.message;}
      }
      pointer=null;liveGrab880=null;points.clear();
    });
  }
  Object? editGuard893;
  MeshDocument? committed893;
  bool saving893=false,sub893=false,backgroundOrbit893=false;
  final touches893=<int,Offset>{};
  bool multitouch893=false;
  bool _touch893(PointerEvent e)=>e.kind==ui.PointerDeviceKind.touch;
  void nomadDown893(PointerDownEvent e,Size size){
    if(!widget.enabled893||saving893||cameraLocked894&&orbit)return;
    if(_touch893(e)){
      touches893[e.pointer]=e.localPosition;
      if(touches893.length>1){
        if(pointer case final id?)finish(id,cancel:true);
        setState(()=>multitouch893=true);return;
      }
    }
    if(multitouch893)return;
    if(pointer!=null || (e.kind==ui.PointerDeviceKind.mouse&&e.buttons!=kPrimaryButton))return;
    if(!orbit&&MeshSculpt(preview,visibleFaces877:visible877).faceAt877(view,size,e.localPosition)==null){
      if(!cameraLocked894)setState((){pointer=e.pointer;strokeSize=size;backgroundOrbit893=true;points.clear();});
      return;
    }
    if(mode==MeshSculptMode.clay||mode==MeshSculptMode.claySub){
      mode=sub893?MeshSculptMode.claySub:MeshSculptMode.clay;
    }
    editGuard893=widget.guard893;
    start(e,size);
  }
  void nomadMove893(PointerMoveEvent e,Size size){
    if(multitouch893 && touches893.containsKey(e.pointer)){
      final ids=touches893.keys.take(2).toList();
      if(ids.length==2 && ids.contains(e.pointer)){
        final a=touches893[ids[0]]!,b=touches893[ids[1]]!;
        final oldDistance=(a-b).distance,oldCenter=(a+b)/2;
        touches893[e.pointer]=e.localPosition;
        final x=touches893[ids[0]]!,y=touches893[ids[1]]!;
        final scale=oldDistance<2?1.0:(x-y).distance/oldDistance;
        if(!cameraLocked894)setState(()=>view=view.edit(zoom:(view.zoom*scale).clamp(.5,5).toDouble(),
          pan:view.pan+(x+y)/2-oldCenter));
      }
      return;
    }
    if(touches893.containsKey(e.pointer))touches893[e.pointer]=e.localPosition;
    if(backgroundOrbit893 && pointer==e.pointer){
      setState(()=>view=view.edit(yaw:view.yaw+e.delta.dx*.5,
        pitch:(view.pitch+e.delta.dy*.5).clamp(-89,89).toDouble()));return;
    }
    move(e,size);
  }
  void nomadUp893(PointerEvent e,{bool cancelled=false}){
    touches893.remove(e.pointer);
    if(multitouch893){
      if(touches893.isEmpty)setState(()=>multitouch893=false);
      backgroundOrbit893=false;return;
    }
    if(backgroundOrbit893&&pointer==e.pointer){
      setState((){pointer=null;backgroundOrbit893=false;});return;
    }
    final before=preview;
    finish(e.pointer,cancel:cancelled);
    if(!identical(before,preview))commitNomad893();
  }
  Future<void> commitNomad893() async{
    if(saving893||!widget.enabled893||editGuard893!=widget.guard893){
      setState((){
        preview=committed893??widget.source;mask873=preview.editableMask898;undo.clear();redo.clear();
        error='再生位置や編集対象が変わったため、このストロークは反映されませんでした。';
      });
      return;
    }
    final next=preview;
    setState(()=>saving893=true);
    try {await widget.onApply893!(next);if(mounted)committed893=next;}
    catch(e){if(mounted)setState((){preview=committed893??widget.source;mask873=preview.editableMask898;error=e.toString();});}
    finally{if(mounted)setState((){saving893=false;undo.clear();redo.clear();});}
  }
  void nomadMaskAction898(String action){
    if(saving893||pointer!=null||multitouch893||!widget.enabled893)return;
    editGuard893=widget.guard893;
    final before=preview;
    final next=switch(action){
      'blur'=>sculptMaskFilter874(preview,mask873,SculptMaskFilter874.smooth,1),
      'sharpen'=>sculptMaskFilter874(preview,mask873,SculptMaskFilter874.sharpen,1),
      _=>[for(final value in mask873) switch(action){'clear'=>0.0,'fill'=>1.0,_=>1-value}],
    };
    setState((){setMask873(next);error='';});
    if(!identical(before,preview))commitNomad893();
  }
  KeyEventResult nomadKeys893(FocusNode node,KeyEvent e){
    if(e is KeyDownEvent && e.logicalKey==LogicalKeyboardKey.keyX &&
        HardwareKeyboard.instance.isShiftPressed && widget.enabled893 && pointer==null && !saving893 &&
        !shortcutEventReservedForInput(e)){
      setState(()=>symmetry^=1);return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  String? panel894;
  bool wire894=false,grid894=false,cameraLocked894=false,toolbox896=true,flipView940=false;
  int rememberedAxes894=1;
  double? toolboxWidth897;
  Widget nomad893(BuildContext context) {
    final active=pointer!=null||multitouch893||saving893||!widget.enabled893;
    final display=liveGrab880??preview;
    String l(String a,String b)=>avsText822(context,a,b);
    final masking=paintMask873!=null;
    final clay=!masking&&(mode==MeshSculptMode.clay||mode==MeshSculptMode.claySub);
    final hasMask=mask873.any((v)=>v>0);
    const panelColor=Color(0xff2a2828), foreground=Color(0xfff0eceb);
    const surface896=Color(0xff686866);
    const selectedColor=Color(0xffa84549), soft=Color(0xffdedad9);
    const clayColor=Color(0xffbad89a), moveColor=Color(0xffa1c7e4);
    const tools=< (MeshSculptMode?,String,String,IconData,Color) >[
      (MeshSculptMode.clay,'Clay','粘土',Icons.grass,clayColor),
      (MeshSculptMode.draw,'Brush','ブラシ',Icons.gesture,clayColor),
      (MeshSculptMode.grab,'Move','移動',Icons.pan_tool_outlined,moveColor),
      (null,'Drag','ドラッグ',Icons.touch_app_outlined,moveColor),
      (null,'Elastic','弾性',Icons.timeline,moveColor),
      (MeshSculptMode.smooth,'Smooth','スムーズ',Icons.blur_on,clayColor),
      (null,'Mask','マスク',Icons.shield_outlined,clayColor),
      (null,'Paint','ペイント',Icons.brush_outlined,clayColor),
      (null,'Smudge','ぼかし',Icons.blur_linear,clayColor),
      (MeshSculptMode.flatten,'Flatten','平坦化',Icons.horizontal_rule,clayColor),
      (null,'Planar','平面',Icons.layers_outlined,clayColor),
      (null,'Polish','研磨',Icons.auto_awesome_outlined,clayColor),
      (null,'Crease','折り目',Icons.change_history,moveColor),
      (MeshSculptMode.pinch,'Pinch','ピンチ',Icons.compress,moveColor),
      (null,'Trim','トリム',Icons.content_cut,Colors.deepOrangeAccent),
      (null,'Split','分割',Icons.call_split,Colors.deepOrangeAccent),
      (null,'Project','投影',Icons.crop_free,Colors.deepOrangeAccent),
      (null,'Layer','レイヤー',Icons.layers,foreground),
      (null,'Inflate','膨張',Icons.circle_outlined,foreground),
      (null,'Nudge','押す',Icons.swipe_right,moveColor),
      (null,'Stamp','スタンプ',Icons.star_border,Colors.orangeAccent),
      (null,'VDM','VDM',Icons.water_drop_outlined,Colors.orangeAccent),
      (null,'DelLayer','層を削除',Icons.layers_clear_outlined,foreground),
      (null,'Tube','チューブ',Icons.linear_scale,Colors.amber),
      (null,'Lathe','回転体',Icons.loop,Colors.amber),
      (null,'Insert','挿入',Icons.add_box_outlined,Colors.amber),
      (null,'Transform','変形',Icons.transform,Colors.pinkAccent),
      (null,'Gizmo','ギズモ',Icons.threesixty,Colors.pinkAccent),
      (null,'Face Group','面グループ',Icons.dashboard_outlined,moveColor),
      (null,'Hide','隠す',Icons.visibility_off_outlined,moveColor),
      (null,'Measure','計測',Icons.straighten,Colors.tealAccent),
      (null,'Arrange','整列',Icons.view_column_outlined,Colors.pinkAccent),
      (null,'Quad Remesh','四角面化',Icons.grid_on,foreground),
      (null,'Select','選択',Icons.select_all,Colors.tealAccent),
      (null,'Lattice','ラティス',Icons.grid_4x4,Colors.pinkAccent),
      (null,'View','表示',Icons.photo_camera_outlined,Colors.tealAccent),
    ];
    void choose(MeshSculptMode brush)=>setState((){mode=brush;paintMask873=null;orbit=false;if(panel894!='tools')panel894=null;});
    void chooseMask({bool toggle=false})=>setState((){
      paintMask873=toggle&&masking?null:true;orbit=false;error='';
      if(panel894!='tools')panel894=null;
    });
    void show(String panel)=>setState(()=>panel894=panel894==panel?null:panel);
    void orient(double pitch,double yaw)=>setState(()=>view=view.edit(pitch:pitch,yaw:yaw));
    Color color(bool on,Color tint)=>on?const Color(0xffffe3e0):tint;
    Widget card(Widget child)=>DecoratedBox(decoration:BoxDecoration(
      color:panelColor,borderRadius:BorderRadius.circular(10),boxShadow:const [
        BoxShadow(color:Color(0x57000000),blurRadius:8,offset:Offset(1,3))]),child:ClipRRect(borderRadius:BorderRadius.circular(10),child:child));
    Widget tile(String id,String label,IconData icon,VoidCallback? on,{bool chosen=false,
      Color tint=soft,bool caption=true,double width=48,double height=48,VoidCallback? onLongPress,String? glyph})=>Tooltip(
      message:on==null?label+' · '+l('利用不可','Unavailable'):label,child:Semantics(label:label,button:true,selected:chosen,enabled:on!=null,
        excludeSemantics:true,child:SizedBox(width:width,height:height,child:TextButton(
        key:ValueKey(id),onPressed:on,onLongPress:onLongPress,
        style:TextButton.styleFrom(padding:EdgeInsets.zero,minimumSize:Size.zero,
          tapTargetSize:MaterialTapTargetSize.shrinkWrap,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(6)),
          foregroundColor:color(chosen,tint),disabledForegroundColor:const Color(0xff706b6b),
          backgroundColor:chosen?(glyph==null?selectedColor:const Color(0xff514e4e)):const Color(0x00000000)),
        child:FittedBox(fit:BoxFit.scaleDown,child:SizedBox(width:width,child:Column(mainAxisSize:MainAxisSize.min,mainAxisAlignment:MainAxisAlignment.center,children:[if(glyph==null)Icon(icon,size:19)else nomadToolGlyph896(glyph,icon,tint,enabled:on!=null),
          if(caption)Padding(padding:const EdgeInsets.only(top:4),child:Text(label,maxLines:2,textAlign:TextAlign.center,overflow:TextOverflow.ellipsis,
            style:const TextStyle(fontSize:10,height:1.02)))])))))));
    Widget flag(String id,String label,bool selected,VoidCallback? on)=>FilterChip(
      key:ValueKey(id),label:Text(label),selected:selected,showCheckmark:false,
      selectedColor:selectedColor,backgroundColor:const Color(0xff45403c),
      labelStyle:const TextStyle(color:foreground,fontSize:12),onSelected:on==null?null:(_)=>on());
    Widget title(String label,IconData icon)=>Padding(padding:const EdgeInsets.fromLTRB(10,2,1,2),
      child:Row(children:[Icon(icon,size:17,color:foreground),const SizedBox(width:7),Expanded(child:Text(label,style:
        const TextStyle(color:foreground,fontWeight:FontWeight.w700,fontSize:12))),
        IconButton(tooltip:l('閉じる','Close'),icon:const Icon(Icons.close,size:17,color:foreground),
          onPressed:()=>setState(()=>panel894=null))]));
    Widget slider894(String label,double value,double min,double max,void Function(double) update,bool vertical,double height){
      final control=SliderTheme(data:SliderThemeData(trackHeight:vertical?10:5,trackShape:const RectangularSliderTrackShape(),overlayShape:SliderComponentShape.noOverlay,
        activeTrackColor:const Color(0xffa04c51),inactiveTrackColor:const Color(0xff574846),
        thumbColor:const Color(0xffead5cd),overlayColor:const Color(0x22ffe0d0),
        thumbShape:RoundSliderThumbShape(enabledThumbRadius:vertical?5:7)),
        child:Slider(key:ValueKey('nomad-'+(label==l('半径','Radius')?'radius':'intensity')+'893'),
          value:value,min:min,max:max,onChanged:active?null:(v)=>setState(()=>update(v))));
      if(vertical){
        final v=((value-min)/(max-min)).clamp(0.0,1.0).toDouble();
        return Semantics(label:label,child:Tooltip(message:label+'  '+value.toStringAsFixed(2),child:card(
          SizedBox(height:height,child:Stack(fit:StackFit.expand,children:[
            const ColoredBox(color:Color(0xff3e3b3b)),
            Align(alignment:Alignment.bottomCenter,child:FractionallySizedBox(widthFactor:.88,heightFactor:v,
              child:DecoratedBox(decoration:BoxDecoration(color:selectedColor,borderRadius:BorderRadius.circular(8))))),
            Center(child:Icon(label==l('半径','Radius')?Icons.adjust:Icons.bolt_outlined,color:const Color(0x80e4dddd),size:20)),
            RotatedBox(quarterTurns:3,child:SliderTheme(data:SliderThemeData(
              trackHeight:2,trackShape:RectangularSliderTrackShape(),activeTrackColor:Colors.transparent,
              inactiveTrackColor:Colors.transparent,disabledActiveTrackColor:Colors.transparent,
              disabledInactiveTrackColor:Colors.transparent,thumbShape:SliderComponentShape.noThumb,overlayShape:SliderComponentShape.noOverlay),
              child:Slider(key:ValueKey('nomad-'+(label==l('半径','Radius')?'radius':'intensity')+'893'),
                value:value,min:min,max:max,onChanged:active?null:(v)=>setState(()=>update(v))))),
          ])),
        )));
      }
      return Row(children:[SizedBox(width:55,child:Text(label,style:const TextStyle(fontSize:11,color:foreground))),
        Expanded(child:control),Text(value.toStringAsFixed(2),style:const TextStyle(color:soft,fontSize:10))]);
    }
    Widget symmetryButton()=>tile('nomad-symmetry893',l('対称','Sym'),Icons.change_history,
      active?null:()=>setState((){
        if(symmetry!=0){rememberedAxes894=symmetry;symmetry=0;}else{symmetry=rememberedAxes894;}
      }),chosen:symmetry!=0,onLongPress:active?null:()=>show('symmetry'));
    Widget subButton()=>tile('nomad-sub893',l('減算','Sub'),Icons.vertical_align_bottom,
      active||!clay&&!masking?null:()=>setState((){
        if(masking){paintMask873=!paintMask873!;}else{sub893=!sub893;}
      }),chosen:masking?paintMask873==false:clay&&sub893);
    Widget disabled(String name)=>Padding(padding:const EdgeInsets.symmetric(vertical:4),
      child:Text(name+'  '+l('未対応','not available'),style:const TextStyle(color:Color(0xffa9a09a),fontSize:11)));
    Widget viewControls()=>Wrap(spacing:6,runSpacing:3,children:[
      for(final (name,pitch,yaw) in [(l('正面','Front'),0.0,0.0),(l('右','Right'),0.0,90.0),
        (l('上','Top'),90.0,0.0),(l('背面','Back'),0.0,180.0),(l('左','Left'),0.0,-90.0),(l('下','Bottom'),-90.0,0.0)])
        flag('nomad-894-view-'+name,name,view.pitch==pitch&&view.yaw==yaw,active?null:()=>orient(pitch,yaw)),
      flag('nomad-940-flip',l('中央タップで180°反転','Center tap: Flip 180°'),flipView940,
        active?null:()=>setState(()=>flipView940=!flipView940)),
      flag('nomad-894-lock',l('視点を固定','Lock view'),cameraLocked894,active?null:()=>setState(()=>cameraLocked894=!cameraLocked894)),
      flag('nomad-894-home',l('ホーム','Home'),false,active?null:()=>setState(()=>view=widget.initialView)),
    ]);
    return LayoutBuilder(builder:(context,c){
      final narrow=c.maxWidth<490||c.maxHeight<330;
      final veryNarrow=c.maxWidth<290;
      final right=veryNarrow?43.0:55.0;
      final left=veryNarrow?0.0:51.0;
      final full=c.maxWidth>=680;
      const minTile896=60.0;
      int columns897(double width)=>(width/minTile896).floor().clamp(2,6).toInt();
      // Leave the center of the 3D viewport free and adapt using the panel's
      // allocated width, not the host window or a device-size classification.
      final maxToolWidth=math.min(364.0,math.max(184.0,c.maxWidth*.43));
      final toolboxWidth=(toolboxWidth897??(c.maxWidth*.36)).clamp(184.0,maxToolWidth).toDouble();
      final cols=columns897(toolboxWidth-4);
      final toolboxHeight=math.min(math.max(54.0,c.maxHeight-111),((tools.length+cols-1)~/cols)*63.0);
      final openToolbox=full&&toolbox896&&(panel894==null||panel894=='toolboxSize');
      void resizeToolbox(double delta)=>setState(()=>toolboxWidth897=(toolboxWidth-delta).clamp(184.0,maxToolWidth).toDouble());
      final navRight=openToolbox?toolboxWidth+22:right+12;
      const leftDisabled896=< (String,String,IconData) >[
        ('File','ファイル',Icons.folder_open),('Material','材質',Icons.blur_circular_outlined),
        ('Lighting','照明',Icons.light_mode_outlined),('Post','ポスト処理',Icons.camera_outlined),
        ('Backdrop','背景',Icons.image_outlined),
      ];
      const rightDisabled896=< (String,String,IconData) >[
        ('Paint','ペイント',Icons.format_paint_outlined),('Falloff','減衰',Icons.science_outlined),
        ('Layers','レイヤー',Icons.layers_outlined),('Settings','設定',Icons.settings_outlined),
      ];
      final width=math.max(0.0,math.min(panel894=='tools'?363.0:320.0,c.maxWidth-12));
      Widget toolTile((MeshSculptMode?,String,String,IconData,Color) entry,{required bool inGrid}) {
        final (brush,en,jp,icon,tint)=entry;
        final viewShortcut=en=='View', maskShortcut=en=='Mask';
        return tile('nomad-tool-'+en+'-893'+(inGrid?'-grid':''),l(jp,en),icon,
          active||brush==null&&!viewShortcut&&!maskShortcut?null:()=>maskShortcut?chooseMask():viewShortcut?show('camera'):choose(brush!),
          onLongPress:maskShortcut&&!active?()=>show('mask'):null,
          chosen:maskShortcut&&masking||!masking&&brush!=null&&(mode==brush||brush==MeshSculptMode.clay&&clay),tint:tint,width:58,height:59,glyph:en);
      }
      final panelTitle=switch(panel894){
        'symmetry'=>(l('対称','Symmetry'),Icons.change_history),
        'camera'=>(l('カメラ','Camera'),Icons.videocam_outlined),
        'scene'=>(l('シーン','Scene'),Icons.account_tree_outlined),
        'mask'=>(l('マスク','Mask'),Icons.shield_outlined),
        'tools'=>(l('ツールボックス','Toolbox'),Icons.handyman_outlined),
        'toolboxSize'=>(l('ツールボックスの幅','Toolbox width'),Icons.tune),
        'topology'=>(l('トポロジー','Topology'),Icons.grid_4x4),
        'history'=>(l('履歴','History'),Icons.history),
        'controls'=>(l('ツールコントロール','Tool controls'),Icons.tune),
        _=>(l('ストローク','Stroke'),Icons.brush_outlined),
      };
      Widget popupPanel()=>card(ConstrainedBox(constraints:BoxConstraints(maxHeight:math.max(45,c.maxHeight-95)),
        child:Column(mainAxisSize:MainAxisSize.min,children:[
          title(panelTitle.$1,panelTitle.$2),const Divider(height:1,color:Color(0xff59504c)),
          Flexible(child:SingleChildScrollView(padding:const EdgeInsets.all(9),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            if(panel894=='symmetry') ...[
              Center(child:Text(l('対称','Symmetry'),style:const TextStyle(color:foreground,fontSize:15,fontWeight:FontWeight.bold))),
              const Divider(color:Color(0xff514846)),
              Row(children:[Expanded(child:Text(l('有効','Enabled'),style:const TextStyle(color:foreground))),
                Checkbox(key:const ValueKey('nomad-894-symmetry-enabled'),value:symmetry!=0,
                  activeColor:selectedColor,onChanged:active?null:(v)=>setState((){
                    if(v==true){symmetry=rememberedAxes894;}else{rememberedAxes894=symmetry;symmetry=0;}
                  }))]),
              const Divider(color:Color(0xff514846)),
              Row(children:[Expanded(child:Text(l('平面','Planes'),style:const TextStyle(color:foreground))),
                for(var k=0;k<3;k++) Padding(padding:const EdgeInsets.only(left:4),child:flag(
                  'nomad-894-axis-'+('xyz'[k]),'XYZ'[k],(symmetry&(1<<k))!=0,
                  active?null:()=>setState((){symmetry^=1<<k;if(symmetry!=0)rememberedAxes894=symmetry;})))]),
              disabled(l('放射状・タイル','Radial / Tile')),
              Wrap(spacing:8,crossAxisAlignment:WrapCrossAlignment.center,children:[
                Text(l('方式','Method'),style:const TextStyle(color:foreground)),
                disabled(l('ワールド','World')),
                DecoratedBox(decoration:BoxDecoration(color:selectedColor,borderRadius:BorderRadius.circular(6)),child:Padding(padding:const EdgeInsets.all(8),child:Text(l('ローカル','Local'),style:const TextStyle(color:foreground,fontSize:11)))),
              ]),
              disabled(l('ミラー変換・反転','Mirror / Flip')),
            ] else if(panel894=='toolboxSize') ...[
              Wrap(spacing:6,runSpacing:4,children:[
                flag('nomad-897-toolbox-auto',l('自動','Auto'),toolboxWidth897==null,()=>setState(()=>toolboxWidth897=null)),
                flag('nomad-897-toolbox-compact',l('コンパクト','Compact'),
                  toolboxWidth897==244,()=>setState(()=>toolboxWidth897=244)),
                flag('nomad-897-toolbox-wide',l('ワイド','Wide'),
                  toolboxWidth897==364,()=>setState(()=>toolboxWidth897=364)),
              ]),
              const SizedBox(height:6),
              if(maxToolWidth>184) Slider(key:const ValueKey('nomad-897-toolbox-width-slider'),
                value:toolboxWidth,min:184,max:maxToolWidth,onChanged:(v)=>setState(()=>toolboxWidth897=v)),
              Text(l('表示中の列数','Visible columns')+': '+cols.toString(),
                style:const TextStyle(color:foreground,fontSize:12)),
            ] else if(panel894=='mask') ...[
              Text(l('ブラシで塗る','Paint with the brush'),style:const TextStyle(color:foreground,fontSize:12)),
              const SizedBox(height:6),
              Wrap(spacing:6,runSpacing:4,children:[
                flag('nomad-898-mask-paint',l('塗る','Paint'),paintMask873==true,active?null:()=>setState((){paintMask873=true;orbit=false;})),
                flag('nomad-898-mask-erase',l('マスク解除','Unmask'),paintMask873==false,active?null:()=>setState((){paintMask873=false;orbit=false;})),
              ]),
              const Divider(color:Color(0xff514846)),
              Wrap(spacing:6,runSpacing:4,children:[
                flag('nomad-898-mask-clear',l('クリア','Clear'),false,active||!hasMask?null:()=>nomadMaskAction898('clear')),
                flag('nomad-898-mask-invert',l('反転','Invert'),false,active?null:()=>nomadMaskAction898('invert')),
                flag('nomad-898-mask-fill',l('全体','Mask all'),false,active?null:()=>nomadMaskAction898('fill')),
                flag('nomad-898-mask-sharpen',l('シャープ','Sharpen'),false,active||!hasMask?null:()=>nomadMaskAction898('sharpen')),
                flag('nomad-898-mask-blur',l('ぼかし','Blur'),false,active||!hasMask?null:()=>nomadMaskAction898('blur')),
              ]),
            ] else if(panel894=='presets') ...[
              for(final (name,radiusValue) in [
                (l('細部','Detail'),.18),(l('標準','Standard'),.4),
                (l('広域','Broad'),1.15)])
                ListTile(dense:true,title:Text(name,style:const TextStyle(color:foreground)),
                  onTap:active?null:()=>setState(()=>radius=radiusValue)),
            ] else if(panel894=='tools') ...[
              disabled(l('グレーのツールは','Dimmed tools are')),
              LayoutBuilder(builder:(context,g){
                final count=columns897(g.maxWidth);
                return GridView.count(key:const ValueKey('nomad-894-tool-grid'),crossAxisCount:count,
                  shrinkWrap:true,primary:false,physics:const NeverScrollableScrollPhysics(),
                  mainAxisExtent:60,children:[for(final entry in tools) toolTile(entry,inGrid:true)]);
              }),
            ] else if(panel894=='camera') viewControls()
            else if(panel894=='scene') ...[
              Text(l('共有タイムラインの選択モデル','Selected model on the shared timeline'),
                style:const TextStyle(color:foreground,fontSize:12)),
              disabled(l('シーン階層と追加','Scene tree / Add')),
            ] else if(panel894=='topology') ...[
              Text(l('頂点','Vertices')+'  '+display.vertices.length.toString(),style:const TextStyle(color:foreground,fontSize:12)),
              Text(l('面','Faces')+'  '+display.faces.length.toString(),style:const TextStyle(color:foreground,fontSize:12)),
              disabled(l('ボクセルリメッシュ','Voxel remesh')),
            ] else if(panel894=='history') Wrap(spacing:6,children:[
              flag('nomad-894-menu-undo',l('取り消す','Undo'),false,active?null:widget.onUndo893),
              flag('nomad-894-menu-redo',l('やり直す','Redo'),false,active?null:widget.onRedo893),
            ]) else ...[
              slider894(l('半径','Radius'),radius,.05,2,(v)=>radius=v,false,0),
              slider894(l('強度','Intensity'),strength,0,1,(v)=>strength=v,false,0),
              Wrap(spacing:6,children:[
                flag('nomad-894-pressure',l('筆圧','Pressure'),pressure,active?null:()=>setState(()=>pressure=!pressure)),
                flag('nomad-894-orbit',l('視点回転','Orbit'),orbit,active?null:()=>setState(()=>orbit=!orbit)),
                if(panel894=='controls') flag('nomad-894-compact-sub',l('減算','Sub'),sub893,
                  active||!clay?null:()=>setState(()=>sub893=!sub893)),
                if(panel894=='controls') flag('nomad-894-compact-symmetry',l('対称設定','Symmetry'),symmetry!=0,()=>show('symmetry')),
              ]),
            ],
          ]))),
        ])));
      return CallbackShortcuts(bindings:{
        const SingleActivator(LogicalKeyboardKey.escape):()=>setState(()=>panel894=null),
      },child:ColoredBox(color:surface896,child:Stack(clipBehavior:Clip.hardEdge,children:[
        Positioned.fill(child:LayoutBuilder(builder:(context,c){
          final size=Size(c.maxWidth,c.maxHeight);
          final diameter=2*radius*92*math.min(size.width/960,size.height/540)*view.zoom*preview.scale.reduce(math.max);
          return Focus(focusNode:focus879,onKeyEvent:nomadKeys893,
            child:Listener(key:const ValueKey('nomad-893-viewport'),behavior:HitTestBehavior.opaque,
              onPointerDown:(e)=>nomadDown893(e,size),
              onPointerMove:(e)=>nomadMove893(e,size),
              onPointerUp:nomadUp893,onPointerCancel:(e)=>nomadUp893(e,cancelled:true),
              onPointerSignal:(e){if(!active&&!cameraLocked894&&e is PointerScrollEvent)
                setState(()=>view=view.edit(zoom:(view.zoom*(1-e.scrollDelta.dy*.001)).clamp(.5,5).toDouble()));},
              child:MeshTextureImages(textures:display.textureMaps,builder:(im)=>CustomPaint(
                size:size,painter:MeshPainter(display,wire894,view:view,textures:im,workbenchGrid:grid894,hideGrid:!grid894,surfaceColor896:surface896,showSculptMask898:true),
                foregroundPainter:_SurfaceBrushOverlay(orbit||multitouch893?const []:points.toList(),
                  diameter,const Color(0xffe88885),false)))));
        })),
        Positioned(top:0,left:0,child:card(Row(mainAxisSize:MainAxisSize.min,children:[
          if(c.maxWidth>=980) tile('nomad-896-project',l('プロジェクト','Project'),Icons.category_outlined,null,caption:false,width:50),
          if(c.maxWidth>=980) tile('nomad-896-file',l('ファイル','File'),Icons.folder_open,null,caption:false,width:50),
          tile('nomad-894-scene',l('シーン','Scene'),Icons.account_tree_outlined,()=>show('scene'),chosen:panel894=='scene',caption:false,width:veryNarrow?34:50),
          if(c.maxWidth>=490) tile('nomad-894-topology',l('トポロジー','Topology'),Icons.view_in_ar_outlined,()=>show('topology'),chosen:panel894=='topology',caption:false,width:50),
          if(c.maxWidth>=980) for(final (en,jp,icon) in leftDisabled896.skip(1))
            tile('nomad-896-header-'+en,l(jp,en),icon,null,caption:false,width:50),
          tile('nomad-894-camera-menu',l('カメラ','Camera'),Icons.videocam_outlined,()=>show('camera'),chosen:panel894=='camera',caption:false,width:veryNarrow?34:50),
        ]))),
        Positioned(top:0,right:0,child:card(Row(mainAxisSize:MainAxisSize.min,children:[
          if(c.maxWidth>=980) tile('nomad-896-brush-presets',l('ブラシプリセット','Brush presets'),Icons.view_in_ar_outlined,active?null:()=>show('presets'),caption:false),
          if(c.maxWidth>=980) tile('nomad-896-brush-shape',l('ブラシ形状','Brush shape'),Icons.gesture,null,caption:false),
          if(!veryNarrow) tile('nomad-894-stroke-menu',l('ストローク','Stroke'),Icons.edit_outlined,()=>show('stroke'),chosen:panel894=='stroke',caption:false),
          if(masking) tile('nomad-898-mask-menu',l('マスク設定','Mask options'),Icons.shield_outlined,()=>show('mask'),chosen:panel894=='mask',caption:false,width:veryNarrow?34:48)
          else if(c.maxWidth>=980) tile('nomad-896-paint',l('ペイント','Paint'),Icons.format_paint_outlined,null,caption:false),
          tile('nomad-894-symmetry-menu',l('対称設定','Symmetry settings'),Icons.change_history,()=>show('symmetry'),chosen:panel894=='symmetry',caption:false,width:veryNarrow?34:48),
          if(c.maxWidth>=980) for(final (en,jp,icon) in rightDisabled896.skip(1))
            tile('nomad-896-header-'+en,l(jp,en),icon,null,caption:false),
          tile('nomad-894-left-menu',l('コントロール','Controls'),Icons.tune,()=>show('controls'),chosen:panel894=='controls',caption:false,width:veryNarrow?34:48),
          tile('nomad-894-tools-menu',l('ツールボックス','Toolbox'),Icons.handyman_outlined,
            ()=>full?setState((){toolbox896=!toolbox896;panel894=null;}):show('tools'),
            chosen:openToolbox||panel894=='tools',onLongPress:full?()=>show('toolboxSize'):null,caption:false,width:veryNarrow?34:48),
        ]))),
        if(!veryNarrow)Positioned(top:60,left:0,bottom:60,width:left,child:
          ListView(padding:EdgeInsets.zero,children:[
            card(symmetryButton()),
            const SizedBox(height:5),
            if(!narrow) ...[
              slider894(l('半径','Radius'),radius,.05,2,(v)=>radius=v,true,(c.maxHeight*.172).clamp(56.0,155.0)),
              const SizedBox(height:4),
              slider894(l('強度','Intensity'),strength,0,1,(v)=>strength=v,true,(c.maxHeight*.172).clamp(56.0,155.0)),
              const SizedBox(height:5),
            ],
            card(subButton()),
            const SizedBox(height:5),
            card(Column(mainAxisSize:MainAxisSize.min,children:[
              tile('nomad-894-smooth-shortcut',l('スムーズ','Smooth'),Icons.blur_on,
                active?null:()=>choose(mode==MeshSculptMode.smooth?MeshSculptMode.clay:MeshSculptMode.smooth),chosen:mode==MeshSculptMode.smooth,
                tint:const Color(0xffd8d3d2),glyph:'Smooth'),
              tile('nomad-896-mask-quick',l('マスク','Mask'),Icons.shield_outlined,active?null:()=>chooseMask(toggle:true),chosen:masking,onLongPress:active?null:()=>show('mask')),
              tile('nomad-896-hide-quick',l('隠す','Hide'),Icons.visibility_off_outlined,null),
              tile('nomad-896-faces-quick',l('面グループ','Face Group'),Icons.dashboard_outlined,null),
            ])),
          ])),
        if(openToolbox)Positioned(top:60,right:0,width:toolboxWidth,height:toolboxHeight,child:card(
          GridView.count(key:const ValueKey('nomad-894-tool-grid'),crossAxisCount:cols,primary:false,
            padding:const EdgeInsets.all(2),mainAxisExtent:63,
            children:[for(final entry in tools) toolTile(entry,inGrid:true)]))),
        if(openToolbox)Positioned(top:math.min(167.0,60+toolboxHeight/2-21),right:toolboxWidth-7,
          width:34,height:44,child:MouseRegion(cursor:SystemMouseCursors.resizeLeftRight,
            child:GestureDetector(key:const ValueKey('nomad-897-toolbox-grip'),behavior:HitTestBehavior.opaque,
              onHorizontalDragUpdate:(e)=>resizeToolbox(e.delta.dx),
              child:Center(child:IconButton(key:const ValueKey('nomad-897-toolbox-size'),
                tooltip:l('ツールボックスの幅を変更','Resize toolbox'),
                onPressed:()=>show('toolboxSize'),padding:EdgeInsets.zero,
                constraints:const BoxConstraints.tightFor(width:28,height:36),
                icon:const Icon(Icons.drag_indicator,color:Color(0xffdad7d6),size:16)))))),
        if(!narrow)Positioned(top:66,right:navRight,child:Row(mainAxisSize:MainAxisSize.min,children:[
          SizedBox(width:66,child:Wrap(children:[
            tile('nomad-896-view-lock',l('視点固定','Lock view'),cameraLocked894?Icons.lock_outline:Icons.lock_open_outlined,
              active?null:()=>setState(()=>cameraLocked894=!cameraLocked894),chosen:cameraLocked894,caption:false,width:33,height:33),
            tile('nomad-896-view-frame',l('表示範囲を戻す','Frame view'),Icons.fullscreen,
              active?null:()=>setState(()=>view=view.edit(zoom:widget.initialView.zoom,pan:Offset.zero)),caption:false,width:33,height:33),
            tile('nomad-896-view-grid',l('グリッド','Grid'),Icons.grid_on,
              active?null:()=>setState(()=>grid894=!grid894),chosen:grid894,caption:false,width:33,height:33),
            tile('nomad-896-view-home',l('ホーム','Home'),Icons.home_outlined,
              active?null:()=>setState(()=>view=widget.initialView),caption:false,width:33,height:33),
          ])),
          KeyedSubtree(key:const ValueKey('nomad-896-orientation'),child:nomadViewCube896(
            pitch:view.pitch,yaw:view.yaw,enabled:!active&&!cameraLocked894,flip180:flipView940,orient:orient,
            orbit:(d){final next=nomadOrbit942(view.pitch,view.yaw,d);orient(next.$1,next.$2);},open:()=>show('camera'))),
        ])),
        if(!narrow)Positioned(top:63,left:left+13,child:IgnorePointer(child:Column(
          crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(l('シーンの頂点','Scene vertices')+': '+display.vertices.length.toString(),
              style:const TextStyle(color:Color(0xffbbb9b8),fontSize:11)),
            const SizedBox(width:100,child:Divider(height:8,color:Color(0xff888686))),
            Row(children:[const Icon(Icons.change_history,size:13,color:Color(0xffece8e8)),
              const SizedBox(width:5),Text(l('選択メッシュ','Active mesh'),style:const TextStyle(color:Color(0xffece8e8),fontSize:11))]),
          ]))),
        Positioned(left:0,bottom:0,right:1,height:49,child:Align(alignment:Alignment.centerLeft,
          child:card(SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(mainAxisSize:MainAxisSize.min,children:[
            tile('nomad-undo893',l('取り消す','Undo'),Icons.undo,active?null:widget.onUndo893,width:50),
            tile('nomad-redo893',l('やり直す','Redo'),Icons.redo,active?null:widget.onRedo893,width:50),
            tile('nomad-894-history',l('履歴','History'),Icons.notes,()=>show('history'),chosen:panel894=='history',width:50),
            if(!narrow) tile('nomad-894-solo',l('ソロ','Solo'),Icons.search,null,width:50),
            if(!narrow) tile('nomad-894-xray',l('X線','X-Ray'),Icons.visibility_outlined,null,width:50),
            if(!narrow) tile('nomad-894-voxel',l('ボクセル','Voxel'),Icons.view_in_ar,null,width:50),
            tile('nomad-894-grid',l('グリッド','Grid'),Icons.grid_on,active?null:()=>setState(()=>grid894=!grid894),chosen:grid894,width:50),
            tile('nomad-894-wire',l('ワイヤー','Wireframe'),Icons.polyline_outlined,active?null:()=>setState(()=>wire894=!wire894),chosen:wire894,width:50),
            if(!narrow) tile('nomad-896-inspect',l('情報','Inspector'),Icons.manage_search,()=>show('topology'),width:50),
            if(!narrow) tile('nomad-896-logs',l('ログ','Logs'),Icons.bug_report_outlined,null,width:50),
            if(!narrow) tile('nomad-896-faces',l('面グループ','Face Group'),Icons.dashboard_outlined,null,width:50),
          ]))))),
        if(error.isNotEmpty)Positioned(left:left+8,right:right+8,bottom:52,child:card(Padding(
          padding:const EdgeInsets.all(6),child:Text(error,maxLines:2,overflow:TextOverflow.ellipsis,
            style:const TextStyle(color:Colors.redAccent,fontSize:11))))),
        if(panel894!=null)...[
          Positioned.fill(child:GestureDetector(key:const ValueKey('nomad-894-dismiss'),
            excludeFromSemantics:true,behavior:HitTestBehavior.opaque,onTap:()=>setState(()=>panel894=null),
            child:const ColoredBox(color:Color(0x05000000)))),
          Positioned(top:panel894=='history'||panel894=='topology'&&narrow?null:49,
            bottom:panel894=='history'||panel894=='topology'&&narrow?50:null,
            left:panel894=='camera'||panel894=='scene'||panel894=='topology'||panel894=='history'||panel894=='toolboxSize'?5:null,
            right:panel894=='camera'||panel894=='scene'||panel894=='topology'||panel894=='history'||panel894=='toolboxSize'?null:((c.maxWidth-width>right+12)?right+2:5),width:width,
            child:Focus(autofocus:true,child:KeyedSubtree(key:ValueKey(panel894=='mask'?'nomad-898-mask-panel':'nomad-894-'+panel894!+'-panel'),child:popupPanel()))),
        ],
      ])));
    });
  }
  @override Widget build(BuildContext context){if(widget.nomad893)return nomad893(context);final active=pointer!=null;final display=liveGrab880??preview;return Dialog(child:SizedBox(width:760,height:math.min(740.0,MediaQuery.sizeOf(context).height*.88),child:Padding(padding:const EdgeInsets.all(10),child:Column(children:[
     Text(avsMessage822(context,'gui.2a7183d4beb667ec')),
    Wrap(spacing:4,runSpacing:2,children:[for(final m in MeshSculptMode.values.take(6))ChoiceChip(label:Text(['盛り上げ','削り','スムーズ','平坦化','ピンチ','つかむ / Grab'][m.index]),selected:paintMask873==null&&mode==m,onSelected:active?null:(_)=>setState((){mode=m;paintMask873=null;})),
    ChoiceChip(label: Text(avsMessage822(context,'gui.dfe0dcee9c82a8fd')),selected:paintMask873==true,onSelected:active?null:(_)=>setState(()=>paintMask873=true)),
    ChoiceChip(label: Text(avsMessage822(context,'gui.7e711277a2e4b4a5')),selected:paintMask873==false,onSelected:active?null:(_)=>setState(()=>paintMask873=false)),
    PopupMenuButton<String>(tooltip:avsMessage822(context,'gui.770fa58d9b6f58a7'),enabled:!active,onSelected:maskMenu873,
      itemBuilder:(_)=>[
         PopupMenuItem(value:'fill',child:Text(avsMessage822(context,'gui.d1e60f65d3432080'))),
         PopupMenuItem(value:'clear',child:Text(avsMessage822(context,'gui.ec54493def59a34c'))),
         PopupMenuItem(value:'invert',child:Text(avsMessage822(context,'gui.541597d86119725c'))),
        const PopupMenuDivider(),
        for(final filter in SculptMaskFilter874.values)
          PopupMenuItem(value:filter.name,child:Text(filter.label)),
        const PopupMenuDivider(),
         PopupMenuItem(value:'cavity875',child:Text(avsMessage822(context,'gui.67ee920417e42b5a'))),
         PopupMenuItem(value:'boundary876',child:Text(avsMessage822(context,'gui.1d6ae64b3c01b00c'))),
         PopupMenuItem(value:'faceboundary877',child:Text(avsMessage822(context,'gui.4ac279389dc12617')))
      ],
      child: Padding(padding:EdgeInsets.all(8),child:Text(avsMessage822(context,'gui.d755d15c94da1091')))),
    PopupMenuButton<String>(tooltip:avsMessage822(context,'gui.12c2f06625043fc6'),enabled:!active,onSelected:faceMenu877,
      itemBuilder:(_)=> [PopupMenuItem(value:'masked',child:Text(avsMessage822(context,'gui.0e71231b2d249462'))),
        PopupMenuItem(value:'init878',child:Text(avsMessage822(context,'gui.9057fff5d48174d5'))),
        PopupMenuItem(value:'grow878',child:Text(avsMessage822(context,'gui.d90b2d1c96ad19a6'))),
        PopupMenuItem(value:'shrink878',child:Text(avsMessage822(context,'gui.e5a56cbe2eeea6a6'))),
        PopupMenuDivider(),
        PopupMenuItem(value:'isolate',child:Text(avsMessage822(context,'gui.a1bb9e729b070403'))),
        PopupMenuItem(value:'toggle879',child:Text(avsMessage822(context,'gui.55869eab3657c426'))),
        PopupMenuItem(value:'hide879',child:Text(avsMessage822(context,'gui.db5d33068fdd5da1'))),
        PopupMenuItem(value:'invert879',child:Text(avsMessage822(context,'gui.ea9a4d4c0431095b'))),
        PopupMenuItem(value:'all',child:Text(avsMessage822(context,'gui.5e708fef92349048')))],
      child: Padding(padding:EdgeInsets.all(8),child:Text(avsMessage822(context,'gui.5919ec275ecef4fe')))),
    FilterChip(label: Text(avsMessage822(context,'gui.cb60a90c04a861c0')),selected:orbit,onSelected:active?null:(v)=>setState(()=>orbit=v)),FilterChip(label: Text(avsMessage822(context,'gui.c9fdbe253fee958b')),selected:pressure,onSelected:active?null:(v)=>setState(()=>pressure=v)),for(var k=0;k<3;k++)FilterChip(label:Text(avsFormat822(context,'format.3ce2555023e98b00',{'v1': ('XYZ'[k]).toString()})),selected:(symmetry&(1<<k))!=0,onSelected:active?null:(v)=>setState(()=>symmetry=symmetry^(1<<k))),IconButton(tooltip:'Undo',onPressed:active||undo.isEmpty?null:()=>step(undo,redo),icon:const Icon(Icons.undo)),IconButton(tooltip:'Redo',onPressed:active||redo.isEmpty?null:()=>step(redo,undo),icon:const Icon(Icons.redo)),IconButton(tooltip:avsMessage822(context,'gui.26c13a56037f8c3d'),onPressed:active?null:()=>setState(()=>view=widget.initialView),icon:const Icon(Icons.center_focus_strong))]),
    symPanel872(active),
    Expanded(child:LayoutBuilder(builder:(context,c){final size=Size(c.maxWidth,c.maxHeight),diameter=2*radius*92*math.min(size.width/960,size.height/540)*view.zoom*preview.scale.reduce(math.max);return Focus(focusNode:focus879,autofocus:true,onKeyEvent:visibilityKeys879,child:MouseRegion(onHover:(e)=>hover879=(e.localPosition,size),onExit:(_)=>hover879=null,child:Listener(behavior:HitTestBehavior.opaque,onPointerDown:(e)=>start(e,size),onPointerMove:(e)=>move(e,size),onPointerUp:(e)=>finish(e.pointer),onPointerCancel:(e)=>finish(e.pointer,cancel:true),child:MeshTextureImages(textures:display.textureMaps,builder:(im)=>CustomPaint(size:size,painter:mask873.any((v)=>v>0)||faceSets877.any((i)=>i>1)||isolated877!=null||hidden879.isNotEmpty?_SculptMaskPreview873(display,view,mask873,faceSets877:faceSets877,isolated877:isolated877,hidden879:hidden879):MeshPainter(display,false,view:view,textures:im),foregroundPainter:_SurfaceBrushOverlay(orbit?const []:points.toList(),diameter,Colors.amber,false))))));})),
    SizedBox(height:96,child:SingleChildScrollView(child:Column(children:[for(final s in [('半径（局所）',radius,.05,2.0,(double v)=>radius=v),('強度',strength,0.0,1.0,(double v)=>strength=v),('倍率',view.zoom,.5,5.0,(double v)=>view=view.edit(zoom:v))])Row(children:[SizedBox(width:88,child:Text(s.$1)),Expanded(child:Slider(value:s.$2.clamp(s.$3,s.$4).toDouble(),min:s.$3,max:s.$4,onChanged:active?null:(v)=>setState(()=>s.$5(v)))),Text(s.$2.toStringAsFixed(2))])]))),
    Text(pickHide879?avsMessage822(context,'gui.7c7d11857ecce3bd'):pickResize878!=null?avsMessage822(context,'gui.9df4fefb3da34ace'):pickIsolate877?avsMessage822(context,'gui.2aba40457033ecca'):error.isEmpty?avsMessage822(context,'gui.1e24873c5b566f62'):error,maxLines:2,overflow:TextOverflow.ellipsis,style:TextStyle(color:error.isEmpty?null:Theme.of(context).colorScheme.error)),
    Row(mainAxisAlignment:MainAxisAlignment.end,children:[TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),FilledButton(onPressed:active||identical(preview,widget.source)?null:()=>Navigator.pop(context,preview),child: Text(avsMessage822(context,'gui.26f3161d96c7ddfc')))])
  ]))));}
}

/// A solid, depth-ordered sculpt preview; masks never affect the material.
class _SculptMaskPreview873 extends CustomPainter{
  const _SculptMaskPreview873(this.doc,this.view,this.weights,{required this.faceSets877,this.isolated877,required this.hidden879});
  final Set<int> hidden879;
  final List<int> faceSets877;
  final int? isolated877;
  final MeshDocument doc;
  final MeshView view;
  final List<double> weights;
  @override void paint(Canvas canvas,Size size){
    canvas.clipRect(Offset.zero&size);
    canvas.drawPaint(Paint()..color=const Color(0xff24262e));
    final v=doc.vertices.map((p)=>view.transform(doc.transform(p))).toList();
    final projected=v.map((p)=>view.project(p,size)).toList();
    final ids=[for(var i=0;i<doc.faces.length;i++)if((isolated877==null||faceSets877[i]==isolated877)&&!hidden879.contains(faceSets877[i]))i];
    double depth(int i)=>doc.faces[i].fold(0.0,(sum,j)=>sum+v[j][2]);
    ids.sort((a,b){final d=depth(a).compareTo(depth(b));return d==0?a.compareTo(b):d;});
    final paint=Paint()..color=Colors.white..isAntiAlias=false;
    for(final i in ids){
      final f=doc.faces[i],n=MeshDocument.normal(v,doc.faces[i]);
      final magnitude=math.sqrt(MeshDocument.dot(n,n));
      if(magnitude<=1e-9)continue;
      final light=(132+70*n[2].abs()/magnitude).round();
      const tint=[(1.0,1.0,1.0),(.62,.92,1.0),(1.0,.73,.61),(.70,1.0,.68),(.92,.73,1.0)];
      final set=faceSets877[i],t=tint[set==1?0:1+(set-2)%(tint.length-1)];
      Color color(int j){final c=light*(1-.84*weights[j]);return Color.fromARGB(255,(c*t.$1).round(),(c*t.$2).round(),(c*t.$3).round());}
      final vertices=ui.Vertices(ui.VertexMode.triangles,f.map((j)=>projected[j]).toList(),
        colors:f.map(color).toList());
      canvas.drawVertices(vertices,BlendMode.modulate,paint);vertices.dispose();
    }
  }
  @override bool shouldRepaint(covariant _SculptMaskPreview873 old)=>old.doc!=doc||old.view!=view||old.weights!=weights||old.faceSets877!=faceSets877||old.isolated877!=isolated877||old.hidden879!=hidden879;
}
