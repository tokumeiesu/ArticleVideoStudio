import 'dart:math' as math;
import 'dart:ui';
import 'puppet_document.dart';
import 'puppet_path_nested671.dart';
import 'puppet_path_physics690.dart';
import 'puppet_grid_deformer612.dart';

/// Driverless Bezier and Spline subset of nicxlive PathDeformer. The upstream curve.cpp
/// evaluates one Bernstein curve over all control points. This uses de
/// Casteljau and a bounded approximate closest-point search instead of Brent.
class PuppetPath614 {
  PuppetPath614(this.points,{this.spline=false});
  final bool spline;
  final List<Offset> points;
  int get coordinateCount=>points.length*2;
  static PuppetPath614 read(PuppetPart node){
    final r=node.raw;
    if(r['type']!='PathDeformer'||(r['dynamic_deformation']!=null&&r['dynamic_deformation'] is! bool)||(r['physics_only']!=null&&r['physics_only'] is! bool)||(r['physics_only']==true&&r['physics']==null)||r['lockToRoot']==true||r.keys.any((k)=>(k!='depths'&&k.toLowerCase().contains('depth'))||k.toLowerCase().contains('weld')))throw const FormatException('Path専用物理ドライバー・特殊拘束は未対応');
    if(r['physics']!=null)PuppetPathPhysics690.read(node);
    final type=r['curve_type']??r['curveType'];
    if(type!=0&&type!='Bezier'&&type!=1&&type!='Spline')throw const FormatException('Path曲線形式未対応');
    if(r['translateChildren']==false)throw const FormatException('Path translateChildren=false 未対応');
    final raw=r['vertices'];final List<double> xy;
    if(raw!=null){xy=puppetNumbers(raw);}else{final cp=r['controlPoints'];if(cp is! List||cp.any((p)=>p is! Map))throw const FormatException('Path制御点不正');xy=puppetNumbers([for(final p in cp)...[p['x'],p['y']]]);}
    if(xy.length<4||xy.length>16||xy.length.isOdd)throw const FormatException('Path制御点は2〜8点のみ対応');
    final depths=r['depths'];if(depths!=null&&(depths is! List||depths.length!=xy.length~/2||depths.any((v)=>v is! num||!v.isFinite||v.abs()>1e9)))throw const FormatException('Path depths不正');
    return PuppetPath614([for(var i=0;i<xy.length;i+=2)Offset(xy[i],xy[i+1])],spline:type==1||type=='Spline');
  }
  /// A driverless Dynamic Path is a stage-1 post filter in nicxlive.
  /// Only direct ordinary leaf Parts are admitted: no intervening filters,
  /// nested cages, resizing, procedural depth operations, welding or native
  /// path driver semantics. Authored per-control-point `depths` are retained.
  static bool directDynamicScope689(PuppetDocument doc,int index){
    try{
      if(index<0||index>=doc.parts.length)return false;
      final path=doc.parts[index];read(path);
      bool plain(PuppetPart p)=>p.raw['lockToRoot']!=true&&p.raw['pinToMesh']!=true&&p.raw['autoResizedMesh']!=true&&!p.raw.keys.any((k)=>(k.toLowerCase().contains('depth')&&!(k=='depths'&&p.raw['type']=='PathDeformer'))||k.toLowerCase().contains('weld'));
      if(path.mesh!=null||!plain(path)||path.parent==null)return false;
      var parent=path.parent;
      while(parent!=null){final p=doc.parts[parent];if(p.raw['type']!='Node'||!plain(p))return false;parent=p.parent;}
      final kids=doc.parts.where((p)=>p.parent==index).toList();
      return kids.isNotEmpty&&kids.every((p)=>p.raw['type']=='Part'&&p.mesh!=null&&plain(p)&&!doc.parts.any((n)=>n.parent==p.index))&&kids.fold<int>(0,(n,p)=>n+p.vertices.length~/2)<=2000;
    }catch(_){return false;}
  }
  static bool canSwitchDynamic708(PuppetDocument doc,int index,bool enabled){
    try{
      if(index<0||index>=doc.parts.length||doc.parts[index].raw['type']!='PathDeformer'||doc.parts[index].raw['physics']!=null)return false;
      if(directDynamicScope689(doc,index))return true;
      final next=doc.changed(index,(r)=>r['dynamic_deformation']=enabled);
      return PuppetPathNested671.mixedScope708(next,index)||PuppetPathNested671.scope(next,index);
    }catch(_){return false;}
  }
  static PuppetDocument switchDynamic689(PuppetDocument doc,int index,bool enabled){
    if(index>=0&&index<doc.parts.length&&doc.parts[index].raw['physics']!=null)throw const FormatException('Disable Auto-Physics first');
    if(!canSwitchDynamic708(doc,index,enabled))throw const FormatException('Dynamic mode: unsupported Path hierarchy or active physics');
    return doc.changed(index,(r)=>r['dynamic_deformation']=enabled);
  }
  // Catmull–Rom with duplicated end controls, as in nicxlive curve.cpp.
  // Clamp the segment before computing local t so t=1 reaches the final point.
  static (Offset,Offset,Offset,Offset,double) splineSegment(List<Offset> p,double t){
    final seg=t.clamp(0.0,1.0).toDouble()*(p.length-1),i=math.min(p.length-2, (t.clamp(0.0,1.0).toDouble()*(p.length-1)).floor());
    final a=p[math.max(0,i-1)],b=p[i],c=p[i+1],d=p[math.min(p.length-1,i+2)];
    return (b*2,c-a,a*2-b*5+c*4-d,-a+b*3-c*3+d,seg-i);
  }
  static Offset evaluate(List<Offset> p,double t,{bool spline=false}){
    if(spline&&p.length>2){final (a,b,c,d,u)=splineSegment(p,t);return (a+b*u+c*(u*u)+d*(u*u*u))*.5;}
    final v=List<Offset>.of(p);for(var n=v.length-1;n>0;n--){for(var i=0;i<n;i++){v[i]=v[i]*(1-t)+v[i+1]*t;}}return v.first;
  }
  static Offset tangent(List<Offset> p,double t,Offset fallback,{bool spline=false}){
    final Offset d;
    if(spline&&p.length>2){final (_,b,c,q,u)=splineSegment(p,t);d=(b+c*(2*u)+q*(3*u*u))*.5;}
    else{d=evaluate([for(var i=1;i<p.length;i++)(p[i]-p[i-1])*(p.length-1).toDouble()],t);}
    return d.distanceSquared>1e-8?d/d.distance:fallback;
  }
  List<Offset> displaced(List<double> offsets){if(offsets.length!=coordinateCount||offsets.any((v)=>!v.isFinite||v.abs()>1e9))throw const FormatException('Path変形サイズ不正');return [for(var i=0;i<points.length;i++)points[i]+Offset(offsets[i*2],offsets[i*2+1])];}
  static double closest(List<Offset> p,List<Offset> samples,Offset q,{bool spline=false,PuppetPathEvaluator667? evaluator}){var best=double.infinity,k=0;for(var i=0;i<samples.length;i++){final d=(samples[i]-q).distanceSquared;if(d<best){best=d;k=i;}}final n=samples.length-1;var a=math.max(0,k-1)/n,b=math.min(n,k+1)/n;double distance(double t)=>((evaluator?.position(t)??evaluate(p,t,spline:spline))-q).distanceSquared;for(var i=0;i<14;i++){final l=(2*a+b)/3,r=(a+2*b)/3;if(distance(l)<distance(r)){b=r;}else{a=l;}}final t=(a+b)/2;return distance(t)<best?t:k/n;}
  static Offset into(List<double> from,List<double> to,Offset p){final (x,y)=PuppetGridDeformer612.inverse(to,from[0]*p.dx+from[2]*p.dy+from[4],from[1]*p.dx+from[3]*p.dy+from[5]);return Offset(x,y);}
  // Rest frames depend only on the authored geometry and transforms, never
  // the posed control points. Compare exact snapshots to allow immutable
  // document copies and to invalidate after editing. Bound retained memory.
  static final _restCache666=<_PathRest666>[];
  static int _restVertices666=0;
  List<(double,Offset,Offset)> restFrames666(PuppetPart basePath,PuppetPart base,{List<double>? source671}){
    final original=source671??base.vertices;
    // Compare the exact authored spans before allocating a flattened key.
    // Identical documents or immutable copies still share rest correspondence.
    final pathMatrix=basePath.matrix,partMatrix=base.matrix;
    final prefixSize=2+points.length*2+pathMatrix.length+partMatrix.length;
    bool same726(List<double> key){
      if(key.length!=prefixSize+original.length||key[0]!=(spline?1.0:0.0)||key[1]!=points.length.toDouble())return false;
      var at=2;
      for(final p in points){if(key[at++]!=p.dx||key[at++]!=p.dy)return false;}
      for(final v in pathMatrix){if(key[at++]!=v)return false;}
      for(final v in partMatrix){if(key[at++]!=v)return false;}
      for(final v in original){if(key[at++]!=v)return false;}
      return true;
    }
    for(var i=0;i<_restCache666.length;i++){
      final entry=_restCache666[i];if(same726(entry.key)){_restCache666.removeAt(i);_restCache666.add(entry);return entry.frames;}
    }
    final evaluator=PuppetPathEvaluator667(points,spline:spline);
    final samples=[for(var i=0;i<=32;i++)evaluator.position(i/32)];
    final space=_PathSpace667(base.matrix,basePath.matrix);
    final frames=List<(double,Offset,Offset)>.unmodifiable([for(var i=0;i<original.length;i+=2) frame666(space.map(Offset(original[i],original[i+1])),samples,evaluator:evaluator)]);
    if(frames.length<=16000){while(_restCache666.isNotEmpty&&(_restCache666.length>=16||_restVertices666+frames.length>16000)){_restVertices666-=_restCache666.removeAt(0).frames.length;}final key=[spline?1.0:0.0,points.length.toDouble(),for(final p in points)...[p.dx,p.dy],...pathMatrix,...partMatrix,...original];_restCache666.add(_PathRest666(key,frames));_restVertices666+=frames.length;}
    return frames;
  }
  (double,Offset,Offset) frame666(Offset q,List<Offset> samples,{PuppetPathEvaluator667? evaluator}){final e=evaluator??PuppetPathEvaluator667(points,spline:spline);final t=closest(points,samples,q,spline:spline,evaluator:e);return (t,e.position(t),e.direction(t,const Offset(1,0)));}
  /// Exact affine subset of the Path transport: any uniformly translated
  /// curve, or a rigidly rotated/translated control polygon. The original t
  /// cancels algebraically for nondegenerate tangents, including endpoints.
  /// The final GPU clip check rejects degenerate-tangent or precision cases.
  List<double>? worldAffine666(PuppetPart path,PuppetPart child,List<double> offsets,{List<double>? inputWorld723,List<Offset>? prepared725}){
    final dest=prepared725??displaced(offsets);List<double> local;
    if(List.generate(points.length,(i)=>offsets[2*i]==offsets[0]&&offsets[2*i+1]==offsets[1]).every((v)=>v)){
      local=[1,0,0,1,offsets[0],offsets[1]];
    }else{
      var end=1;for(var i=2;i<points.length;i++){if((points[i]-points[0]).distanceSquared>(points[end]-points[0]).distanceSquared)end=i;}
      final a=points[end]-points[0],b=dest[end]-dest[0],la=a.distance,lb=b.distance;
      if(!la.isFinite||!lb.isFinite||la<=1e-4||lb<=1e-4||(la-lb).abs()>1e-10*la)return null;
      final u=a/la,v=b/lb,c=u.dx*v.dx+u.dy*v.dy,s=u.dx*v.dy-u.dy*v.dx;
      local=[c,s,-s,c,dest[0].dx-c*points[0].dx+s*points[0].dy,dest[0].dy-s*points[0].dx-c*points[0].dy];
      // A genuine bend, scale or reflection must not enter the rigid path.
      for(var i=0;i<points.length;i++){final q=points[i]-points[0],r=dest[i]-dest[0];if((Offset(c*q.dx-s*q.dy,s*q.dx+c*q.dy)-r).distance>1e-10*la)return null;}
    }
    final g=path.matrix;
    final (ix,iy)=PuppetGridDeformer612.inverse(g,1,0,vector:true);final (jx,jy)=PuppetGridDeformer612.inverse(g,0,1,vector:true);final (tx,ty)=PuppetGridDeformer612.inverse(g,0,0);
    final inv=[ix,iy,jx,jy,tx,ty];
    final m=composeWorld723(g,composeWorld723(local,composeWorld723(inv,inputWorld723??child.matrix)));
    return m.every((v)=>v.isFinite&&v.abs()<=1e9)?m:null;
  }
  /// Affine composition a(b(point)) in the common world coordinate system.
  static List<double> composeWorld723(List<double> a,List<double> b)=>[a[0]*b[0]+a[2]*b[1],a[1]*b[0]+a[3]*b[1],a[0]*b[2]+a[2]*b[3],a[1]*b[2]+a[3]*b[3],a[0]*b[4]+a[2]*b[5]+a[4],a[1]*b[4]+a[3]*b[5]+a[5]];
  List<double> apply(PuppetPart path,PuppetPart basePath,PuppetPart base,PuppetPart posed,List<double> offsets,{void Function(PuppetCurveTransport668)? gpu668}){
    if(base.raw['type']!='Part'||base.parent!=path.index||base.raw['lockToRoot']==true||posed.mesh==null||base.mesh==null||base.vertices.length!=posed.vertices.length)throw const FormatException('Path直接Partのみ対応');
    return transport671(path,basePath,base,posed,null,posed.vertices,offsets,gpu668:gpu668);
  }
  /// The same tangent transport for a child control polygon or a leaf mesh.
  /// Source correspondence is authored; current coordinates include child keys.
  List<double> transport671(PuppetPart path,PuppetPart basePath,PuppetPart base,PuppetPart posed,List<double>? source,List<double> xy,List<double> offsets,{void Function(PuppetCurveTransport668)? gpu668,bool descendant708=false,List<Offset>? prepared724,PuppetPathEvaluator667? preparedEvaluator725,void Function(List<(double,Offset,Offset)>)? rest725}){
    final original=source??base.vertices;
    if((!descendant708&&(base.parent!=path.index||posed.parent!=path.index))||(descendant708&&(base.raw['type']!='Part'||posed.raw['type']!='Part'))||original.length!=xy.length||original.isEmpty||original.length.isOdd||original.any((v)=>!v.isFinite||v.abs()>1e9)||xy.any((v)=>!v.isFinite||v.abs()>1e9))throw const FormatException('Path子座標不正');
    final dest=prepared724??displaced(offsets),frames=source==null?restFrames666(basePath,base):restFrames666(basePath,base,source671:source),out=<double>[];
    final transport=<(double,double,double)>[];
    final samples724=<(double,Offset), (Offset,Offset)>{};
    rest725?.call(frames);
    final evaluator=preparedEvaluator725??PuppetPathEvaluator667(dest,spline:spline),toPath=_PathSpace667(posed.matrix,path.matrix),toChild=_PathSpace667(path.matrix,posed.matrix);
    // Find t on undeformed child geometry, then transport current geometry
    // in the old tangent/normal frame (nicxlive deformChildren).
    for(var i=0;i<xy.length;i+=2){final (t,a,u)=frames[i~/2];final (b,v)=t==0.0||t==1.0?samples724.putIfAbsent((t,u),()=> (evaluator.position(t),evaluator.direction(t,u))):(evaluator.position(t),evaluator.direction(t,u));final r=toPath.map(Offset(xy[i],xy[i+1]))-a;final along=r.dx*u.dx+r.dy*u.dy,normal=-r.dx*u.dy+r.dy*u.dx;if(gpu668!=null)transport.add((t,along,normal));final result=toChild.map(b+v*along+Offset(-v.dy,v.dx)*normal);if(!result.dx.isFinite||!result.dy.isFinite||result.dx.abs()>1e9||result.dy.abs()>1e9)throw const FormatException('Path変形範囲不正');out.addAll([result.dx,result.dy]);}if(gpu668!=null)gpu668(PuppetCurveTransport668(dest,spline,path.matrix,transport));return out;
  }
}

class _PathRest666 {
  final List<double> key;
  final List<(double,Offset,Offset)> frames;
  _PathRest666(this.key,this.frames);
}

/// Per-evaluation reusable curve workspace. Control data is snapshotted; the
/// scratch polygon is reset for every call. Keep the old arithmetic order,
/// including the unscaled Catmull–Rom segment derivative and tangent fallback.
class PuppetPathEvaluator667 {
  PuppetPathEvaluator667(List<Offset> controls,{bool spline=false})
    :points=List<Offset>.unmodifiable(controls),_scratch=List<Offset>.filled(controls.length,Offset.zero),
     _derivatives=[for(var i=1;i<controls.length;i++)(controls[i]-controls[i-1])*(controls.length-1).toDouble()],
     _segments=spline&&controls.length>2?[for(var i=0;i<controls.length-1;i++)_coefficients(controls,i)]:const [] {
    if(points.length<2||points.length>8)throw const FormatException('Path制御点数不正');
  }
  final List<Offset> points,_scratch,_derivatives;
  final List<(Offset,Offset,Offset,Offset)> _segments;
  static (Offset,Offset,Offset,Offset) _coefficients(List<Offset> p,int i){
    final a=p[math.max(0,i-1)],b=p[i],c=p[i+1],d=p[math.min(p.length-1,i+2)];
    return (b*2,c-a,a*2-b*5+c*4-d,-a+b*3-c*3+d);
  }
  (int,double) _segment(double t){final seg=t.clamp(0.0,1.0).toDouble()*(points.length-1),i=math.min(points.length-2,(t.clamp(0.0,1.0).toDouble()*(points.length-1)).floor());return (i,seg-i);}
  Offset _bezier(List<Offset> p,double t){
    for(var i=0;i<p.length;i++){_scratch[i]=p[i];}
    for(var n=p.length-1;n>0;n--){for(var i=0;i<n;i++){_scratch[i]=_scratch[i]*(1-t)+_scratch[i+1]*t;}}
    return _scratch.first;
  }
  Offset position(double t){
    if(_segments.isEmpty)return _bezier(points,t);
    final (i,u)=_segment(t);final (a,b,c,d)=_segments[i];return (a+b*u+c*(u*u)+d*(u*u*u))*.5;
  }
  Offset derivative668(double t){
    final Offset d;
    if(_segments.isEmpty){d=_bezier(_derivatives,t);}else{final (i,u)=_segment(t);final (_,b,c,q)=_segments[i];d=(b+c*(2*u)+q*(3*u*u))*.5;}
    return d;
  }
  Offset direction(double t,Offset fallback){final d=derivative668(t);return d.distanceSquared>1e-8?d/d.distance:fallback;}
}

/// Preserve the original from-world/to-local calculation order but compute
/// the destination determinant only once for a whole mesh.
class _PathSpace667 {
  _PathSpace667(this.from,this.to):det=to[0]*to[3]-to[1]*to[2]{if(!det.isFinite||det.abs()<1e-12)throw const FormatException('Grid逆変換不可');}
  final List<double> from,to;final double det;
  Offset map(Offset p){final a=from[0]*p.dx+from[2]*p.dy+from[4]-to[4],b=from[1]*p.dx+from[3]*p.dy+from[5]-to[5];return Offset((to[3]*a-to[2]*b)/det,(-to[1]*a+to[0]*b)/det);}
}

/// CPU rest correspondence, current tangent-frame coordinates and posed controls.
/// Immutable draw metadata; canonical CPU pose is retained for every consumer.
class PuppetCurveTransport668 {
  PuppetCurveTransport668(List<Offset> p,this.spline,List<double> m,List<(double,double,double)> f,{this.parent688,this.fused723,this.pair724}):points=List.unmodifiable(p),matrix=List.unmodifiable(m),frames=List.unmodifiable(f);
  final List<Offset> points;final bool spline;final List<double> matrix;final List<(double,double,double)> frames;
  final PuppetCurveTransport668? parent688;
  /// Optional last non-rigid filter with its following rigid stages folded
  /// into the world matrix. This object remains the terminal-curve fallback.
  final PuppetCurveTransport668? fused723;
  final PuppetPathPair724? pair724;
}

/// Two mixed nonrigid filters, optionally separated/followed by proven rigid
/// stages. The second input matrix stays distinct from its final output map.
class PuppetPathPair724 {
  PuppetPathPair724(this.first,List<(double,Offset,Offset)> rest,{List<double>? input725,this.prefix726,List<(double,Offset,Offset)>? middleRest726,List<double>? middleInput726}):rest=List.unmodifiable(rest),input725=input725==null?null:List<double>.unmodifiable(input725),middleRest726=middleRest726==null?null:List.unmodifiable(middleRest726),middleInput726=middleInput726==null?null:List.unmodifiable(middleInput726);
  final PuppetCurveTransport668? prefix726;
  final List<(double,Offset,Offset)>? middleRest726;
  final List<double>? middleInput726;
  final PuppetCurveTransport668 first;
  final List<(double,Offset,Offset)> rest;
  final List<double>? input725;
}
