import 'dart:math' as math;
import 'scene_curve_editor851.dart';
import 'scene_rigid_incline874.dart';
import 'scene_rigid_motion873.dart';

double _dot(List<double> a,List<double> b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2];
List<double> _sub(List<double> a,List<double> b)=>[a[0]-b[0],a[1]-b[1],a[2]-b[2]];
List<double> _cross(List<double> a,List<double> b)=>[
  a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]
];
const _badSurface875=FormatException('パッシブ面には、4頂点・2三角形の凸な静止平面を指定してください。');
typedef _Edge875=(int,int);

/// Restrict this collider to a true simple quad with two triangles. A nominal
/// contact point must stay inside its finite visible surface throughout that
/// part of the baked animation. An edge departure is rejected, not simulated.
class RigidPassiveSurface875 {
  RigidPassiveSurface875._(this.corners,this.normal,this.height,this.slope,this.azimuth);
  final List<List<double>> corners;
  final List<double> normal;
  final double height,slope,azimuth;
  factory RigidPassiveSurface875(List<List<double>> vertices,List<List<int>> faces) {
    if(vertices.length!=4||faces.length!=2||
       vertices.any((v)=>v.length!=3||v.any((x)=>!x.isFinite||x.abs()>2000))||
       faces.any((f)=>f.length!=3||f.toSet().length!=3||f.any((i)=>i<0||i>=4))) {
      throw _badSurface875;
    }
    final counts=<_Edge875,int>{};
    for(final f in faces){
      for(var i=0;i<3;i++){
        final x=f[i],y=f[(i+1)%3];
        final e=x<y?(x,y):(y,x);
        counts[e]=(counts[e]??0)+1;
      }
    }
    final outside=counts.entries.where((e)=>e.value==1).map((e)=>e.key).toList();
    if(outside.length!=4||counts.values.where((c)=>c==2).length!=1)throw _badSurface875;
    final loop=<int>[0];
    for(var j=0;j<3;j++){
      final last=loop.last, next=outside
        .where((e)=>e.$1==last||e.$2==last).map((e)=>e.$1==last?e.$2:e.$1)
        .where((v)=>!loop.contains(v)).toList();
      if(next.isEmpty)throw _badSurface875;
      loop.add(next.first);
    }
    if(!outside.contains((0,loop.last)))throw _badSurface875;
    var c=[for(final i in loop)vertices[i]];
    final raw=_cross(_sub(c[1],c[0]),_sub(c[2],c[1]));
    final mag=math.sqrt(_dot(raw,raw));
    if(mag<1e-8)throw _badSurface875;
    final sign=raw[2]<0?-1:1;
    if(sign<0)c=c.reversed.toList();
    final normal=raw.map((v)=>v/mag*sign).toList();
    if(normal[2]<math.cos(75*math.pi/180)-1e-9){
      throw const FormatException('パッシブ面の傾斜は75°以下にしてください。');
    }
    for(var i=0;i<4;i++){
      if(_dot(_cross(_sub(c[(i+1)%4],c[i]),_sub(c[(i+2)%4],c[(i+1)%4])),normal)<=1e-8||
        _dot(_sub(c[i],c[0]),normal).abs()>1e-6)throw _badSurface875;
    }
    final slope=(math.acos(normal[2].clamp(0,1))*180/math.pi).clamp(0,75).toDouble();
    final azimuth=slope<1e-7?0.0:math.atan2(-normal[1],-normal[0])*180/math.pi;
    return RigidPassiveSurface875._(c,normal,_dot(c[0],normal)/normal[2],slope<1e-7?0:slope,azimuth);
  }
  double signedDistance(List<double> p)=>_dot(_sub(p,corners.first),normal);
  bool supportsPoint(List<double> p){
    for(var i=0;i<4;i++){
      final edge=_sub(corners[(i+1)%4],corners[i]);
      if(_dot(_cross(edge,_sub(p,corners[i])),normal)< -1e-6*math.sqrt(_dot(edge,edge)))return false;
    }
    return true;
  }

  Map<String,List<SceneCurveKey851>> bake({
    required int first,required int last,required int rate,
    required List<double> position, required List<double> velocity,
    required double gravity, required double restitution, required double friction,
    required RigidCollision873 collision, required double extent,RigidBakeSamples880? cadence,
  }){
    final keys=rigidDisplayMotion875(first:first,last:last,rate:rate,position:position,velocity:velocity,
      plane:height,slope:slope,azimuth:azimuth,gravity:gravity,
      restitution:restitution,friction:friction,collision:collision,extent:extent,cadence:cadence);
    if(keys.values.any((l)=>l.length>2048)){
      throw const FormatException('キー上限を超えます。時間か反発を小さくしてください。');
    }
    final n=collision==RigidCollision873.origin?0.0:extent;
    // The finite plane's admissibility always uses the .879 dense contact path.
    // A coarser output cadence must not let an escaping object pass validation.
    final validation=cadence==null?keys:rigidDisplayMotion875(first:first,last:last,rate:rate,position:position,velocity:velocity,
      plane:height,slope:slope,azimuth:azimuth,gravity:gravity,restitution:restitution,friction:friction,collision:collision,extent:extent);
    final ticks=validation.values.expand((l)=>l.map((k)=>k.tick)).toSet();
    final byAxis=[validation['location_x'],validation['location_y'],validation['location_z']];
    double at(int axis,int t){
      return sampleSceneCurve851(byAxis[axis]??[],t.toDouble(),position[axis]);
    }

    var touched=false;
    for(final t in ticks){
      final p=[for(var i=0;i<3;i++)at(i,t)];
      if((signedDistance(p)-n).abs()>1e-6)continue;
      touched=true;
      if(!supportsPoint(p))throw const FormatException('接触点が選択面の外へ出ます。対象の面を広げるか、ベイク時間を短くしてください。');
    }
    if(!touched)throw const FormatException('指定範囲では選択面に接触しません。時間・開始位置を確認してください。');
    return keys;
  }
}

/// The collision surface is static in this bake. No animation, shared
/// layout remapping, parenting, or changing pose is silently sampled.
bool staticPassiveModel875(Map<String,dynamic> node){
  final l=node['legacy'];
  if(l is! Map)return true;
  return l['scene_parent_v1']==null&&l['scene_parent_animation_v1']!=true&&
    l['scene_relative_bind_v1']==null&&
    !(l['scene_pose_keys_v1'] is List&&(l['scene_pose_keys_v1'] as List).isNotEmpty)&&
    !(l['scene_curves851'] is Map&&(l['scene_curves851'] as Map).values.any((v)=>v is List&&v.isNotEmpty));
}

Map<String,List<SceneCurveKey851>> rigidDisplayMotion875({
  required int first,required int last,required int rate,
  required List<double> position,required List<double> velocity,
  required double plane,required double slope,required double azimuth,
  required double gravity,required double restitution,required double friction,
  required RigidCollision873 collision,required double extent,RigidBakeSamples880? cadence,
}){
  final legacy=rigidIncline874(first:first,last:last,rate:rate,position:position,velocity:velocity,
    plane:plane,slope:slope,azimuth:azimuth,gravity:gravity,restitution:restitution,
    friction:friction,collision:collision,extent:extent,cadence:cadence);
  // Pose.location stores Blender-facing world XYZ; Pose::apply converts that
  // into renderer coordinates once. Don't persist the renderer coordinates
  // back into the position fields. Existing saved keys are not reinterpreted.
  return {
    if(legacy['location_x'] case final x?)'location_x':x,
    if(legacy['location_z'] case final y?)'location_y':[
      for(final k in y)SceneCurveKey851(k.tick,-k.value)
    ],
    if(legacy['location_y'] case final z?)'location_z':z,
  };
}
