
import 'package:avs_next/scene_rigid_world881.dart';
import 'package:flutter_test/flutter_test.dart';

const channel=<List<double>>[
 [-1.5,0,-1],[-.45,0,-1],[-.45,0,1],[-1.5,0,1],
 [.45,0,-1],[1.5,0,-1],[1.5,0,1],[.45,0,1],
 [-.45,-1,-1],[-.45,-1,1],[.45,-1,-1],[.45,-1,1],
];
const channelFaces=<List<int>>[
 [0,1,2],[0,2,3],[4,5,6],[4,6,7],[1,2,9],[1,9,8],[4,7,11],[4,11,10],
];
RigidBody881 mesh(List<List<double>> points,List<List<int>> triangles,{bool active=false,double restitution=0})=>
 RigidBody881(id:'surface',shape:RigidShape881.mesh,position:[8,8,8],halfExtents:[0,0,0],
   meshVertices:points,meshTriangles:triangles,dynamic:active,restitution:restitution,friction:0);
RigidBody881 moving(String id,RigidShape881 type,List<double> p,{double restitution=0,bool angular=false,
  List<double> v=const [0,0,0]})=>RigidBody881(id:id,shape:type,position:p,halfExtents:[.15,.15,.15],
    velocity:v,angularDynamics:angular,restitution:restitution,friction:0);

void main(){
  for(final type in [RigidShape881.sphere,RigidShape881.box]){
    test('$type enters the concave slot and rests on either real floor beside it',(){
      final s=mesh(channel,channelFaces);
      final drop=moving('open',type,[0,1,0]),left=moving('left',type,[-.9,1,0]),right=moving('right',type,[.9,1,0]);
      final end=RigidWorld881(bodies:[s,drop,left,right]).bake(durationSeconds:1).last;
      expect(end.positions['open']![1],lessThan(-3.8));
      expect(end.positions['left']![1],closeTo(.15,.002));
      expect(end.positions['right']![1],closeTo(.15,.002));
      expect(end.positions['surface'],[8,8,8]);
    });
    test('$type reflects from either side of a triangle wall',(){
      final s=mesh([[0,-1,-1],[0,1,-1],[0,1,1],[0,-1,1]],[[0,1,2],[0,2,3]],restitution:1);
      for(final side in [-1,1]){
        final a=moving('mover',type,[side*1.0,.17,.31],v:[side*-3.0,0,0],restitution:1);
        final e=RigidWorld881(bodies:[s,a],gravity:[0,0,0]).bake(durationSeconds:.55).last;
        expect(e.velocities['mover']![0],closeTo(side*3,1e-8));
        expect(e.positions['mover']![0]*side,greaterThan(.3));
      }
    });
  }
  test('angular box sinks into no phantom floor and rests without spinning on a broad real face',(){
    final collider=mesh(channel,channelFaces);
    final block=moving('mover',RigidShape881.box,[-.9,1,.1],angular:true);
    final run=RigidWorld881(bodies:[block,collider]).bake(durationSeconds:1);
    final end=run.last;
    expect(end.positions['mover']![1],closeTo(.15,.002));
    expect(end.angularVelocities['mover']!.fold<double>(0,(s,w)=>s+w.abs()),lessThan(.001));
  });
  test('large triangle sets use deterministic broad phase with a localized contact',(){
    final pts=<List<double>>[],faces=<List<int>>[];
    for(var row=0;row<24;row++){
      for(var col=0;col<24;col++){
        final x=(col-12).toDouble(),z=(row-12).toDouble(),b=pts.length;
        pts.addAll([[x,0,z],[x+1,0,z],[x+1,0,z+1],[x,0,z+1]]);
        faces.addAll([[b,b+1,b+2],[b,b+2,b+3]]);
      }
    }
    final s=mesh(pts,faces),a=moving('ball',RigidShape881.sphere,[.4,1,.35]);
    final one=RigidWorld881(bodies:[s,a]).bake(durationSeconds:1);
    final two=RigidWorld881(bodies:[a,s]).bake(durationSeconds:1);
    expect(one.last.positions['ball']![1],closeTo(.15,.002));
    expect(one.map((p)=>p.positions),two.map((p)=>p.positions));
  });
  test('surface is passive, finite, valid, and strictly within configured size',(){
    final invalid=[
      mesh(channel,[[0,1,99]]),mesh(channel,[[0,0,1]]),mesh(channel,[[0,1]],active:false),
      mesh([[0,0,0],[1,0,0],[2,0,0]],[[0,1,2]]),mesh(channel,channelFaces,active:true),
      mesh([[double.nan,0,0],...channel],[[0,1,2]]),
      mesh(channel,List.filled(RigidWorld881.maxMeshTriangles888+1,[0,1,2])),
    ];
    for(final s in invalid){expect(()=>RigidWorld881(bodies:[s]).bake(durationSeconds:0),throwsFormatException);}
  });
}
