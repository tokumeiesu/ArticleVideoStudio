import 'dart:math' as math;
import 'scene_curve_editor851.dart';
import 'scene_rigid_motion873.dart';
import 'modeling_chrome.dart' show modelingAxisVector;

/// A single active body against an infinite passive plane.
/// Display coordinates are Blender-facing Z-up (scene storage is Y-up).
Map<String,List<SceneCurveKey851>> rigidIncline874({
  required int first, required int last, required int rate,
  required List<double> position, required List<double> velocity,
  required double plane, required double slope, required double azimuth,
  required double gravity, required double restitution, required double friction,
  required RigidCollision873 collision, required double extent,RigidBakeSamples880? cadence,
}) {
  if(slope==0)return rigidMotion873(first:first,last:last,rate:rate,position:position,velocity:velocity,
    plane:plane,gravity:gravity,restitution:restitution,friction:friction,collision:collision,extent:extent,cadence:cadence);
  if(position.length!=3||velocity.length!=3||rate<1||first<0||last<=first||last-first>30*rate||
    [...position,...velocity,plane,slope,azimuth,gravity,restitution,friction,extent].any((v)=>!v.isFinite)||
    position.any((v)=>v.abs()>1000)||velocity.any((v)=>v.abs()>100)||plane.abs()>1000||
    slope<0||slope>75||azimuth.abs()>360||gravity<=0||gravity>100||
    restitution<0||restitution>1||friction<0||friction>1||
    extent<0||extent>100||(collision!=RigidCollision873.origin&&extent<=0)){
    throw const FormatException('斜面の角度（0〜75°）、方向、位置、速度、設定範囲を確認してください。');
  }
  final tilt=slope*math.pi/180, dir=azimuth*math.pi/180;
  final s=math.sin(tilt), c=math.cos(tilt), dx=math.cos(dir), dy=math.sin(dir);
  final up=[-s*dx,-s*dy,c], along=[c*dx,c*dy,s], side=[-dy,dx,0.0];
  double dot(List<double> a,List<double> b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2];
  final local=[position[0],position[1],position[2]-plane];
  final normalExtent=collision==RigidCollision873.origin?0.0:extent;
  final gn=gravity*c, gu=-gravity*s;
  var h=dot(local,up)-normalExtent, u=dot(local,along), v=dot(local,side);
  if(h < -1e-7) throw const FormatException('開始位置が斜面に食い込んでいます。面の高さかオブジェクトの位置を調整してください。');
  h=math.max(0,h);
  var vn=dot(velocity,up), vu=dot(velocity,along), vv=dot(velocity,side), t=0.0;
  final duration=(last-first)/rate;
  final legs=<({double from,double to,double h,double u,double v,double vn,double vu,double vv})>[];
  final hits=<int>{};
  var resting=false;
  for(var bounce=0;bounce<4096;bounce++){
    if(h==0&&vn.abs()<=.025){resting=true;break;}
    final impact=math.sqrt(vn*vn+2*gn*h);
    final dt=vn>=0?(vn+impact)/gn:(h==0?0.0:2*h/(impact-vn));
    if(dt>0)legs.add((from:t,to:t+dt,h:h,u:u,v:v,vn:vn,vu:vu,vv:vv));
    if(t+dt>duration){break;}
    t+=dt;
    final hit=first+(t*rate).round();
    if(hit>first&&hit<=last) hits.add(hit);
    u+=vu*dt+.5*gu*dt*dt; v+=vv*dt; vu+=gu*dt;
    final speed=math.sqrt(vu*vu+vv*vv);
    if(speed>0){
      final factor=math.max(0.0,speed-friction*(1+restitution)*impact)/speed;
      vu*=factor; vv*=factor;
    }
    h=0; vn=restitution*impact;
    if(vn<=.025){resting=true;break;}
  }
  // In the resting phase, gravity's tangent component and friction compete.
  // The bounded friction impulse stops motion rather than reversing it.
  final ticks=<int>{first,last,...hits};
  ticks.addAll(rigidRegularTicks880(first,last,rate,cadence));
  final ordered=ticks.toList()..sort();
  if(!resting&&legs.isNotEmpty&&legs.last.to<duration-1e-8){
    throw const FormatException('接触回数が上限を超えました。反発または範囲を縮めてください。');
  }
  final values=<List<double>>[];
  var legIndex=0;
  var contactTime=t;
  List<double> world(double a,double b,double n)=>[
    for(var i=0;i<3;i++)a*along[i]+b*side[i]+(n+normalExtent)*up[i]+(i==2?plane:0)
  ];
  for(final tick in ordered){
    if(tick==first){values.add(position);continue;}
    final at=(tick-first)/rate;
    var inFlight=false;
    while(legIndex<legs.length&&legs[legIndex].to<=at){legIndex++;}
    if(legIndex<legs.length){
        final l=legs[legIndex];
        final dt=math.max(0.0,at-l.from);
        values.add(world(l.u+l.vu*dt+.5*gu*dt*dt,l.v+l.vv*dt,
          hits.contains(tick)?0.0:math.max(0.0,l.h+l.vn*dt-.5*gn*dt*dt)));
        inFlight=true;
    }
    if(inFlight)continue;
    if(resting){
      while(contactTime<at-1e-10){
        final dt=math.min(1/240,at-contactTime);
        var pu=vu+gu*dt, pv=vv;
        final speed=math.sqrt(pu*pu+pv*pv);
        if(speed>0){
          final factor=math.max(0.0,speed-friction*gn*dt)/speed;
          pu*=factor; pv*=factor;
        }
        u+=(vu+pu)*dt*.5;v+=(vv+pv)*dt*.5;
        vu=pu; vv=pv; contactTime+=dt;
      }
    }
    values.add(world(u,v,0));
  }
  if(values.any((p)=>p.any((v)=>!v.isFinite||v.abs()>1000))){
    throw const FormatException('生成位置が範囲を超えています。初速や範囲を縮めてください。');
  }
  final axes=[for(var axis=0;axis<3;axis++)modelingAxisVector(axis)];
  final changed=[for(var i=0;i<3;i++)i==2||values.any((p)=>(p[i]-position[i]).abs()>1e-8)];
  return {for(var i=0;i<3;i++)if(changed[i])
    'location_${'xyz'[axes[i].indexWhere((n)=>n!=0)]}':[
      for(var j=0;j<ordered.length;j++)SceneCurveKey851(ordered[j],values[j][i]*axes[i].firstWhere((n)=>n!=0))
    ]
  };
}
