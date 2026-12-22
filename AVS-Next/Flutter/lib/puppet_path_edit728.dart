import 'dart:math' as math;
import 'dart:ui';
import 'puppet_document.dart';
import 'puppet_path614.dart';
import 'puppet_keys609.dart';

/// Editing operations shared by mouse, keyboard and touch controls.
class PuppetPathEdit728 {
  static bool canDefine(PuppetDocument doc,int index){
    try{
      if(!doc.canChangePathCurve616(index)||!PuppetPath614.directDynamicScope689(doc,index))return false;
      final path=doc.parts[index];
      // Alternate point representations and opaque indexed attributes are not
      // resized until their migration contracts are known.
      if(path.raw['vertices'] is! List||path.raw.containsKey('controlPoints')||path.raw.keys.any((k)=>!const {'uuid','name','type','enabled','zsort','transform','lockToRoot','vertices','curve_type','curveType','physics_only','dynamic_deformation','children','translateChildren','opacity','avs_visible','physicsType'}.contains(k)))return false;
      if(['automation','animations'].any((k)=>doc.root[k]!=null&&(doc.root[k] is! List||(doc.root[k] as List).isNotEmpty)))return false;
      final ids=<Object?>{path.raw['uuid'],for(final p in doc.parts.where((p)=>p.parent==index))p.raw['uuid']};
      var parent=path.parent;while(parent!=null){final p=doc.parts[parent];ids.add(p.raw['uuid']);parent=p.parent;}
      final all=doc.parts.map((p)=>p.raw['uuid']).toList();if(all.any((id)=>id is! int)||all.toSet().length!=all.length)return false;
      for(final p in doc.parameters){final bs=p['bindings'];if(bs==null)continue;if(bs is! List||bs.any((b)=>b is! Map||!all.contains(b['node'])||ids.contains(b['node'])))return false;}
      return true;
    }catch(_){return false;}
  }
  static void validate(List<Offset> points){
    if(points.length<2||points.length>8||points.any((p)=>!p.dx.isFinite||!p.dy.isFinite||p.dx.abs()>1e9||p.dy.abs()>1e9))throw const FormatException('Path: 2–8 finite control points required');
    for(var i=1;i<points.length;i++){if((points[i]-points[i-1]).distance<=1e-4)throw const FormatException('Path: adjacent points overlap');}
  }
  static PuppetDocument define(PuppetDocument doc,int index,List<Offset> points){
    if(!canDefine(doc,index))throw const FormatException('Define: existing rig or unsupported Path attributes');
    validate(points);
    return doc.changed(index,(r)=>r['vertices']=[for(final p in points)...[p.dx,p.dy]]);
  }
  /// A multi-point gesture is one key edit / one undo transaction.
  static PuppetDocument transform(PuppetDocument doc,PuppetKey609 key,int index,List<Offset> displayed,List<Offset> edited){
    validate(edited);
    if(displayed.length!=edited.length||edited.length*2!=PuppetKey609.coordinateCount(doc.parts[index]))throw const FormatException('Path transform point count');
    final values=key.resolvedOffsets685(doc,index);
    for(var i=0;i<edited.length;i++){final delta=edited[i]-displayed[i];values[2*i]+=delta.dx;values[2*i+1]+=delta.dy;}
    return key.write(doc,index,values);
  }
  static List<Offset> rotate(List<Offset> points,int pivot,int drag,Offset start,Offset end){
    if(pivot<0||pivot>=points.length||drag<0||drag>=points.length)throw const FormatException('Path: pivot index');
    final c=points[pivot],a=start-c,b=end-c;if(pivot==drag||a.distanceSquared<1e-12||b.distanceSquared<1e-12)return List.of(points);
    final angle=math.atan2(b.dy,b.dx)-math.atan2(a.dy,a.dx),co=math.cos(angle),si=math.sin(angle);
    return [for(var i=0;i<points.length;i++)if((drag>pivot&&i>pivot)||(drag<pivot&&i<pivot))c+Offset(co*(points[i].dx-c.dx)-si*(points[i].dy-c.dy),si*(points[i].dx-c.dx)+co*(points[i].dy-c.dy))else points[i]];
  }
  static Offset along(List<Offset> rest,Offset target,{required bool spline}){
    final samples=[for(var i=0;i<=64;i++)PuppetPath614.evaluate(rest,i/64,spline:spline)];
    return PuppetPath614.evaluate(rest,PuppetPath614.closest(rest,samples,target,spline:spline),spline:spline);
  }
  static List<Offset> insert(List<Offset> points,Offset point){
    if(points.length>=8)throw const FormatException('Path: maximum 8 points');
    // Insert beside the closest control polygon segment (not an arbitrary
    // append). Actual click coordinates remain the new rest control point.
    var at=1;var best=double.infinity;
    for(var i=1;i<points.length;i++){final a=points[i-1],v=points[i]-a,d=point-a;final t=v.distanceSquared==0?0.0:((d.dx*v.dx+d.dy*v.dy)/v.distanceSquared).clamp(0.0,1.0).toDouble();final dist=(d-v*t).distanceSquared;if(dist<best){best=dist;at=i;}}
    final result=List<Offset>.of(points)..insert(at,point);validate(result);return result;
  }
  static List<Offset> remove(List<Offset> points,int index){
    if(points.length<=2||index<0||index>=points.length)throw const FormatException('Path: minimum 2 points');
    final result=List<Offset>.of(points)..removeAt(index);validate(result);return result;
  }
}
