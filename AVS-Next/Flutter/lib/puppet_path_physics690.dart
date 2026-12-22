import 'dart:math' as math;
import 'dart:ui';
import 'puppet_document.dart';

/// Settings use nicxlive's PathDeformer physics link fields. Simulation state
/// belongs to the playback session, not the authored INP document.
class PuppetPathPhysics690 {
  const PuppetPathPhysics690(this.type,this.damping,this.restore,this.gravity,this.inputScale,this.propagate,this.spring,this.restoration,this.gravityVec,{this.physicsOnly691=false});
  static const driverLimit719=32;
  static bool withinBudget719(PuppetDocument doc)=>doc.parts.where((p)=>p.raw['type']=='PathDeformer'&&p.raw['physics']!=null).length<=driverLimit719;
  final String type;
  final bool physicsOnly691;
  final double damping,restore,gravity,inputScale,propagate,spring,restoration;
  final Offset gravityVec;
  static double number(dynamic v,double fallback,double lo,double hi){
    if(v==null)return fallback;
    final n=v is num?v.toDouble():v is String?double.tryParse(v):null;
    if(n==null||!n.isFinite||n<lo||n>hi)throw const FormatException('Path physics: invalid number');return n;
  }
  static PuppetPathPhysics690 read(PuppetPart p){
    final r=p.raw,raw=r['physics'];
    if(r['dynamic_deformation']!=true||(r['physics_only']!=null&&r['physics_only'] is! bool)||raw is! Map)throw const FormatException('Path physics requires Dynamic mode and a supported driver');
    final type=raw['type'];if(type!='Pendulum'&&type!='SpringPendulum')throw const FormatException('Unsupported Path physics type');
    final g=raw['gravityVec'];if(g!=null&&g is! Map)throw const FormatException('gravityVec');
    return PuppetPathPhysics690(type as String,number(raw['damping'],type=='Pendulum'?1.0:.3,0,5),number(raw['restore_constant']??raw['restore'],300,.01,10000),number(raw['gravity'],9.8,-10000,10000),number(raw['input_scale']??raw['inputScale'],.01,0,100),number(raw['propagate_scale']??raw['propagateScale'],.2,0,100),number(raw['springConstant'],10,0,10000),number(raw['restorationConstant'],0,0,10000),Offset(number(g is Map?g['x']:null,0,-10000,10000),number(g is Map?g['y']:null,9.8,-10000,10000)),physicsOnly691:r['physics_only']==true);
  }
  static Map<String,dynamic> defaults(String type)=>{'type':type,'damping':type=='Pendulum'?1.0:.3,'restore':300.0,'gravity':9.8,'inputScale':.01,'propagateScale':.2,'springConstant':10.0,'restorationConstant':0.0,'gravityVec':{'x':0.0,'y':9.8}};
}

typedef PathPhysicsState690 = (List<double>,List<double>,List<Offset>,List<Offset>,Offset?);

/// Direct Path subset of nicxlive phys.cpp, including physics-only residuals. Fixed authored shape;
/// physics Y is opposite screen Y. Bounded frame time, no native state import.
class PuppetPathMotion690 {
  PuppetPathMotion690(this.spec,List<Offset> points):rest=List.unmodifiable(points.map((p)=>Offset(p.dx,-p.dy))){
    if(rest.length<2||rest.length>8)throw const FormatException('Path physics point count');
    for(var i=1;i<rest.length;i++){
      final d=rest[i]-rest[i-1],length=d.distance;
      if(!length.isFinite||length<=1e-6||length>1e6)throw const FormatException('Path physics degenerate segment');
      lengths.add(length);initial.add(math.atan2(d.dx,-d.dy));
    }reset();
  }
  final PuppetPathPhysics690 spec;
  final List<Offset> rest;
  final lengths=<double>[],initial=<double>[];
  late List<double> angles,angular;
  late List<Offset> positions,velocities;
  Offset? previousRoot;
  void reset(){angles=List.of(initial);angular=List.filled(initial.length,0.0);positions=List.of(rest);velocities=List.filled(rest.length,Offset.zero);previousRoot=null;}
  PathPhysicsState690 checkpoint()=> (List.unmodifiable(angles),List.unmodifiable(angular),List.unmodifiable(positions),List.unmodifiable(velocities),previousRoot);
  void restore(PathPhysicsState690 s){angles=List.of(s.$1);angular=List.of(s.$2);positions=List.of(s.$3);velocities=List.of(s.$4);previousRoot=s.$5;}
  List<double> step(PuppetPart path,List<double> delta,double dt){
    final before=checkpoint();
    try{return _step729(path,delta,dt);}catch(_){restore(before);rethrow;}
  }
  static void guard729(double value){if(!value.isFinite||value.abs()>1e9)throw const FormatException('Path physics diverged');}
  static void guardVector729(Offset value){guard729(value.dx);guard729(value.dy);}
  List<double> _step729(PuppetPart path,List<double> delta,double dt){
    if(!dt.isFinite||dt<0||delta.length!=rest.length*2||delta.any((v)=>!v.isFinite))throw const FormatException('Path physics input');
    final m=path.matrix,p=Offset(rest.first.dx+delta[0],-rest.first.dy+delta[1]);
    final root=Offset(m[0]*p.dx+m[2]*p.dy+m[4],m[1]*p.dx+m[3]*p.dy+m[5]);
    final rotation=math.atan2(m[1],m[0]);
    if(!root.dx.isFinite||!root.dy.isFinite||root.distance>1e9)throw const FormatException('Path physics root');
    final previous=previousRoot;previousRoot=root;
    if(previous!=null){
      final force=root-previous;var left=math.min(dt,.05);
      while(left>1e-12){final h=math.min(left,.01);left-=h;
        if(spec.type=='Pendulum'){
          var torque=force.dx*spec.inputScale*h*lengths.first;
          for(var i=0;i<angles.length;i++){
            final a=-math.min(1/h,spec.restore)*(angles[i]-initial[i])-spec.damping*angular[i]-spec.gravity*math.sin(angles[i]-rotation)+torque;
            guard729(a);angular[i]+=a*h;guard729(angular[i]);angles[i]+=angular[i]*h;guard729(angles[i]);
            torque+=-a*math.sin(angles[i])*h*lengths[i]*spec.propagate;guard729(torque);
          }
        }else{
          Offset springForce(Offset d,double length){final n=d.distance;if(!n.isFinite||n<=1e-6)throw const FormatException('Path spring degenerate segment');return Offset(-spec.spring*(d.dx*(n-length)/n),-spec.spring*(d.dy*(n-length)/n));}
          for(var i=1;i<positions.length;i++){
            final prev=positions[i-1]+(i==1?force*h:Offset.zero);
            var a=springForce(positions[i]-prev,lengths[i-1]);
            if(i+1<positions.length)a+=springForce(positions[i]-positions[i+1],lengths[i]);
            // Match the upstream component operation order: spring + damping + restoration + gravity.
            a=a-velocities[i]*spec.damping+(rest[i]-positions[i])*spec.restoration+spec.gravityVec;
            guardVector729(a);velocities[i]+=a*h;guardVector729(velocities[i]);positions[i]+=velocities[i]*h;guardVector729(positions[i]);
          }
        }
      }
    }
    if(spec.type=='Pendulum'){
      positions[0]=rest[0];for(var i=0;i<angles.length;i++){positions[i+1]=positions[i]+Offset(math.sin(angles[i]),-math.cos(angles[i]))*lengths[i];}
    }
    return current(delta);
  }
  List<double> current(List<double> delta){
    if(delta.length!=rest.length*2||delta.any((v)=>!v.isFinite||v.abs()>1e9))throw const FormatException('Path physics input');
    // Native applyPathDeform subtracts pre-driver deformation in physicsOnly.
    // Our additive solver already represents that difference as positions-rest.
    // Keep authored keys for root motion, but do not transport them twice.
    final out=spec.physicsOnly691?List<double>.filled(delta.length,0.0):List<double>.of(delta);
    for(var i=0;i<positions.length;i++){final d=positions[i]-rest[i];out[2*i]+=d.dx;out[2*i+1]-=d.dy;}
    if(out.any((v)=>!v.isFinite||v.abs()>1e9)||angles.any((v)=>!v.isFinite||v.abs()>1e9)||angular.any((v)=>!v.isFinite||v.abs()>1e9)||velocities.any((v)=>!v.dx.isFinite||!v.dy.isFinite||v.distance>1e9))throw const FormatException('Path physics diverged');
    return out;
  }
}
