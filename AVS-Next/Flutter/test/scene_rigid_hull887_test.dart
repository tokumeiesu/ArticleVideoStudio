
import 'package:avs_next/scene_rigid_world881.dart';
import 'package:flutter_test/flutter_test.dart';

const wedge=<List<double>>[[-1,-.5,-.6],[-1,-.5,.6],[-1,.6,-.6],[-1,.6,.6],[1,-.5,-.6],[1,-.5,.6]];
RigidBody881 hull(List<List<double>> vertices)=>RigidBody881(id:'hull',shape:RigidShape881.hull,
  position:[10,2,1],halfExtents:[0,0,0],hullVertices:vertices,dynamic:false,restitution:0,friction:0);
RigidBody881 moving(RigidShape881 shape,List<double> center,{List<double> velocity=const [0,0,0]})=>
  RigidBody881(id:'mover',shape:shape,position:center,halfExtents:[.13,.13,.13],velocity:velocity,
    restitution:0,friction:0);
List<RigidFrame881> run(RigidShape881 shape,List<double> center,{List<List<double>> vertices=wedge,
    List<double> gravity=const [0,-9.81,0],double duration=1})=>
  RigidWorld881(bodies:[hull(vertices),moving(shape,center)],gravity:gravity).bake(durationSeconds:duration);
void main(){
  for(final shape in [RigidShape881.sphere,RigidShape881.box]){
    test('$shape slides along the actual wedge and skips its empty AABB corner',(){
      final actual=run(shape,[0,1,0],duration:.8);
      expect(actual.last.positions['mover']![0],greaterThan(.5));
      expect(actual.any((f)=>f.timeSeconds>.43&&f.velocities['mover']![0]>1.1),isTrue);
      expect(actual.last.positions['hull'],[10,2,1]);
      final miss=run(shape,[.8,.5,0],gravity:[0,0,0],duration:.25);
      expect(miss.last.positions['mover'],[.8,.5,0]);
    });
  }
  test('point order, duplicate vertices, and interior vertices do not change the sampled wedge',(){
    final order=[wedge.last,...wedge.reversed,[0.0,-.35,0.0],wedge.first];
    final a=run(RigidShape881.sphere,[0,1,0]),b=run(RigidShape881.sphere,[0,1,0],vertices:order);
    expect(b.map((f)=>f.positions),a.map((f)=>f.positions));
    expect(b.map((f)=>f.velocities),a.map((f)=>f.velocities));
  });
  test('a hull is passive, closed, finite and bounded in complexity',(){
    final coplanar=[[0.0,0.0,0.0],[1.0,0.0,0.0],[1.0,0.0,1.0],[0.0,0.0,1.0]];
    final nonfinite=[[double.nan,0.0,0.0],...wedge];
    final tooMany=[...wedge,for(var i=0;i<64;i++)[i/64,-.35,0.0]];
    for(final invalid in [coplanar,nonfinite,tooMany,wedge.take(3).toList()]){
      expect(()=>run(RigidShape881.sphere,[0,1,0],vertices:invalid),throwsFormatException);
    }
    final dynamic=RigidBody881(id:'bad',shape:RigidShape881.hull,position:[0,0,0],halfExtents:[0,0,0],hullVertices:wedge);
    expect(()=>RigidWorld881(bodies:[dynamic]).bake(durationSeconds:0),throwsFormatException);
  });
}
