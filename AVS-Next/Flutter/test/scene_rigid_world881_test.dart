
import 'package:avs_next/scene_rigid_world881.dart';
import 'package:flutter_test/flutter_test.dart';

RigidBody881 body(String id,RigidShape881 shape,List<double> p,{List<double> h=const [.2,.2,.2],
  List<double> v=const [0,0,0], bool active=true,double mass=1,double bounce=0,double friction=.6})=>
  RigidBody881(id:id,shape:shape,position:p,halfExtents:h,velocity:v,dynamic:active,
    mass:mass,restitution:bounce,friction:friction);

void main(){
  test('sphere rebounds, finite passive floor must not catch a distant object',(){
    final floor=body('floor',RigidShape881.plane,[0,0,0],h:[2,0,2],active:false,bounce:.8);
    final on=body('on',RigidShape881.sphere,[0,1,0],bounce:.8);
    final off=body('off',RigidShape881.sphere,[3,1,0],bounce:.8);
    final frames=RigidWorld881(bodies:[on,off,floor]).bake(durationSeconds:1.017,outputHz:60);
    expect(frames.last.timeSeconds,1.017);expect(frames.length,63);
    expect(frames.any((f)=>f.timeSeconds>.35&&f.velocities['on']![1]>2.5),isTrue);
    expect(frames.map((f)=>f.positions['on']![1]).reduce((a,b)=>a<b?a:b),greaterThan(.19));
    expect(frames.last.positions['off']![1],lessThan(-3.9));
    expect(frames.last.positions['floor'],[0,0,0]);
  });
  test('mass and elastic restitution on head-on sphere collision, stable ID order',(){
    final a=body('A',RigidShape881.sphere,[-1,0,0],v:[2,0,0],bounce:1);
    final b=body('B',RigidShape881.sphere,[0,0,0],mass:3,bounce:1);
    List<RigidFrame881> run(List<RigidBody881> list)=>RigidWorld881(bodies:list,gravity:[0,0,0]).bake(durationSeconds:.8);
    final first=run([a,b]),second=run([b,a]);
    expect(first.last.velocities['A']![0],closeTo(-1,1e-12));
    expect(first.last.velocities['B']![0],closeTo(1,1e-12));
    expect(first.map((f)=>f.positions),second.map((f)=>f.positions));
    expect(first.map((f)=>f.velocities),second.map((f)=>f.velocities));
  });
  test('Coulomb friction stops sliding and box/sphere stack stays supported',(){
    final floor=body('floor',RigidShape881.plane,[0,0,0],h:[4,0,4],active:false);
    final slide=body('slide',RigidShape881.box,[-2,.2,-1],v:[2,0,0]);
    final base=body('base',RigidShape881.box,[1,.22,0]);
    final cap=body('cap',RigidShape881.box,[1,.64,0]);
    final ball=body('ball',RigidShape881.sphere,[1,1.1,0]);
    final end=RigidWorld881(bodies:[floor,ball,cap,base,slide]).bake(durationSeconds:3).last;
    expect(end.positions['base']![1],closeTo(.2,.012));
    expect(end.positions['cap']![1],closeTo(.6,.012));
    expect(end.positions['ball']![1],closeTo(1,.015));
    expect(end.positions['slide']![0],inInclusiveRange(-1.8,-1.3));
    expect(end.velocities['slide']![0],closeTo(0,1e-8));
  });
  test('adaptive stepping catches fast box impact; malformed or excessive requests fail loudly',(){
    final thin=body('thin',RigidShape881.box,[0,0,0],h:[.1,.6,.6],active:false,bounce:1);
    final fast=body('fast',RigidShape881.sphere,[-1,0,0],v:[25,0,0],bounce:1);
    final result=RigidWorld881(bodies:[thin,fast],gravity:[0,0,0]).bake(durationSeconds:.1).last;
    expect(result.velocities['fast']![0],closeTo(-25,1e-8));
    expect(()=>RigidWorld881(bodies:[fast,fast]).bake(durationSeconds:.1),throwsFormatException);
    expect(()=>RigidWorld881(bodies:[fast]).bake(durationSeconds:double.nan),throwsFormatException);
    final tiny=body('tiny',RigidShape881.sphere,[0,1,0],h:[.005,.005,.005],v:[100,0,0]);
    expect(()=>RigidWorld881(bodies:[tiny]).bake(durationSeconds:.1),throwsFormatException);
  });
}

