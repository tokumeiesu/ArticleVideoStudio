
import 'dart:math' as math;
import 'package:avs_next/scene_rigid_world881.dart';
import 'package:flutter_test/flutter_test.dart';
RigidBody881 box(String id,List<double> position,{bool active=true,List<double> extent=const [.5,.5,.5],List<List<double>>? basis})=>
 RigidBody881(id:id,shape:RigidShape881.box,position:position,halfExtents:extent,dynamic:active,
  orientation:basis,angularDynamics:active,friction:.7,restitution:0);
final plane=RigidBody881(id:'floor',shape:RigidShape881.plane,position:[0,0,0],
 halfExtents:[5,0,5],dynamic:false,friction:.7,restitution:0);
final floorBox=box('floor',[0,-.25,0],active:false,extent:[5,.25,5]);
final yaw=[[math.cos(.2),0.0,-math.sin(.2)],[0.0,1.0,0.0],[math.sin(.2),0.0,math.cos(.2)]];
List<RigidFrame881> stack(RigidBody881 floor,{double offset=0,bool impact=false,bool reverse=false,bool slightlyYawed=false}){
 final all=[floor,box('base',[0,.5,0]),box('middle',[0,1.505,0]),
  box('top',[offset,2.51,0],basis:slightlyYawed?yaw:null),
  if(impact)RigidBody881(id:'ball',shape:RigidShape881.sphere,position:[-1.6,2.55,-.35],halfExtents:[.4,.4,.4],
      velocity:[4.8,0,0],mass:2,friction:.3,restitution:0)];
 return RigidWorld881(bodies:reverse?all.reversed.toList():all).bake(durationSeconds:2,outputHz:60);
}
double tip(RigidFrame881 x,String id)=>math.acos(x.orientations[id]![1][1].clamp(-1,1))*180/math.pi;
void main(){
 test('three angular boxes settle on a plane and a passive box, including a yawed and shifted top',(){
   for(final support in [plane,floorBox]){
     for(final scenario in [(false,false,0.0),(true,false,0.0),(false,true,.08)]){
       final f=stack(support,reverse:scenario.$1,slightlyYawed:scenario.$2,offset:scenario.$3);
       final last=f.last;
       final p=last.positions['top']!;
       final peak=f.map((frame)=>tip(frame,'top')).reduce(math.max);
       print(['stable',support.shape,scenario,p,peak,last.angularVelocities]);
       expect(p[0],closeTo(scenario.$3,.025));expect(p[1],closeTo(2.5,.03));expect(p[2].abs(),lessThan(.025));
       expect(peak,lessThan(.3));
       expect(last.angularVelocities['top']!.every((w)=>w.abs()<.012),isTrue);
       expect(last.positions['middle']![1],closeTo(1.5,.02));
       expect(last.positions['base']![1],closeTo(.5,.02));
       expect(last.positions['floor'],support.position);
     }
   }
 });
 test('overhang and side impact produce independent rotation and real stack collapse',(){
   for(final s in [(false,.8),(true,.15)]){
     final frames=stack(floorBox,offset:s.$2,impact:s.$1);
     final top=frames.last.positions['top']!;
     final peak=frames.map((f)=>tip(f,'top')).reduce(math.max);
     print(['collapse',s,top,peak]);
     expect(top[1],lessThan(1.5));expect(top[0].abs(),greaterThan(.5));expect(peak,greaterThan(15));
     final rerun=stack(floorBox,offset:s.$2,impact:s.$1);
     for(var i=0;i<frames.length;i++){
       expect(rerun[i].positions,frames[i].positions);expect(rerun[i].orientations,frames[i].orientations);
     }
   }
 });
}

