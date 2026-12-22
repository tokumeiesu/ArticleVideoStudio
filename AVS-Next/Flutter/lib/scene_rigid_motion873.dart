import 'dart:math' as math;
import 'modeling_chrome.dart' show modelingAxisVector;
import 'scene_curve_editor851.dart';

enum RigidCollision873 {
  origin('原点（従来）'), sphere('球 (Sphere)'), box('直方体 (Box)');
  const RigidCollision873(this.label);
  final String label;
}
int _nativeAxis873(int shown)=>modelingAxisVector(shown).indexWhere((v)=>v!=0);
double _axisSign873(int shown)=>modelingAxisVector(shown)[_nativeAxis873(shown)];
List<double> rigidViewFromNative873(List<num> p)=>[
  for(var i=0;i<3;i++)p[_nativeAxis873(i)]*_axisSign873(i)
];
bool rigidCanMerge873(Map<String,List<SceneCurveKey851>> old,Map<String,List<SceneCurveKey851>> result)=>
  result.keys.every((axis)=>old[axis]?.isNotEmpty!=true);

/// Bake cadence is independent from the solver's contact and apex events.
class RigidBakeSamples880 {
 const RigidBakeSamples880(this.fps,this.step);
 final int fps,step;
 Iterable<int> between(int first,int last,int rate) sync* {
  if(fps<1||fps>120||step<1||step>120)throw const FormatException('FPS とステップの範囲は1〜120です。');
  var previous=first;
  for(var frame=step; ; frame+=step){
    final tick=first+((frame*rate+fps~/2)~/fps);
    if(tick>=last)return;
    if(tick>previous){yield tick;previous=tick;}
  }
 }
}
Iterable<int> rigidRegularTicks880(int first,int last,int rate,RigidBakeSamples880? cadence) sync* {
 if(cadence!=null){yield* cadence.between(first,last,rate);return;}
 final step=math.max(1,(rate/30).round());
 for(var tick=first+step;tick<last;tick+=step){yield tick;}
}
/// Fixed plane contact for a single non-rotating active body. Tangent velocity
/// loses friction*normalImpulse per contact (bounded Coulomb impulse); once
/// resting, friction*gravity decelerates motion. No Bullet-world dependency.
Map<String,List<SceneCurveKey851>> rigidMotion873({required int first,required int last,
    required int rate,required List<double> position,required List<double> velocity,
    required double plane,required double gravity,required double restitution,
    required double friction,required RigidCollision873 collision,required double extent,RigidBakeSamples880? cadence}) {
  final contactZ=plane+(collision==RigidCollision873.origin?0:extent);
  if(position.length!=3||velocity.length!=3||rate<1||first<0||last<=first||last-first>rate*30||
    [...position,...velocity,plane,gravity,restitution,friction,extent,contactZ].any((x)=>!x.isFinite)||
    position.any((x)=>x.abs()>1000)||velocity.any((x)=>x.abs()>100)||plane.abs()>1000||
    position[2]<contactZ||contactZ.abs()>1000||gravity<=0||gravity>100||
    restitution<0||restitution>1||friction<0||friction>1||
    extent<0||extent>100||(collision!=RigidCollision873.origin&&extent<=0)){
    throw const FormatException('寸法・開始位置・初速・表面設定・範囲を確認してください（最大30秒）');
  }
  final duration=(last-first)/rate;
  final events=<int>{first,last},hits=<int>{};
  events.addAll(rigidRegularTicks880(first,last,rate,cadence));
  void event(double t,{bool hit=false}){
    if(t<0||t>duration)return;
    final tick=first+(t*rate).round();
    if(tick>=first&&tick<=last){events.add(tick);if(hit&&tick>first)hits.add(tick);}
  }
  final air=<({double start,double end,double x,double y,double z,double vx,double vy,double vz})>[];
  var px=position[0],py=position[1],pz=position[2];
  var vx=velocity[0],vy=velocity[1],vz=velocity[2],cursor=0.0;
  for(var bounce=0;bounce<96;bounce++){
    final height=pz-contactZ,discriminant=math.sqrt(vz*vz+2*gravity*height);
    final flight=vz<0?(height==0?0.0:2*height/(discriminant-vz)):(vz+discriminant)/gravity;
    if(flight>0){
      air.add((start:cursor,end:cursor+flight,x:px,y:py,z:pz,vx:vx,vy:vy,vz:vz));
      if(vz>0)event(cursor+vz/gravity);
      cursor+=flight;event(cursor,hit:true);
      px+=flight*vx;py+=flight*vy;
    }
    final speed=math.sqrt(vx*vx+vy*vy);
    if(speed>0){
      final remaining=math.max(0.0,speed-friction*(1+restitution)*discriminant)/speed;
      vx*=remaining;vy*=remaining;
    }
    pz=contactZ;vz=discriminant*restitution;
    if(cursor>=duration||vz<=.025)break;
  }
  final speed=math.sqrt(vx*vx+vy*vy),drag=friction*gravity;
  if(drag>0)event(cursor+speed/drag);
  List<double> sample(int tick){
    if(tick==first)return position;
    final t=(tick-first)/rate;
    for(final leg in air){
      if(t<leg.end){
        final dt=t-leg.start;
        return [leg.x+dt*leg.vx,leg.y+dt*leg.vy,hits.contains(tick)?contactZ:
          math.max(contactZ,leg.z+dt*leg.vz-.5*gravity*dt*dt)];
      }
    }
    final dt=math.max(0.0,t-cursor),used=drag>0?math.min(dt,speed/drag):dt;
    final distanceFactor=speed==0?0.0:used-.5*drag*used*used/speed;
    return [px+vx*distanceFactor,py+vy*distanceFactor,contactZ];
  }
  final ticks=events.toList()..sort();
  final coords=ticks.map(sample).toList(growable:false);
  if(ticks.length>2048||coords.any((p)=>p.any((v)=>!v.isFinite||v.abs()>1000))){
    throw const FormatException('位置またはキー数の上限を超えます。初速や範囲を小さくしてください。');
  }
  return {for(var axis=0;axis<3;axis++)if(axis==2||velocity[axis]!=0)
    'location_${'xyz'[_nativeAxis873(axis)]}':[for(var i=0;i<ticks.length;i++)
       SceneCurveKey851(ticks[i],coords[i][axis]*_axisSign873(axis))]};
}
