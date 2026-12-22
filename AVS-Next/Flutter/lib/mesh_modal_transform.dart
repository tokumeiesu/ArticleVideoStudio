part of 'mesh_editor.dart';

/// Minimum-norm local displacement that projects onto the requested screen delta.
/// An unconstrained move stays in the current view plane; constrained axes use
/// the same projected axis calculation as the existing drag handles.
List<double> meshScreenMove(MeshDocument doc, MeshView view, Size size, Offset delta) {
  final axes=List.generate(3,(i)=>view.localAxis(doc,i,size));
  final xx=axes.fold<double>(0,(n,a)=>n+a.dx*a.dx),xy=axes.fold<double>(0,(n,a)=>n+a.dx*a.dy),yy=axes.fold<double>(0,(n,a)=>n+a.dy*a.dy);
  final det=xx*yy-xy*xy;
  if(!det.isFinite||det<1e-9)throw const FormatException('ビューポートが小さすぎます');
  final x=(yy*delta.dx-xy*delta.dy)/det,y=(xx*delta.dy-xy*delta.dx)/det;
  return [for(final a in axes)a.dx*x+a.dy*y];
}

/// A preview always derives from the immutable pre-gesture document, never the
/// preceding preview. The caller owns cancellation and the single Undo entry.
MeshDocument meshModalTransform(MeshDocument base,Set<int> ids,String operation,int? axis,Offset delta,MeshView view,Size size,{String numeric='',bool snap=false,bool objectMode=false,List<double>? influence,bool boundsPivot=false}) {
  if(ids.isEmpty||ids.any((i)=>i<0||i>=base.vertices.length)||axis!=null&&(axis<0||axis>2)||!delta.dx.isFinite||!delta.dy.isFinite||!['move','rotate','scale'].contains(operation))throw const FormatException('変形入力不正');
  if(influence!=null&&(influence.length!=base.vertices.length||influence.any((w)=>!w.isFinite||w<0||w>1)))throw const FormatException('影響範囲不正');
  double weight(int i)=>ids.contains(i)?1.0:objectMode?0.0:(influence?[i]??0.0);
  final entered=numeric.isEmpty?null:double.tryParse(numeric);
  if(numeric.isNotEmpty&&(entered==null||!entered.isFinite))throw const FormatException('数値を入力してください');
  double rounded(double v,double step)=>snap?((v/step).round()*step).toDouble():v;
  if(operation=='move'){
    final offsets=List<double>.filled(3,0);
    if(entered!=null){offsets[axis??0]=entered;}
    else if(axis==null){final free=meshScreenMove(base,view,size,delta);for(var i=0;i<3;i++)offsets[i]=rounded(free[i],.1);}
    else {final n=meshAxisDelta(delta,view.localAxis(base,axis,size));if(n==null)throw const FormatException('視線方向の軸です。数値入力または別の軸を使用してください');offsets[axis]=rounded(n,.1);}
    if(offsets.every((n)=>n.abs()<1e-10))return base;
    final v=base.vertices.map((p)=>List<double>.of(p)).toList();
    for(var i=0;i<v.length;i++){final w=weight(i);if(w==0)continue;for(var j=0;j<3;j++)v[i][j]+=offsets[j]*w;}
    return base.geometry(v,base.faces);
  }
  final a=axis??2;
  if(operation=='rotate'){
    final amount=entered??rounded((delta.dx-delta.dy)*.5,5);
    if(amount.abs()<1e-10)return base;
    if(objectMode)return meshNumericTransform(base,ids,'rotate',a,amount,objectMode:true);
    return meshWeightedEdit(base,ids,'rotate',a,amount,weight,boundsPivot:boundsPivot);
  }
  final amount=entered??rounded(math.exp(((delta.dx-delta.dy)/150).clamp(-4.0,4.0).toDouble()),.1);
  if((amount-1).abs()<1e-10)return base;
  if(objectMode)return meshNumericTransform(base,ids,'scale',a,amount,uniform:axis==null,objectMode:true);
  return meshWeightedEdit(base,ids,'scale',a,amount,weight,uniform:axis==null,boundsPivot:boundsPivot);
}

/// Smooth/linear/sharp distance weights ported from StudioModelingInfluence460.
/// Compute once per gesture/radius change, rather than on every pointer event.
List<double> meshInfluenceWeights(MeshDocument doc,Set<int> ids,double radius,int falloff){
  if(ids.isEmpty||ids.any((i)=>i<0||i>=doc.vertices.length)||!radius.isFinite||radius<=0||falloff<0||falloff>2)throw const FormatException('影響範囲不正');
  final points=doc.vertices.map(doc.transform).toList(),sources=ids.map((i)=>points[i]).toList();
  final r2=radius*radius;
  return List.generate(points.length,(i){if(ids.contains(i))return 1.0;final p=points[i];var nearest=r2;for(final q in sources){final dx=p[0]-q[0],dy=p[1]-q[1],dz=p[2]-q[2];nearest=math.min(nearest,dx*dx+dy*dy+dz*dz);}final t=(1-math.sqrt(nearest)/radius).clamp(0.0,1.0).toDouble();return switch(falloff){0=>t*t*(3-2*t),1=>t,_=>t*t};});
}
MeshDocument meshWeightedEdit(MeshDocument base,Set<int> ids,String op,int axis,double amount,double Function(int) weight,{bool uniform=false,bool boundsPivot=false}){
  if(op=='scale'&&amount<=0)throw const FormatException('倍率は正の数を指定してください');
  final vertices=base.vertices.map((p)=>List<double>.of(p)).toList();
  final center=List<double>.generate(3,(a){if(!boundsPivot)return ids.fold<double>(0,(sum,i)=>sum+vertices[i][a])/ids.length;final positions=ids.map((i)=>vertices[i][a]);return (positions.reduce((a,b)=>math.min(a,b))+positions.reduce((a,b)=>math.max(a,b)))/2;});
  for(var i=0;i<vertices.length;i++){final w=weight(i);if(w==0)continue;final v=vertices[i];if(op=='scale'){final factor=1+(amount-1)*w;for(var a=0;a<3;a++){if(uniform||a==axis)v[a]=center[a]+(v[a]-center[a])*factor;}}else{final a=(axis+1)%3,b=(axis+2)%3,rad=amount*w*math.pi/180,x=v[a]-center[a],y=v[b]-center[b];v[a]=center[a]+x*math.cos(rad)-y*math.sin(rad);v[b]=center[b]+x*math.sin(rad)+y*math.cos(rad);}}
  return base.geometry(vertices,base.faces);
}

/// Through-selection in the current orthographic projection. Logical faces are
/// expanded using the same topology rules as the single-click picker.
Set<int> meshBoxSelection(MeshDocument doc,MeshMode mode,Rect rect,Size size,{MeshView view=const MeshView(),bool logical=false}) {
  return meshRegionSelection880(doc,mode,(p)=>p.dx>=rect.left&&p.dx<=rect.right&&p.dy>=rect.top&&p.dy<=rect.bottom,size,view:view,logical:logical);
}
bool meshLassoContains880(List<Offset> path,Offset p){
 if(path.length<3)return false;
 var inside=false;
 for(var i=0,j=path.length-1;i<path.length;j=i++){
   final a=path[i],b=path[j];
   if((a.dy>p.dy)!=(b.dy>p.dy)&&p.dx<(b.dx-a.dx)*(p.dy-a.dy)/(b.dy-a.dy)+a.dx)inside=!inside;
 }
 return inside;
}
bool meshCircleStrokeContains880(List<Offset> path,Offset p,double radius){
 if(path.isEmpty||!radius.isFinite||radius<=0)return false;
 final r2=radius*radius;if((path.first-p).distanceSquared<=r2)return true;
 for(var i=1;i<path.length;i++){
   final a=path[i-1],b=path[i],d=b-a,n=d.distanceSquared;
   if(n<1e-9)continue;final q=p-a,f=((q.dx*d.dx+q.dy*d.dy)/n).clamp(0.0,1.0);
   if((q-d*f).distanceSquared<=r2)return true;
 }
 return false;
}
Set<int> meshRegionSelection880(MeshDocument doc,MeshMode mode,bool Function(Offset) contains,Size size,
    {MeshView view=const MeshView(),bool logical=false}){
  final projected=doc.vertices.map((p)=>view.project(view.transform(doc.transform(p)),size)).toList();
  bool all(Iterable<int> ids)=>ids.every((i)=>contains(projected[i]));
  final result=<int>{};
  switch(mode){
    case MeshMode.object:break;
    case MeshMode.vertex:for(var i=0;i<projected.length;i++){if(contains(projected[i]))result.add(i);}break;
    case MeshMode.edge:final edges=doc.edges;for(var i=0;i<edges.length;i++){if(all(edges[i])&&(!logical||!doc.logicalTopology.isHidden(edges[i])))result.add(i);}break;
    case MeshMode.face:for(var i=0;i<doc.faces.length;i++){if(all(doc.faces[i])){if(logical){result.addAll(doc.logicalTopology.expand(i));}else{result.add(i);}}}break;
    case MeshMode.part:final parts=doc.components;for(var i=0;i<parts.length;i++){if(all(parts[i]))result.add(i);}break;
  }
  return result;
}
