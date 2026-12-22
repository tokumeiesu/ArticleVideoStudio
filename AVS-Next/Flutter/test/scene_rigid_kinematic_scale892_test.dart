
import 'dart:math' as math;
import 'package:avs_next/scene_rigid_world881.dart';
import 'package:flutter_test/flutter_test.dart';

const faces=<List<int>>[[0,1,2],[0,2,3]];
const floor=<List<double>>[[-1,.25,-1],[1,.25,-1],[1,.25,1],[-1,.25,1]];
RigidKinematicPose889 k(double t,List<double>? scale,{List<double> p=const [0,0,0],
  List<List<double>>? orientation})=>RigidKinematicPose889(timeSeconds:t,position:p,orientation:orientation,scale:scale);
RigidBody881 mesh(List<List<double>> v,List<RigidKinematicPose889>? track,{double friction=0})=>
 RigidBody881(id:'floor',shape:RigidShape881.mesh,position:[0,0,0],halfExtents:[0,0,0],
  meshVertices:v,meshTriangles:faces,kinematicPoses:track,dynamic:false,restitution:0,friction:friction);
RigidBody881 body(RigidShape881 shape,List<double> pos,{double friction=0})=>
 RigidBody881(id:'body',shape:shape,position:pos,halfExtents:[.12,.12,.12],restitution:0,friction:friction);
void main(){
  for(final shape in [RigidShape881.sphere,RigidShape881.box]){
    test('growing Y axis lifts $shape by geometry and transfers vertical surface velocity',(){
      final ramp=mesh(floor,[k(0,[1,1,1]),k(1,[1,2,1])]);
      final active=body(shape,[0,.37,0]);
      final out=RigidWorld881(bodies:[ramp,active]).bake(durationSeconds:1).last;
      expect(out.positions['floor'],[0,0,0]);expect(out.scales['floor'],[1,2,1]);
      expect(out.positions['body']![1],closeTo(.62,.002));
      expect(out.velocities['body']![1],closeTo(.25,.002));
      final still=RigidWorld881(bodies:[mesh(floor,[k(0,null),k(1,null)]),active]).bake(durationSeconds:1).last;
      expect(still.positions['body']![1],closeTo(.37,.002));
    });
  }
  test('stretching along X moves a frictional contact tangentially',(){
    final flat=[for(final v in floor)[v[0],0.0,v[2]]];
    final ramp=mesh(flat,[k(0,[1,1,1]),k(1,[2,1,1])],friction:1);
    final active=body(RigidShape881.sphere,[.4,.12,0],friction:1);
    final out=RigidWorld881(bodies:[ramp,active]).bake(durationSeconds:1).last;
    expect(out.positions['body']![0],inInclusiveRange(.77,.801));
    expect(out.velocities['body']![0],closeTo(out.positions['body']![0]/2,.006));
    expect(out.positions['body']![1],closeTo(.12,.002));
  });
  test('oblique surface under nonuniform scale and rotation matches explicitly transformed static triangles',(){
    final ramp=<List<double>>[[-1,-.4,-1],[1,.4,-1],[1,.4,1],[-1,-.4,1]];
    final c=math.sqrt(.5),rot=[[c,0.0,-c],[0.0,1.0,0.0],[c,0.0,c]],scale=[1.5,2.0,.75],p=[.3,0.0,.2];
    final world=[for(final v in ramp)[for(var d=0;d<3;d++)
      p[d]+v[0]*scale[0]*rot[0][d]+v[1]*scale[1]*rot[1][d]+v[2]*scale[2]*rot[2][d]]];
    for(final shape in [RigidShape881.sphere,RigidShape881.box]){
      final a=body(shape,[.3,1,.2]);
      final ref=RigidWorld881(bodies:[mesh(world,null),a]).bake(durationSeconds:.65);
      final tracked=mesh(ramp,[k(0,scale,p:p,orientation:rot),k(.65,scale,p:p,orientation:rot)]);
      final result=RigidWorld881(bodies:[tracked,a]).bake(durationSeconds:.65);
      for(var i=0;i<ref.length;i++){
        for(var d=0;d<3;d++)expect(result[i].positions['body']![d],closeTo(ref[i].positions['body']![d],1e-8));
      }
    }
  });
  test('scale validates, preserves absent identity and rejects unsafe motion',(){
    for(final bad in [
      [1.0,0.0,1.0],[1.0,-1.0,1.0],[1.0,1.0,double.nan],[1.0,101.0,1.0],[1.0,1.0],
    ]){
      expect(()=>RigidWorld881(bodies:[mesh(floor,[k(0,null),k(1,bad)])]).bake(durationSeconds:1),throwsFormatException);
    }
    final rigid=RigidBody881(id:'unsupported',shape:RigidShape881.box,position:[0,0,0],halfExtents:[1,1,1],
      dynamic:false,kinematicPoses:[k(0,null),k(1,[2,1,1])]);
    expect(()=>RigidWorld881(bodies:[rigid]).bake(durationSeconds:1),throwsFormatException);
    final fast=mesh(floor,[k(0,null),k(.1,[99,1,1])]);
    expect(()=>RigidWorld881(bodies:[fast,body(RigidShape881.sphere,[0,1,0])]).bake(durationSeconds:.1),throwsFormatException);
  });
}
