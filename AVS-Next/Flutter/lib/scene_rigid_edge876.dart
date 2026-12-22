import 'dart:math' as math;

import 'scene_curve_editor851.dart';
import 'scene_rigid_motion873.dart';
import 'scene_rigid_surface875.dart';

double _dot876(List<double> a,List<double> b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2];
List<double> _plus876(List<double> a,List<double> b,double scale)=>[
  for(var i=0;i<3;i++)a[i]+b[i]*scale,
];

/// A single active body on a bounded passive quad. Center projection is the
/// nominal point of contact, including for an explicitly sized body. No
/// angular/rounded edge contact; a body that has left does not collide again
/// with the zero-thickness underside.
Map<String,List<SceneCurveKey851>> rigidBakeOffEdge876(RigidPassiveSurface875 floor,{
  required int first,required int last,required int rate,
  required List<double> position,required List<double> velocity,
  required double gravity,required double restitution,required double friction,
  required RigidCollision873 collision,required double extent,RigidBakeSamples880? cadence,
}){
  if(position.length!=3||velocity.length!=3||rate<1||first<0||last<=first||
      last-first>30*rate||[...position,...velocity,gravity,restitution,friction,extent].any((x)=>!x.isFinite)||
      position.any((x)=>x.abs()>1000)||velocity.any((x)=>x.abs()>100)||
      gravity<=0||gravity>100||restitution<0||restitution>1||friction<0||friction>1||
      extent<0||extent>100||collision!=RigidCollision873.origin&&extent<=0){
    throw const FormatException('剛体の寸法・開始位置・速度・時間範囲を確認してください。');
  }
  final radius=collision==RigidCollision873.origin?0.0:extent;
  final n=floor.normal, g=[0.0,0.0,-gravity], gn=gravity*n[2];
  final gt=_plus876(g,n,gn);
  final depth=floor.signedDistance(position)-radius;
  if(depth< -1e-7&&floor.supportsPoint(position)){
    throw const FormatException('開始位置がパッシブ面に食い込んでいます。');
  }
  var air=true, escaped=depth< -1e-7;
  var p=position.toList(),v=velocity.toList(),time=0.0;
  final samples=<int,List<double>>{first:p};
  void sampleEvent(){
    final tick=first+(time*rate).round();
    if(tick>first&&tick<=last)samples[tick]=p;
  }
  void ballistic(double dt){
    p=_plus876(_plus876(p,v,dt),g,.5*dt*dt);
    v=_plus876(v,g,dt); time+=dt;
  }
  int operations=0;
  void advance(double target){
    while(target-time>1e-10){
      if(++operations>50000)throw const FormatException('接触計算が多すぎます。時間・反発を下げてください。');
      final dt=math.min(1/240,target-time);
      if(escaped){ballistic(target-time);continue;}
      if(air){
        final h=math.max(0.0,floor.signedDistance(p)-radius);
        final vn=_dot876(v,n), speed=math.sqrt(vn*vn+2*gn*h);
        final contact=vn>=0?(vn+speed)/gn:(h==0?0.0:2*h/(speed-vn));
        if(contact>dt+1e-10){ballistic(dt);continue;}
        ballistic(math.min(dt,contact));
        if(!floor.supportsPoint(p)){escaped=true;continue;}
        p=_plus876(p,n,radius-floor.signedDistance(p));
        final incoming=-_dot876(v,n), outward=math.max(0.0,incoming)*restitution;
        final tangent=_plus876(v,n,incoming), ts=math.sqrt(_dot876(tangent,tangent));
        final keep=ts==0?0.0:math.max(0.0,1-friction*math.max(0,incoming)*(1+restitution)/ts);
        air=outward>.025;
        v=[for(var i=0;i<3;i++)tangent[i]*keep+(air?outward:0)*n[i]];
        sampleEvent();
      }else{
        final q=_plus876(v,gt,dt), speed=math.sqrt(_dot876(q,q));
        final factor=speed==0?0.0:math.max(0.0,1-friction*gn*dt/speed);
        final next=q.map((x)=>x*factor).toList();
        final end=[for(var i=0;i<3;i++)p[i]+(v[i]+next[i])*.5*dt];
        if(floor.supportsPoint(end)){
          p=_plus876(end,n,radius-floor.signedDistance(end));
          v=next; time+=dt;
        }else{
          var lo=0.0,hi=1.0;
          List<double> along(double f)=>[for(var i=0;i<3;i++)p[i]+(end[i]-p[i])*f];
          for(var k=0;k<23;k++){
            final mid=(lo+hi)*.5;
            if(floor.supportsPoint(along(mid))){lo=mid;}else{hi=mid;}
          }
          p=along(lo);
          v=[for(var i=0;i<3;i++)v[i]+(next[i]-v[i])*lo];
          time+=dt*lo;
          escaped=true; air=true;
          sampleEvent();
        }
      }
    }
  }
  for(final tick in rigidRegularTicks880(first,last,rate,cadence)){
    advance((tick-first)/rate);samples[tick]=p;
  }
  advance((last-first)/rate);samples[last]=p;
  final ticks=samples.keys.toList()..sort();
  if(ticks.length>2048||samples.values.any((p)=>p.any((v)=>!v.isFinite||v.abs()>1000))){
    throw const FormatException('キー数または位置の上限を超えます。時間範囲を短くしてください。');
  }
  return {for(var axis=0;axis<3;axis++)if(axis==2||
      samples.values.any((x)=>(x[axis]-position[axis]).abs()>1e-8))
    'location_${'xyz'[axis]}':[for(final tick in ticks)SceneCurveKey851(tick,samples[tick]![axis])]};
}
