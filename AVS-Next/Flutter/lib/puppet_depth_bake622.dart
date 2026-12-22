import 'dart:math' as math;
import 'dart:ui';
import 'puppet_document.dart';
import 'puppet_depth619.dart';
import 'puppet_depth_view620.dart';
import 'puppet_depth_tools621.dart';
import 'puppet_grid_deformer612.dart';
import 'puppet_path614.dart';
import 'puppet_keys609.dart';

/// Local orthographic, single-cage rotation baked into the standard deform
/// binding. Inspired by nijigenerate commands/depth/bone.d's XYZ-to-XY
/// projection, NOT a DepthBone skinning implementation. Explicit local pivot,
/// positive stored depth mapped to -Z as in the AVS depth viewport.
class PuppetDepthBake622 {
  static bool allowed(PuppetDocument doc,int index){
    try {
      if(!PuppetDepth619.editable(doc,index)||PuppetDepth619.read(doc.parts[index])==null)return false;
      final p=doc.parts[index];
      if(doc.parts.any((n)=>n.raw['type']=='DepthBone'||n.raw['type']=='DepthRigRoot'||n.raw.keys.any((k)=>k.toLowerCase().contains('weld')||(k!='depths'&&k.toLowerCase().contains('depth')))))return false;
      if(p.raw['type']=='GridDeformer')return PuppetGridDeformer612.directScope617(doc,index);
      PuppetPath614.read(p);
      var parent=p.parent;
      while(parent!=null){final a=doc.parts[parent];if(a.raw['type']!='Node'||a.raw['lockToRoot']==true)return false;parent=a.parent;}
      final children=doc.parts.where((n)=>n.parent==index).toList();
      return children.isNotEmpty&&children.every((n)=>n.raw['type']=='Part'&&n.mesh!=null&&n.raw['lockToRoot']!=true&&!doc.parts.any((c)=>c.parent==n.index))&&children.fold<int>(0,(sum,n)=>sum+n.vertices.length~/2)<=2000;
    }catch(_){return false;}
  }
  static Offset center(List<Offset> points){
    if(points.isEmpty)throw const FormatException('Empty cage');
    var l=points.first.dx,r=l,t=points.first.dy,b=t;
    for(final p in points){l=math.min(l,p.dx);r=math.max(r,p.dx);t=math.min(t,p.dy);b=math.max(b,p.dy);}
    return Offset((l+r)/2,(t+b)/2);
  }
  static List<double> offsets(List<Offset> points,List<double> depths,{required double yaw,required double pitch,Offset? pivot}){
    if(points.isEmpty||points.length!=depths.length||points.any((p)=>!p.isFinite)||depths.any((v)=>!v.isFinite||v.abs()>1e9)||!yaw.isFinite||!pitch.isFinite||yaw.abs()>math.pi/2||pitch.abs()>math.pi/2)throw const FormatException('Depth rotation range');
    final origin=pivot??center(points),unit=PuppetDepthTools621.displayScale(points);
    if(!origin.isFinite)throw const FormatException('Invalid pivot');
    final out=<double>[];
    for(var i=0;i<points.length;i++){
      final p=points[i]-origin;
      final q=PuppetDepthProjection620.project(p,-depths[i]*unit,yaw,pitch);
      out.addAll([q.dx-p.dx,q.dy-p.dy]);
    }
    if(out.any((v)=>!v.isFinite||v.abs()>1e9))throw const FormatException('Depth rotation overflow');
    return out;
  }
  static PuppetDocument write(PuppetDocument doc,PuppetKey609 key,int index,{required double yaw,required double pitch,bool replace=false,bool centerPivot=true}){
    if(!allowed(doc,index))throw const FormatException('単一のGrid/Pathと有効な深度が必要です');
    final b=key.binding(doc,index);
    if(b!=null){key.validateGrid(doc,b);if(b['isSet'][key.x][key.y]==true&&!replace)throw const FormatException('既存キーの置換を許可してください');}
    final cage=PuppetDepthCage620.read(doc.parts[index]);
    return key.write(doc,index,offsets(cage.points,cage.depths,yaw:yaw,pitch:pitch,pivot:centerPivot?null:Offset.zero));
  }
}
