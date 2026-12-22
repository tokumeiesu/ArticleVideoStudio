
import 'dart:math' as math;

/// AVSM coordinates. Dynamic rotation is opt-in per body.
enum RigidShape881 { sphere, box, plane, hull, mesh }

/// One prescribed passive pose in AVSM world coordinates, seconds from bake start.
class RigidKinematicPose889{
  RigidKinematicPose889({required this.timeSeconds,required List<double> position,List<List<double>>? orientation,List<double>? scale})
    : position=List.unmodifiable(position),orientation=orientation==null?null:
        List.unmodifiable(orientation.map((a)=>List<double>.unmodifiable(a))),
      scale=scale==null?null:List.unmodifiable(scale);
  final double timeSeconds;
  final List<double> position;
  /// Positive local AVSM XYZ dimensions relative to unscaled mesh vertices.
  /// Null means [1,1,1]. Nonidentity values are supported on mesh tracks only.
  final List<double>? scale;
  /// Right-handed basis columns; null uses the collider's initial orientation.
  final List<List<double>>? orientation;
}

class RigidBody881 {
  RigidBody881({required this.id, required this.shape, required List<double> position,
    required List<double> halfExtents, List<double> velocity = const [0,0,0],
    this.mass=1, this.restitution=.2, this.friction=.5, this.dynamic=true,
    List<List<double>>? orientation,this.angularDynamics=false,
    List<double> angularVelocity=const [0,0,0],List<List<double>>? hullVertices,
    List<List<double>>? meshVertices,List<List<int>>? meshTriangles,List<RigidKinematicPose889>? kinematicPoses})
    : position=List.unmodifiable(position), halfExtents=List.unmodifiable(halfExtents),
      velocity=List.unmodifiable(velocity),angularVelocity=List.unmodifiable(angularVelocity),
      orientation=orientation==null?null:List.unmodifiable(orientation.map((axis)=>List<double>.unmodifiable(axis))),
      hullVertices=hullVertices==null?null:List.unmodifiable(hullVertices.map((p)=>List<double>.unmodifiable(p))),
      meshVertices=meshVertices==null?null:List.unmodifiable(meshVertices.map((p)=>List<double>.unmodifiable(p))),
      meshTriangles=meshTriangles==null?null:List.unmodifiable(meshTriangles.map((p)=>List<int>.unmodifiable(p))),
      kinematicPoses=kinematicPoses==null?null:List.unmodifiable(kinematicPoses);
  final String id;
  final RigidShape881 shape;
  final List<double> position,halfExtents,velocity;
  /// Box local-to-world basis, given as three right-handed orthonormal AVSM XYZ columns.
  /// Null is identity. A sphere may spin, but its collision shape is unchanged.
  final List<List<double>>? orientation;
  /// Evaluated mesh positions for passive hulls. Static hulls use world AVSM XYZ.
  /// With a kinematic track, use local AVSM XYZ (including any fixed scale)
  /// before the track supplies world translation and orientation.
  final List<List<double>>? hullVertices;
  /// Finite AVSM XYZ positions and three indices per face for a passive,
  /// two-sided triangle surface. Static mesh coordinates are world positions;
  /// tracked mesh coordinates are local, after any fixed scale and before
  /// orientation/translation. A moving surface never fills mesh openings.
  final List<List<double>>? meshVertices;
  final List<List<int>>? meshTriangles;
  /// Optional track for a zero inverse-mass sphere, box, convex hull, or triangle mesh. Impulses cannot
  /// move the tracked body, but its contact point contributes surface velocity.
  final List<RigidKinematicPose889>? kinematicPoses;
  final double mass,restitution,friction;
  final bool dynamic,angularDynamics;
  /// Initial angular velocity in world AVSM XYZ radians per second.
  final List<double> angularVelocity;
}

class RigidFrame881 {
  const RigidFrame881(this.timeSeconds,this.positions,this.velocities,
    [this.orientations=const {},this.angularVelocities=const {},this.scales=const {}]);
  final double timeSeconds;
  final Map<String,List<double>> positions,velocities,angularVelocities,scales;
  final Map<String,List<List<double>>> orientations;
}

/// Deterministic finite-horizon multi-body solver, no dependence on wall clock.
/// Passive planes are finite one-sided XZ rectangles.
/// Box face contacts use up to four clipped points per pair with
/// a diagonal solid-body inertia tensor. No constraints, compound/mesh shapes,
/// sleep, or continuous time-of-impact solver.
class RigidWorld881 {
  RigidWorld881({required List<RigidBody881> bodies,List<double> gravity=const [0,-9.81,0],
    this.hz=120,this.iterations=8})
    : bodies=List.unmodifiable(bodies),gravity=List.unmodifiable(gravity);
  static const int maxBodies=24,maxFrames=1441;
  static const double maxSeconds=24.0;
  static const int maxHullVertices887=64,maxHullInputs887=4096;
  static const int maxMeshVertices888=4096,maxMeshTriangles888=8192;
  static const int maxKinematicPoses889=1441;
  final List<RigidBody881> bodies;
  final List<double> gravity;
  final int hz,iterations;

  List<RigidFrame881> bake({required double durationSeconds,int outputHz=30}){
    bool vector(List<double> v,double limit)=>v.length==3&&v.every((x)=>x.isFinite&&x.abs()<=limit);
    if(!durationSeconds.isFinite||durationSeconds<0||durationSeconds>maxSeconds||
       hz<60||hz>240||iterations<2||iterations>16||outputHz<1||outputHz>60||
       (durationSeconds*outputHz).ceil()+1>maxFrames||bodies.length>maxBodies||!vector(gravity,100)){
      throw const FormatException('Rigid Body World: invalid bake size or settings');
    }
    final names=<String>{};
    for(final b in bodies){
      if(b.id.isEmpty||!names.add(b.id)||!vector(b.position,10000)||!vector(b.velocity,100)||
         !vector(b.halfExtents,100)||!vector(b.angularVelocity,100)||!_validBasis884(b.orientation)||
         (!b.angularDynamics&&b.angularVelocity.any((v)=>v!=0))||(b.angularDynamics&&!b.dynamic)||
         !b.mass.isFinite||b.mass<.001||b.mass>10000||
         !b.restitution.isFinite||b.restitution<0||b.restitution>1||
         !b.friction.isFinite||b.friction<0||b.friction>1||
         (b.shape==RigidShape881.plane&&b.dynamic)||
         (b.shape==RigidShape881.hull&&(b.dynamic||b.hullVertices==null))||
         (b.shape!=RigidShape881.hull&&b.hullVertices!=null)||
         (b.shape==RigidShape881.mesh&&(b.dynamic||b.meshVertices==null||b.meshTriangles==null))||
         (b.shape!=RigidShape881.mesh&&(b.meshVertices!=null||b.meshTriangles!=null))||
         (b.kinematicPoses!=null&&(b.dynamic||b.angularDynamics||
            (b.shape!=RigidShape881.sphere&&b.shape!=RigidShape881.box&&b.shape!=RigidShape881.hull&&b.shape!=RigidShape881.mesh)))||
         (b.shape==RigidShape881.sphere&&b.halfExtents[0]<.005)||
         (b.shape==RigidShape881.box&&b.halfExtents.any((h)=>h<.005))||
         (b.shape==RigidShape881.plane&&(b.halfExtents[0]<.005||b.halfExtents[2]<.005))){
         throw const FormatException('Rigid Body World: invalid or duplicate body');
      }
    }
    final live=[for(final b in bodies)_Body881(b)]..sort((a,b)=>a.spec.id.compareTo(b.spec.id));
    final g=_V881.from(gravity);
    final active=live.where((b)=>b.inv>0).toList();
    final tracks=live.where((b)=>b.spec.kinematicPoses!=null).toList();
    for(final b in tracks){
      b.track889=_Motion889.build(b,durationSeconds);
      b.setTrackedPose889(0);
    }
    final moving=tracks.isEmpty?active:[...active,...tracks];
    final solids=live.where((b)=>b.spec.shape==RigidShape881.sphere||b.spec.shape==RigidShape881.box);
    final minimum=solids.fold<double>(double.infinity,(m,b)=>math.min(m,b.spec.shape==RigidShape881.sphere?
      b.h.x:math.min(b.h.x,math.min(b.h.y,b.h.z))));
    RigidFrame881 snapshot(double time)=>RigidFrame881(time,
      Map.unmodifiable({for(final b in live)b.spec.id:b.p.snapshot()}),
      Map.unmodifiable({for(final b in live)b.spec.id:b.v.snapshot()}),
      Map.unmodifiable({for(final b in live)b.spec.id:List<List<double>>.unmodifiable(b.basis.map((axis)=>axis.snapshot()))}),
      Map.unmodifiable({for(final b in live)b.spec.id:b.w.snapshot()}),
      Map.unmodifiable({for(final b in live)b.spec.id:b.scale892.snapshot()}));
    final frames=<RigidFrame881>[snapshot(0)];
    var t=0.0, work=0, hullWork=0,meshWork=0;
    void chargeHull887(int units){
      hullWork+=units;
      if(hullWork>18000000)throw const FormatException('Convex Hull: bake exceeds collision budget');
    }
    void chargeMesh888(int units){
      meshWork+=units;
      if(meshWork>18000000)throw const FormatException('Triangle Mesh: bake exceeds collision budget');
    }
    for(var i=1;i<= (durationSeconds*outputHz).ceil();i++){
      final at=math.min(i/outputHz,durationSeconds);
      while(at-t>1e-10){
        var dt=math.min(at-t,1/hz);
        for(final b in tracks){
          b.track889!.advance(t);
          b.setTrackedPose889(t);
          dt=math.min(dt,b.track889!.span.end-t);
        }
        final peak=moving.fold<double>(0,(m,b)=>math.max(m,b.v.length+b.motionSpeed892(dt)));
        final maxOmega=moving.fold<double>(0,(m,b)=>math.max(m,b.w.length));
        final sub=minimum.isFinite?math.max(math.max(1,(maxOmega*dt/.15).ceil()),
          ((2*peak+g.length*dt)*dt/(minimum*.5)).ceil()):1;
        work+=sub;
        if(work>20000||sub>24){throw const FormatException('Rigid Body World: motion exceeds safe substep budget');}
        for(var j=0;j<sub;j++){
          for(final b in tracks){b.setTrackedPose889(t+dt*(j+1)/sub);}
          _step881(live,active,g,dt/sub,iterations,chargeHull887,chargeMesh888);
        }
        t+=dt;
      }
      t=at;frames.add(snapshot(at));
    }
    return List.unmodifiable(frames);
  }
}

class _V881{
  const _V881(this.x,this.y,this.z);
  factory _V881.from(List<double> v)=>_V881(v[0],v[1],v[2]);
  final double x,y,z;
  static const zero=_V881(0,0,0),one=_V881(1,1,1);
  _V881 componentProduct892(_V881 v)=>_V881(x*v.x,y*v.y,z*v.z);
  _V881 componentDivide892(_V881 v)=>_V881(x/v.x,y/v.y,z/v.z);
  bool get isUnitScale892=>x==1&&y==1&&z==1;
  double get maxAbs892=>math.max(x.abs(),math.max(y.abs(),z.abs()));
  double at(int i)=>i==0?x:i==1?y:z;
  _V881 operator +(_V881 v)=>_V881(x+v.x,y+v.y,z+v.z);
  _V881 operator -(_V881 v)=>_V881(x-v.x,y-v.y,z-v.z);
  _V881 operator *(double s)=>_V881(x*s,y*s,z*s);
  double dot(_V881 v)=>x*v.x+y*v.y+z*v.z;
  _V881 cross(_V881 v)=>_V881(y*v.z-z*v.y,z*v.x-x*v.z,x*v.y-y*v.x);
  double get length=>math.sqrt(dot(this));
  List<double> snapshot()=>List.unmodifiable([x,y,z]);
  static _V881 axis(int axis,double sign)=>_V881(axis==0?sign:0,axis==1?sign:0,axis==2?sign:0);
}
class _Body881{
  _Body881(this.spec):p=_V881.from(spec.position),v=spec.dynamic?_V881.from(spec.velocity):_V881.zero,
    h=_V881.from(spec.halfExtents),inv=spec.dynamic?1/spec.mass:0,
    basis=(spec.shape==RigidShape881.box||spec.angularDynamics)&&spec.orientation!=null
      ?[for(final axis in spec.orientation!)_V881.from(axis)]:_worldBasis884{
    if(spec.angularDynamics&&spec.shape==RigidShape881.sphere){
      final i=.4*spec.mass*h.x*h.x; inertia=_V881(i,i,i);
    }else if(spec.angularDynamics){
      final f=spec.mass/3;
      inertia=_V881(f*(h.y*h.y+h.z*h.z),f*(h.x*h.x+h.z*h.z),f*(h.x*h.x+h.y*h.y));
    }else{inertia=_V881.zero;}
    w=spec.angularDynamics?_V881.from(spec.angularVelocity):_V881.zero;
    hull=spec.shape==RigidShape881.hull?_Hull887.build(spec.hullVertices!):null;
    mesh=spec.shape==RigidShape881.mesh?_TriangleMesh888.build(spec.meshVertices!,spec.meshTriangles!):null;
    final localHull=hull;
    spinRadius890=spec.kinematicPoses!=null?(mesh?.spinRadius891??(localHull==null?h.length:
      localHull.points.fold<double>(0,(m,p)=>math.max(m,(p+localHull.origin).length)))):h.length;
    refreshBounds885();
  }
  late final _Hull887? hull;
  late final double spinRadius890;
  late final _TriangleMesh888? mesh;
  void refreshBounds885(){
    final axes=basis;
    aligned=identical(axes,_worldBasis884)||
      (axes[0].x==1&&axes[1].y==1&&axes[2].z==1&&
       axes[0].y==0&&axes[0].z==0&&axes[1].x==0&&axes[1].z==0&&axes[2].x==0&&axes[2].y==0);
    worldHalf=aligned?h:_V881(projectBox(_worldBasis884[0]),projectBox(_worldBasis884[1]),projectBox(_worldBasis884[2]));
  }
  final RigidBody881 spec;
  final _V881 h;
  List<_V881> basis;
  late bool aligned;
  late _V881 worldHalf;
  late final _V881 inertia;
  late _V881 w;
  _Motion889? track889;
  _V881 scale892=_V881.one,scaleRate892=_V881.zero;
  bool get stretches892=>scaleRate892.x!=0||scaleRate892.y!=0||scaleRate892.z!=0;
  // For a world-space lever arm r, surface velocity includes the derivative
  // of p + R*S*x at fixed material coordinate x.
  _V881 contactVelocity892(_V881 arm){
    final rigid=v+w.cross(arm);
    if(!stretches892)return rigid;
    final local=toLocal(arm).componentDivide892(scale892).componentProduct892(scaleRate892);
    return rigid+toWorld(local);
  }
  double motionSpeed892(double dt){
    if(track889==null||spec.shape!=RigidShape881.mesh)return spinSpeed885;
    final maxScale=math.max(scale892.maxAbs892,(scale892+scaleRate892*dt).maxAbs892);
    return spinRadius890*(w.length*maxScale+scaleRate892.maxAbs892);
  }
  void setTrackedPose889(double time){
    final span=track889!.span,dt=(time-span.start).clamp(0.0,span.end-span.start).toDouble();
    final atEnd=(time-span.end).abs()<=1e-10;
    p=atEnd?span.endPosition:span.origin+span.velocity*dt;v=span.velocity;w=span.omega;
    basis=atEnd?span.endBasis:span.basisAt(dt);
    scale892=atEnd?span.endScale892:span.scale892+span.scaleRate892*dt;
    scaleRate892=span.scaleRate892;refreshBounds885();
  }
  double get spinSpeed885=>(!spec.angularDynamics&&track889==null)||spec.shape==RigidShape881.sphere?0:w.length*spinRadius890;
  _V881 inverseInertia885(_V881 t){
    if(!spec.angularDynamics)return _V881.zero;
    final z=toLocal(t);
    return toWorld(_V881(z.x/inertia.x,z.y/inertia.y,z.z/inertia.z));
  }
  void integrate885(double step){
    if(!spec.angularDynamics)return;
    final speed=w.length;if(speed<1e-14)return;
    final z=toLocal(w);
    final momentum=toWorld(_V881(z.x*inertia.x,z.y*inertia.y,z.z*inertia.z));
    final k=w*(1/speed),theta=speed*step,co=math.cos(theta),si=math.sin(theta);
    _V881 rotate(_V881 p)=>p*co+k.cross(p)*si+k*(k.dot(p)*(1-co));
    final x0=rotate(basis[0]),y0=rotate(basis[1]),x=x0*(1/x0.length);
    final temp=y0-x*x.dot(y0),y=temp*(1/temp.length);
    basis=[x,y,x.cross(y)];w=inverseInertia885(momentum);
    refreshBounds885();
  }
  double projectBox(_V881 n)=>h.x*basis[0].dot(n).abs()+h.y*basis[1].dot(n).abs()+h.z*basis[2].dot(n).abs();
  _V881 toWorld(_V881 v)=>basis[0]*v.x+basis[1]*v.y+basis[2]*v.z;
  _V881 toLocal(_V881 v)=>_V881(basis[0].dot(v),basis[1].dot(v),basis[2].dot(v));
  final double inv;
  _V881 p,v;
}
class _Hit881{
  _Hit881(this.a,this.b,this.normal,this.depth,[_V881? at]){
    spinning=a.spec.angularDynamics||b.spec.angularDynamics||
      (a.track889!=null&&a.w.dot(a.w)>0)||(b.track889!=null&&b.w.dot(b.w)>0)||
      a.stretches892||b.stretches892;
    if(spinning){
      final point=at??_contactPoint885(a,b,normal);
      armA=point-a.p;armB=point-b.p;
    }
    final speed=(spinning?_relative885():a.v-b.v).dot(normal);
    // Small settling impacts should not bounce at every gravity substep.
    target=speed<-.25 ? -speed*math.min(a.spec.restitution,b.spec.restitution) : 0;
  }
  final _Body881 a,b;
  final _V881 normal;
  final double depth;
  late final double target;
  late final bool spinning;
  _V881 armA=_V881.zero,armB=_V881.zero;
  _V881 _relative885()=>a.stretches892||b.stretches892?a.contactVelocity892(armA)-b.contactVelocity892(armB):a.v+a.w.cross(armA)-b.v-b.w.cross(armB);
  double _effective885(_V881 n){
    final x=armA.cross(n),y=armB.cross(n);
    return a.inv+b.inv+x.dot(a.inverseInertia885(x))+y.dot(b.inverseInertia885(y));
  }
  void _apply885(_V881 impulse){
    a.v=a.v+impulse*a.inv;b.v=b.v-impulse*b.inv;
    if(a.spec.angularDynamics)a.w=a.w+a.inverseInertia885(armA.cross(impulse));
    if(b.spec.angularDynamics)b.w=b.w-b.inverseInertia885(armB.cross(impulse));
  }
  void _solveAngular885(){
    final speed=_relative885().dot(normal);
    final updated=math.max(0.0,normalImpulse+(target-speed)/_effective885(normal));
    _apply885(normal*(updated-normalImpulse));normalImpulse=updated;
    final rel=_relative885(),tangent=rel-normal*rel.dot(normal),speedT=tangent.length;
    var desired=tangentImpulse;
    if(speedT>1e-12){final d=tangent*(1/speedT);desired=desired-tangent*(1/_effective885(d));}
    final max=math.sqrt(a.spec.friction*b.spec.friction)*normalImpulse,len=desired.length;
    if(len>max&&len>0){desired=desired*(max/len);}
    _apply885(desired-tangentImpulse);tangentImpulse=desired;
  }
  double normalImpulse=0;
  _V881 tangentImpulse=_V881.zero;
  void solve(){
    if(spinning){_solveAngular885();return;}
    final mass=a.inv+b.inv;
    final speed=(a.v-b.v).dot(normal);
    final updated=math.max(0.0,normalImpulse+(target-speed)/mass);
    final impulse=normal*(updated-normalImpulse);normalImpulse=updated;
    a.v=a.v+impulse*a.inv;b.v=b.v-impulse*b.inv;
    final rel=a.v-b.v,tangent=rel-normal*rel.dot(normal);
    var desired=tangentImpulse-tangent*(1/mass);
    final max=math.sqrt(a.spec.friction*b.spec.friction)*normalImpulse,len=desired.length;
    if(len>max&&len>0){desired=desired*(max/len);}
    final delta=desired-tangentImpulse;tangentImpulse=desired;
    a.v=a.v+delta*a.inv;b.v=b.v-delta*b.inv;
  }
}
void _step881(List<_Body881> all,List<_Body881> active,_V881 g,double step,int iterations,void Function(int) chargeHull887,void Function(int) chargeMesh888){
  for(final b in active){b.v=b.v+g*step;b.p=b.p+b.v*step;b.integrate885(step); }
  final hits=<_Hit881>[], corrections=<_Hit881>[];
  var hasManifold=false;
  for(var i=0;i<all.length;i++){
    final a=all[i];
    for(var j=i+1;j<all.length;j++){
      final b=all[j];if(a.inv+b.inv==0)continue;
      final h=_contact881(a,b,chargeHull887,chargeMesh888);
      if(h==null)continue;
      final points=h.spinning?_faceContacts886(h.a,h.b,h.normal):const <_V881>[];
      corrections.add(h);
      if(points.isEmpty){hits.add(h);}else{
        hasManifold=hasManifold||points.length>1;
        for(final point in points){hits.add(_Hit881(h.a,h.b,h.normal,h.depth,point));}
      }
    }
  }
  final sweeps=hasManifold?math.max(24,iterations):iterations;
  for(var i=0;i<sweeps;i++){
    if(!hasManifold||i.isEven){for(final h in hits){h.solve();}}
    else{for(var j=hits.length-1;j>=0;j--){hits[j].solve();}}
  }
  // Position-only correction leaves the physical velocity and restitution intact.
  for(final hit in corrections){
    final c=math.max(hit.depth-.0001,0)*.8/(hit.a.inv+hit.b.inv);
    hit.a.p=hit.a.p+hit.normal*(c*hit.a.inv);hit.b.p=hit.b.p-hit.normal*(c*hit.b.inv);
  }
}
_Hit881? _contact881(_Body881 a,_Body881 b,void Function(int) chargeHull887,void Function(int) chargeMesh888){
  final sa=a.spec.shape,sb=b.spec.shape;
  if(sa==RigidShape881.mesh)return _meshContact888(b,a,chargeMesh888);
  if(sb==RigidShape881.mesh)return _meshContact888(a,b,chargeMesh888);
  if(sa==RigidShape881.hull)return _hullContact887(b,a,chargeHull887);
  if(sb==RigidShape881.hull)return _hullContact887(a,b,chargeHull887);
  if(sa==RigidShape881.plane)return _plane881(b,a);
  if(sb==RigidShape881.plane)return _plane881(a,b);
  final d=a.p-b.p;
  if(sa==RigidShape881.sphere&&sb==RigidShape881.sphere){
    final r=a.h.x+b.h.x,q=d.dot(d);
    if(q>=r*r)return null;
    final len=math.sqrt(q);
    return _Hit881(a,b,len>1e-12?d*(1/len):_V881.axis(0,1),r-len);
  }
  if(sa==RigidShape881.sphere)return _sphereBox881(a,b);
  if(sb==RigidShape881.sphere)return _sphereBox881(b,a);
  if(!a.aligned||!b.aligned)return _orientedBoxes884(a,b,d);
  var axis=0,depth=double.infinity;
  for(var i=0;i<3;i++){
    final x=a.h.at(i)+b.h.at(i)-d.at(i).abs();
    if(x<=0)return null;
    if(x<depth){axis=i;depth=x;}
  }
  return _Hit881(a,b,_V881.axis(axis,d.at(axis)<0?-1:1),depth);
}
_Hit881? _sphereBox881(_Body881 sphere,_Body881 box){
  final world=sphere.p-box.p,r=sphere.h.x,h=box.h;
  final bounds=box.worldHalf;
  if(world.x.abs()>=bounds.x+r||world.y.abs()>=bounds.y+r||world.z.abs()>=bounds.z+r)return null;
  final d=box.aligned?world:box.toLocal(world);
  _V881 normal(_V881 n)=>box.aligned?n:box.toWorld(n);
  final c=_V881(d.x.clamp(-h.x,h.x).toDouble(),d.y.clamp(-h.y,h.y).toDouble(),d.z.clamp(-h.z,h.z).toDouble());
  final v=d-c,q=v.dot(v);
  if(q>=r*r)return null;
  if(q>1e-24){final len=math.sqrt(q);return _Hit881(sphere,box,normal(v*(1/len)),r-len);}
  var axis=0,best=double.infinity;
  for(var i=0;i<3;i++){final s=h.at(i)-d.at(i).abs();if(s<best){best=s;axis=i;}}
  return _Hit881(sphere,box,normal(_V881.axis(axis,d.at(axis)<0?-1:1)),r+best);
}
_Hit881? _plane881(_Body881 a,_Body881 plane){
  final d=a.p-plane.p,h=plane.h;
  if(d.y<0)return null;
  if(a.spec.shape==RigidShape881.box){
    final bounds=a.worldHalf;
    if(d.y>=bounds.y||d.x.abs()>=h.x+bounds.x||d.z.abs()>=h.z+bounds.z)return null;
    if(!a.aligned&&!_boxOverPlane884(a,d,h))return null;
    return _Hit881(a,plane,_V881.axis(1,1),bounds.y-d.y);
  }
  final r=a.h.x;
  final dx=d.x-d.x.clamp(-h.x,h.x).toDouble(),dz=d.z-d.z.clamp(-h.z,h.z).toDouble();
  final nearest=_V881(dx,d.y,dz),q=nearest.dot(nearest);
  if(q>=r*r)return null;
  final len=math.sqrt(q);
  return _Hit881(a,plane,len>1e-12?nearest*(1/len):_V881.axis(1,1),r-len);
}


const _worldBasis884=[_V881(1,0,0),_V881(0,1,0),_V881(0,0,1)];
bool _validBasis884(List<List<double>>? basis){
  if(basis==null)return true;
  if(basis.length!=3||basis.any((axis)=>axis.length!=3||axis.any((n)=>!n.isFinite||n.abs()>1.00001)))return false;
  final x=_V881.from(basis[0]),y=_V881.from(basis[1]),z=_V881.from(basis[2]);
  const epsilon=1e-6;
  return (x.dot(x)-1).abs()<=epsilon&&(y.dot(y)-1).abs()<=epsilon&&(z.dot(z)-1).abs()<=epsilon&&
    x.dot(y).abs()<=epsilon&&x.dot(z).abs()<=epsilon&&y.dot(z).abs()<=epsilon&&
    (x.cross(y).dot(z)-1).abs()<=epsilon;
}

_Hit881? _orientedBoxes884(_Body881 a,_Body881 b,_V881 d){
  final ha=a.worldHalf,hb=b.worldHalf;
  if(d.x.abs()>=ha.x+hb.x||d.y.abs()>=ha.y+hb.y||d.z.abs()>=ha.z+hb.z)return null;
  var depth=double.infinity,best=_worldBasis884[0];
  bool overlap(_V881 axis){
    final q=axis.dot(axis);
    if(q<1e-16)return true; // Parallel axis pairs add no separating axis.
    final n=axis*(1/math.sqrt(q)),delta=d.dot(n);
    final penetration=a.projectBox(n)+b.projectBox(n)-delta.abs();
    if(penetration<=0)return false;
    if(penetration<depth-1e-10){depth=penetration;best=n*(delta<0?-1:1);}
    return true;
  }
  for(final axis in a.basis){if(!overlap(axis))return null;}
  for(final axis in b.basis){if(!overlap(axis))return null;}
  for(final x in a.basis){for(final y in b.basis){if(!overlap(x.cross(y)))return null;}}
  return _Hit881(a,b,best,depth);
}

/// Rectangle is a zero-thickness, fixed, one-sided support surface. SAT
/// rejects corners where projected AABBs overlap but the actual OBB misses.
bool _boxOverPlane884(_Body881 box,_V881 delta,_V881 planeHalf){
  bool overlaps(_V881 axis){
    if(axis.dot(axis)<1e-16)return true;
    final radius=planeHalf.x*axis.x.abs()+planeHalf.z*axis.z.abs()+box.projectBox(axis);
    return delta.dot(axis).abs()<radius;
  }
  for(final axis in box.basis){if(!overlaps(axis))return false;}
  for(final a in box.basis){for(final b in _worldBasis884){if(!overlaps(a.cross(b)))return false;}}
  return true; // The world axes already passed the prefilter.
}

/// Approximate contact placement on the common support features, without baking
/// an artificial torque from arbitrary corners in a centered, flat impact.
_V881 _contactPoint885(_Body881 a,_Body881 b,_V881 n){
  final sa=a.spec.shape,sb=b.spec.shape;
  if(sa==RigidShape881.sphere&&sb==RigidShape881.sphere){
    return ((a.p-n*a.h.x)+(b.p+n*b.h.x))*.5;
  }
  if(sa==RigidShape881.sphere)return a.p-n*a.h.x;
  if(sb==RigidShape881.sphere)return b.p+n*b.h.x;
  if(sb==RigidShape881.plane){
    final aim=_V881(a.p.x.clamp(b.p.x-b.h.x,b.p.x+b.h.x).toDouble(),
      b.p.y,a.p.z.clamp(b.p.z-b.h.z,b.p.z+b.h.z).toDouble());
    final feature=_boxSupport885(a,n*(-1),aim);
    return _V881(feature.x.clamp(b.p.x-b.h.x,b.p.x+b.h.x).toDouble(),b.p.y,
      feature.z.clamp(b.p.z-b.h.z,b.p.z+b.h.z).toDouble());
  }
  final left=_boxSupport885(a,n*(-1),b.p),right=_boxSupport885(b,n,a.p);
  return (left+right)*.5;
}
_V881 _boxSupport885(_Body881 box,_V881 outward,_V881 near){
  final d=box.toLocal(outward),p=box.toLocal(near-box.p);
  double pick(int axis){
    final sign=d.at(axis),h=box.h.at(axis);
    return sign.abs()<1e-7?p.at(axis).clamp(-h,h).toDouble():sign<0?-h:h;
  }
  return box.p+box.toWorld(_V881(pick(0),pick(1),pick(2)));
}

// Select the face most opposed to the reference normal, then clip its
// polygon to the reference rectangle. Edge/edge and curved surfaces remain
// single-point constraints. The pair's positional correction is not multiplied.
int _faceAxis886(_Body881 box,_V881 n){
  var best=0;
  for(var i=1;i<3;i++){
    if(box.basis[i].dot(n).abs()>box.basis[best].dot(n).abs()){best=i;}
  }
  return best;
}
List<_V881> _face886(_Body881 body,int axis,_V881 outward){
  final normal=body.basis[axis];
  final c=body.p+normal*(normal.dot(outward)<0?-body.h.at(axis):body.h.at(axis));
  final i=(axis+1)%3,j=(axis+2)%3;
  final u=body.basis[i]*body.h.at(i),v=body.basis[j]*body.h.at(j);
  return [c-u-v,c+u-v,c+u+v,c-u+v];
}
List<_V881> _clip886(List<_V881> poly,_V881 center,_V881 n,double limit){
  if(poly.isEmpty)return poly;
  final result=<_V881>[];
  var p=poly.last,dp=(p-center).dot(n)-limit;
  for(final q in poly){
    final dq=(q-center).dot(n)-limit;
    if((dp<=0)!=(dq<=0)){result.add(p+(q-p)*(dp/(dp-dq)));}
    if(dq<=0){result.add(q);}
    p=q;dp=dq;
  }
  return result;
}
List<_V881> _faceContacts886(_Body881 a,_Body881 b,_V881 n){
  if(a.spec.shape!=RigidShape881.box||b.spec.shape==RigidShape881.sphere||b.spec.shape==RigidShape881.hull||b.spec.shape==RigidShape881.mesh)return const [];
  late final _Body881 ref,inc;
  late final _V881 outward,center;
  late final int face;
  if(b.spec.shape==RigidShape881.plane){
    ref=b;inc=a;face=1;outward=n;center=b.p;
  }else{
    final ia=_faceAxis886(a,n),ib=_faceAxis886(b,n);
    final da=a.basis[ia].dot(n).abs(),db=b.basis[ib].dot(n).abs();
    // A genuine SAT cross axis has no reference face.
    if(math.max(da,db)<1-1e-8)return const [];
    final useB=db>=da-1e-10;
    ref=useB?b:a;inc=useB?a:b;face=useB?ib:ia;outward=n*(useB?1:-1);
    center=ref.p+outward*ref.h.at(face);
  }
  final inward=outward*(-1);
  var poly=_face886(inc,_faceAxis886(inc,inward),inward);
  for(var k=1;k<=2;k++){
    final i=(face+k)%3,u=ref.basis[i],h=ref.h.at(i);
    poly=_clip886(poly,center,u,h);
    poly=_clip886(poly,center,u*(-1),h);
  }
  poly=_clip886(poly,center,outward,.00015);
  final points=<_V881>[];
  for(final p in poly){
    final q=p-outward*((p-center).dot(outward)*.5);
    if(points.every((x)=>(x-q).length>1e-6)){points.add(q);}
  }
  if(points.length<=4)return points;
  // Keep deepest and the widest-spread remaining points in clipping order
  // for deterministic solves, including clipped octagons from yawed boxes.
  final base=points.reduce((x,y)=>(x-center).dot(outward)<=(y-center).dot(outward)?x:y);
  final selected=[base];points.remove(base);
  while(selected.length<4){
    double gap(_V881 x)=>selected.map((p)=>(p-x).length).reduce(math.min);
    final pick=points.reduce((x,y)=>gap(x)>=gap(y)?x:y);
    selected.add(pick);points.remove(pick);
  }
  return selected;
}

class _Face887{
  const _Face887(this.normal,this.offset,this.indices);
  final _V881 normal;
  final double offset;
  final List<int> indices;
}
class _Hull887{
  const _Hull887(this.origin,this.min,this.max,this.points,this.faces,this.edges,this.epsilon);
  final _V881 origin,min,max;
  final List<_V881> points;
  final List<_Face887> faces;
  final List<_V881> edges;
  final double epsilon;
  static _Hull887 build(List<List<double>> raw){
    if(raw.length<4||raw.length>RigidWorld881.maxHullInputs887){
      throw const FormatException('Convex Hull: invalid mesh vertex count');
    }
    final unique=< (double,double,double)>{};
    for(final p in raw){
      if(p.length!=3||p.any((v)=>!v.isFinite||v.abs()>10000)){
        throw const FormatException('Convex Hull: invalid mesh coordinate');
      }
      unique.add((p[0],p[1],p[2]));
      if(unique.length>RigidWorld881.maxHullVertices887){
        throw const FormatException('Convex Hull: more than 64 unique mesh positions');
      }
    }
    if(unique.length<4)throw const FormatException('Convex Hull: at least four unique positions required');
    final input=unique.map((r)=>_V881(r.$1,r.$2,r.$3)).toList()..sort((a,b){
      final x=a.x.compareTo(b.x),y=a.y.compareTo(b.y);
      return x==0?(y==0?a.z.compareTo(b.z):y):x;
    });
    double bound(int axis,bool upper)=>input.map((p)=>p.at(axis)).reduce(upper?math.max:math.min);
    final min=_V881(bound(0,false),bound(1,false),bound(2,false));
    final max=_V881(bound(0,true),bound(1,true),bound(2,true));
    final origin=(min+max)*.5,diameter=(max-min).length;
    final epsilon=math.max(1e-10,diameter*1e-8);
    final points=[for(final p in input)p-origin];
    final faces=<_Face887>[],faceSets=<String>{},n=points.length;
    for(var i=0;i<n-2;i++){
      final a=points[i];
      for(var j=i+1;j<n-1;j++){
        final u=points[j]-a;
        for(var k=j+1;k<n;k++){
          final cross=u.cross(points[k]-a),norm=cross.length;
          if(norm<=epsilon*diameter)continue;
          var normal=cross*(1/norm),positive=false,negative=false;
          final coplanar=<int>[];
          for(var l=0;l<n;l++){
            final d=(points[l]-a).dot(normal);
            if(d>epsilon){positive=true;}else if(d< -epsilon){negative=true;}else{coplanar.add(l);}
            if(positive&&negative)break;
          }
          if(positive==negative||!faceSets.add(coplanar.join(',')))continue;
          if(positive)normal=normal*(-1);
          final ids=_facePolygon887(points,coplanar,normal,epsilon*diameter);
          if(ids.length>=3)faces.add(_Face887(normal,a.dot(normal),ids));
        }
      }
    }
    if(faces.length<4)throw const FormatException('Convex Hull: mesh is coplanar or degenerate');
    final edgeUse=<(int,int),int>{};
    for(final f in faces){
      for(var i=0;i<f.indices.length;i++){
        final a=f.indices[i],b=f.indices[(i+1)%f.indices.length];
        final key=a<b?(a,b):(b,a);
        edgeUse.update(key,(n)=>n+1,ifAbsent:()=>1);
      }
    }
    if(edgeUse.values.any((n)=>n!=2)){
      throw const FormatException('Convex Hull: cannot resolve a closed hull from mesh positions');
    }
    final edges=<_V881>[];
    for(final (a,b) in edgeUse.keys){
      final v=points[b]-points[a],length=v.length;
      if(length<=epsilon)continue;
      final d=v*(1/length);
      if(!edges.any((v)=>v.dot(d).abs()>1-1e-12))edges.add(d);
    }
    return _Hull887(origin,min,max,points,faces,edges,epsilon);
  }
  bool overlaps(_V881 p,_V881 h)=>
    p.x+h.x>min.x&&p.x-h.x<max.x&&p.y+h.y>min.y&&p.y-h.y<max.y&&p.z+h.z>min.z&&p.z-h.z<max.z;
}
List<int> _facePolygon887(List<_V881> points,List<int> ids,_V881 normal,double epsilon){
  final ref=normal.x.abs()<.8?_worldBasis884[0]:_worldBasis884[1];
  final u=normal.cross(ref),v=normal.cross(u);
  final xy=[for(final i in ids)(i,points[i].dot(u),points[i].dot(v))]
    ..sort((a,b)=>a.$2==b.$2?a.$3.compareTo(b.$3):a.$2.compareTo(b.$2));
  double bend((int,double,double) a,(int,double,double) b,(int,double,double) c)=>
    (b.$2-a.$2)*(c.$3-a.$3)-(b.$3-a.$3)*(c.$2-a.$2);
  List<(int,double,double)> chain(Iterable<(int,double,double)> seq){
    final out=<(int,double,double)>[];
    for(final c in seq){
      while(out.length>=2&&bend(out[out.length-2],out.last,c)<=epsilon){out.removeLast();}
      out.add(c);
    }
    return out..removeLast();
  }
  return [...chain(xy),...chain(xy.reversed)].map((p)=>p.$1).toList();
}
_V881 _segmentPoint887(_V881 point,_V881 a,_V881 b){
  final d=b-a;
  return a+d*((point-a).dot(d)/d.dot(d)).clamp(0,1).toDouble();
}
_V881 _nearestHull887(_Hull887 h,_V881 p){
  var best=double.infinity,closest=h.points.first;
  void tryPoint(_V881 q){
    final d=q-p,len2=d.dot(d);
    if(len2<best){best=len2;closest=q;}
  }
  for(final face in h.faces){
    final q=p-face.normal*(p.dot(face.normal)-face.offset);
    var inside=true;
    for(var i=0;i<face.indices.length;i++){
      final a=h.points[face.indices[i]],b=h.points[face.indices[(i+1)%face.indices.length]];
      if((b-a).cross(q-a).dot(face.normal)< -h.epsilon*(b-a).length)inside=false;
      tryPoint(_segmentPoint887(p,a,b));
    }
    if(inside)tryPoint(q);
  }
  return closest;
}
_Hit881? _hullContact887(_Body881 moving,_Body881 collider,void Function(int) charge){
  final h=collider.hull!,shape=moving.spec.shape;
  if(shape!=RigidShape881.sphere&&shape!=RigidShape881.box)return null;
  final r=moving.h.x,box=shape==RigidShape881.box,tracked=collider.track889!=null;
  final center=tracked?collider.toLocal(moving.p-collider.p):moving.p;
  _V881 worldVector(_V881 local)=>tracked?collider.toWorld(local):local;
  _V881 worldPoint(_V881 local)=>tracked?collider.p+collider.toWorld(local):local;
  double boxSupport(_V881 local)=>moving.projectBox(worldVector(local));
  final localHalf=box?(tracked?_V881(boxSupport(_worldBasis884[0]),boxSupport(_worldBasis884[1]),
    boxSupport(_worldBasis884[2])):moving.worldHalf):_V881(r,r,r);
  if(!h.overlaps(center,localHalf))return null;
  final p=center-h.origin;
  if(!box){
    charge(h.faces.length);
    var distance=double.negativeInfinity;
    var normal=_worldBasis884[0];
    for(final f in h.faces){
      final d=p.dot(f.normal)-f.offset;
      if(d>=r)return null;
      if(d>distance){distance=d;normal=f.normal;}
    }
    if(distance<=0){
      final n=worldVector(normal);
      return _Hit881(moving,collider,n,r-distance,moving.p-n*r);
    }
    charge(h.faces.fold<int>(0,(n,f)=>n+f.indices.length));
    final q=_nearestHull887(h,p);
    final v=p-q,len=v.length;
    if(len>=r)return null;
    if(len>1e-12){normal=v*(1/len);}
    final n=worldVector(normal);
    return _Hit881(moving,collider,n,r-len,moving.p-n*r);
  }
  var depth=double.infinity,normal=_worldBasis884[0];
  final seen=<_V881>[];
  bool overlap(_V881 axis){
    final size=axis.length;
    if(size<1e-8)return true;
    final n=axis*(1/size);
    charge(seen.length);
    if(seen.any((a)=>a.dot(n).abs()>1-1e-12))return true;
    seen.add(n);
    charge(h.points.length);
    var lo=double.infinity,hi=double.negativeInfinity;
    for(final v in h.points){final d=v.dot(n);lo=math.min(lo,d);hi=math.max(hi,d);}
    final c=p.dot(n),radius=boxSupport(n),up=hi-c+radius,down=c+radius-lo;
    if(up<=0||down<=0)return false;
    final overlap=math.min(up,down);
    if(overlap<depth-1e-10){depth=overlap;normal=up<=down?n:n*(-1);}
    return true;
  }
  for(final f in h.faces){if(!overlap(f.normal))return null;}
  final axes=tracked?[for(final axis in moving.basis)collider.toLocal(axis)]:moving.basis;
  for(final axis in axes){if(!overlap(axis))return null;}
  for(final axis in axes){for(final edge in h.edges){if(!overlap(axis.cross(edge)))return null;}}
  final n=worldVector(normal);
  final support=_boxSupport885(moving,n*(-1),moving.p);
  var contact=support;
  if(tracked&&(moving.spec.angularDynamics||collider.w.dot(collider.w)>0)){
    charge(h.faces.fold<int>(0,(sum,f)=>sum+f.indices.length));
    contact=worldPoint(_nearestHull887(h,collider.toLocal(support-collider.p)-h.origin)+h.origin);
  }
  return _Hit881(moving,collider,n,depth,contact);
}

class _Bounds888 {
  const _Bounds888(this.min,this.max);
  final _V881 min,max;
  bool overlaps(_V881 p,_V881 h)=>
    p.x+h.x>min.x&&p.x-h.x<max.x&&p.y+h.y>min.y&&p.y-h.y<max.y&&p.z+h.z>min.z&&p.z-h.z<max.z;
  static _Bounds888 union(Iterable<_Bounds888> boxes){
    double lx=double.infinity,ly=lx,lz=lx,hx=double.negativeInfinity,hy=hx,hz=hx;
    for(final b in boxes){
      lx=math.min(lx,b.min.x);ly=math.min(ly,b.min.y);lz=math.min(lz,b.min.z);
      hx=math.max(hx,b.max.x);hy=math.max(hy,b.max.y);hz=math.max(hz,b.max.z);
    }
    return _Bounds888(_V881(lx,ly,lz),_V881(hx,hy,hz));
  }
}
class _Triangle888{
  _Triangle888(this.id,this.a,this.b,this.c,this.n):
    bounds=_Bounds888(_V881(math.min(a.x,math.min(b.x,c.x)),math.min(a.y,math.min(b.y,c.y)),math.min(a.z,math.min(b.z,c.z))),
      _V881(math.max(a.x,math.max(b.x,c.x)),math.max(a.y,math.max(b.y,c.y)),math.max(a.z,math.max(b.z,c.z))));
  final int id;
  final _V881 a,b,c,n;
  final _Bounds888 bounds;
  double center(int axis)=>(a.at(axis)+b.at(axis)+c.at(axis))/3;
  _Triangle888 scaled892(_V881 s){
    final normal=n.componentDivide892(s);
    return _Triangle888(id,a.componentProduct892(s),b.componentProduct892(s),c.componentProduct892(s),
      normal*(1/normal.length));
  }
  _V881 nearest(_V881 p){
    final q=p-n*(p-a).dot(n);
    if((b-a).cross(q-a).dot(n)>=0&&(c-b).cross(q-b).dot(n)>=0&&(a-c).cross(q-c).dot(n)>=0)return q;
    final e0=_segmentPoint887(p,a,b),e1=_segmentPoint887(p,b,c),e2=_segmentPoint887(p,c,a);
    double distance(_V881 e){final d=p-e;return d.dot(d);}
    final d0=distance(e0),d1=distance(e1),d2=distance(e2);
    return d0<=d1&&d0<=d2?e0:d1<=d2?e1:e2;
  }
}
class _MeshNode888 {
  _MeshNode888(this.bounds,{this.leaf=const [],this.left,this.right});
  final _Bounds888 bounds;
  final List<_Triangle888> leaf;
  final _MeshNode888? left,right;
  static _MeshNode888 build(List<_Triangle888> triangles){
    final bounds=_Bounds888.union(triangles.map((t)=>t.bounds));
    if(triangles.length<=8)return _MeshNode888(bounds,leaf:triangles);
    final size=bounds.max-bounds.min;
    final axis=size.x>=size.y&&size.x>=size.z?0:size.y>=size.z?1:2;
    triangles.sort((a,b){
      final order=a.center(axis).compareTo(b.center(axis));
      return order==0?a.id.compareTo(b.id):order;
    });
    final mid=triangles.length~/2;
    return _MeshNode888(bounds,left:build(triangles.sublist(0,mid)),right:build(triangles.sublist(mid)));
  }
  void visit(_V881 p,_V881 h,void Function(int) charge,void Function(_Triangle888) accept){
    charge(1);
    if(!bounds.overlaps(p,h))return;
    if(left!=null){left!.visit(p,h,charge,accept);right!.visit(p,h,charge,accept);return;}
    for(final t in leaf){charge(1);if(t.bounds.overlaps(p,h))accept(t);}
  }
}
class _TriangleMesh888{
  const _TriangleMesh888(this.root,this.spinRadius891);
  final _MeshNode888 root;
  final double spinRadius891;
  static _TriangleMesh888 build(List<List<double>> vertices,List<List<int>> input){
    if(vertices.length<3||vertices.length>RigidWorld881.maxMeshVertices888||
       input.isEmpty||input.length>RigidWorld881.maxMeshTriangles888){
      throw const FormatException('Triangle Mesh: invalid mesh size');
    }
    final points=<_V881>[];
    for(final p in vertices){
      if(p.length!=3||p.any((v)=>!v.isFinite||v.abs()>10000)){
        throw const FormatException('Triangle Mesh: invalid world coordinate');
      }
      points.add(_V881.from(p));
    }
    final triangles=<_Triangle888>[];
    for(var i=0;i<input.length;i++){
      final f=input[i];
      if(f.length!=3||f.any((j)=>j<0||j>=points.length)||f[0]==f[1]||f[0]==f[2]||f[1]==f[2]){
        throw const FormatException('Triangle Mesh: invalid triangle indices');
      }
      final a=points[f[0]],b=points[f[1]],c=points[f[2]];
      final cross=(b-a).cross(c-a),area=cross.length;
      if(area<1e-10)throw const FormatException('Triangle Mesh: degenerate triangle');
      triangles.add(_Triangle888(i,a,b,c,cross*(1/area)));
    }
    var radius2=0.0;
    for(final t in triangles){radius2=math.max(radius2,math.max(t.a.dot(t.a),math.max(t.b.dot(t.b),t.c.dot(t.c))));}
    return _TriangleMesh888(_MeshNode888.build(triangles),math.sqrt(radius2));
  }
}
typedef _Contact888=(_V881 normal,double depth,_V881 at);
_Hit881? _meshContact888(_Body881 moving,_Body881 collider,void Function(int) charge){
  final shape=moving.spec.shape;
  if(shape!=RigidShape881.sphere&&shape!=RigidShape881.box)return null;
  final box=shape==RigidShape881.box,r=moving.h.x,track=collider.track889==null?null:collider;
  final p=track==null?moving.p:track.toLocal(moving.p-track.p);
  final bounds=box?(track==null?moving.worldHalf:_V881(
    moving.projectBox(track.basis[0]),moving.projectBox(track.basis[1]),moving.projectBox(track.basis[2]))):_V881(r,r,r);
  _Contact888? best;
  var winner=0x7fffffff;
  final scale=track?.scale892??_V881.one,scaled=!scale.isUnitScale892;
  final q=scaled?p.componentDivide892(scale):p;
  final hs=scaled?bounds.componentDivide892(scale):bounds;
  collider.mesh!.root.visit(q,hs,charge,(tri){
    charge((box?13:5)+(scaled?3:0));
    // Inverse-scale only the broad-phase box. Closest points and SAT use
    // true scaled triangles in the rotated frame, which preserves distances.
    final metric=scaled?tri.scaled892(scale):tri;
    final h=box?_triangleBox888(moving,metric,p,track):_triangleSphere888(moving,metric,p,track);
    if(h!=null&&(best==null||h.$2>best!.$2+1e-10||((h.$2-best!.$2).abs()<=1e-10&&tri.id<winner))){
      best=h;winner=tri.id;
    }
  });
  final h=best;
  if(h==null)return null;
  if(track==null)return _Hit881(moving,collider,h.$1,h.$2,h.$3);
  return _Hit881(moving,collider,track.toWorld(h.$1),h.$2,track.p+track.toWorld(h.$3));
}
_V881 _meshRelativeVelocity891(_Body881 body,_Body881? track){
  if(track==null)return body.v;
  return track.toLocal(body.v-track.contactVelocity892(body.p-track.p));
}
_Contact888? _triangleSphere888(_Body881 body,_Triangle888 tri,_V881 p,_Body881? track){
  final q=tri.nearest(p),v=p-q,len=v.length,r=body.h.x;
  if(len>=r)return null;
  final n=len>1e-12?v*(1/len):(tri.n.dot(_meshRelativeVelocity891(body,track))>0?tri.n*(-1):tri.n);
  return (n,r-len,p-n*r);
}
_Contact888? _triangleBox888(_Body881 body,_Triangle888 tri,_V881 p,_Body881? track){
  final a=tri.a-p,b=tri.b-p,c=tri.c-p;
  final axes=track==null?body.basis:[for(final axis in body.basis)track.toLocal(axis)];
  var depth=double.infinity,normal=tri.n;
  bool overlap(_V881 axis){
    final length=axis.length;
    if(length<1e-10)return true;
    final n=axis*(1/length),radius=body.projectBox(track==null?n:track.toWorld(n));
    final x=a.dot(n),y=b.dot(n),z=c.dot(n);
    final max=math.max(x,math.max(y,z)),min=math.min(x,math.min(y,z));
    final plus=max+radius,minus=radius-min;
    if(plus<=0||minus<=0)return false;
    final d=math.min(plus,minus);
    if(d<depth-1e-10){
      depth=d;
      normal=(plus<minus||(plus==minus&&n.dot(_meshRelativeVelocity891(body,track))<=0))?n:n*(-1);
    }
    return true;
  }
  if(!overlap(tri.n))return null;
  for(final axis in axes){if(!overlap(axis))return null;}
  for(final edge in [b-a,c-b,a-c]){
    for(final axis in axes){if(!overlap(edge.cross(axis)))return null;}
  }
  final support=_boxSupport885(body,(track==null?normal:track.toWorld(normal))*(-1),body.p);
  return (normal,depth,tri.nearest(track==null?support:track.toLocal(support-track.p)));
}

class _Quaternion889{
  const _Quaternion889(this.w,this.x,this.y,this.z);
  final double w,x,y,z;
  static _Quaternion889 from(List<_V881> m){
    final a=m[0].x,b=m[1].x,c=m[2].x,d=m[0].y,e=m[1].y,f=m[2].y,g=m[0].z,h=m[1].z,i=m[2].z;
    final trace=a+e+i;
    if(trace>0){final s=2*math.sqrt(1+trace);return _Quaternion889(s/4,(h-f)/s,(c-g)/s,(d-b)/s);}
    if(a>=e&&a>=i){final s=2*math.sqrt(1+a-e-i);return _Quaternion889((h-f)/s,s/4,(d+b)/s,(g+c)/s);}
    if(e>=i){final s=2*math.sqrt(1+e-a-i);return _Quaternion889((c-g)/s,(d+b)/s,s/4,(h+f)/s);}
    final s=2*math.sqrt(1+i-a-e);return _Quaternion889((d-b)/s,(g+c)/s,(h+f)/s,s/4);
  }
  _Quaternion889 get conjugate=>_Quaternion889(w,-x,-y,-z);
  _Quaternion889 operator *(_Quaternion889 b)=>_Quaternion889(
    w*b.w-x*b.x-y*b.y-z*b.z,w*b.x+x*b.w+y*b.z-z*b.y,
    w*b.y-x*b.z+y*b.w+z*b.x,w*b.z+x*b.y-y*b.x+z*b.w);
  _V881 shortestOmega(double dt){
    final sign=w<0?-1.0:1.0;
    final v=_V881(x*sign,y*sign,z*sign),norm=v.length;
    if(norm<1e-14)return _V881.zero;
    return v*(2*math.atan2(norm,w.abs())/(norm*dt));
  }
}
class _KinematicSpan889{
  const _KinematicSpan889(this.start,this.end,this.origin,this.velocity,this.basis,this.omega,this.endPosition,this.endBasis,this.scale892,this.endScale892,this.scaleRate892);
  final double start,end;
  final _V881 origin,velocity,omega,endPosition,scale892,endScale892,scaleRate892;
  final List<_V881> basis,endBasis;
  List<_V881> basisAt(double dt){
    final speed=omega.length;
    if(speed==0||dt==0)return basis;
    final k=omega*(1/speed),theta=speed*dt,cos=math.cos(theta),sin=math.sin(theta);
    return [for(final p in basis)p*cos+k.cross(p)*sin+k*(k.dot(p)*(1-cos))];
  }
}
class _Motion889{
  _Motion889(this.spans);
  final List<_KinematicSpan889> spans;
  int index=0;
  _KinematicSpan889 get span=>spans[index];
  void advance(double time){
    while(index+1<spans.length&&span.end<=time+1e-10){index++;}
  }
  static _Motion889 build(_Body881 body,double duration){
    final keys=body.spec.kinematicPoses!;
    if(keys.length<2||keys.length>RigidWorld881.maxKinematicPoses889||keys.first.timeSeconds!=0||
       keys.last.timeSeconds<duration||keys.last.timeSeconds>RigidWorld881.maxSeconds){
      throw const FormatException('Kinematic Collider: pose sample range/size');
    }
    final bases=<List<_V881>>[],positions=<_V881>[],quats=<_Quaternion889>[],scales=<_V881>[];
    for(final key in keys){
      if(!key.timeSeconds.isFinite||key.position.length!=3||
         key.position.any((v)=>!v.isFinite||v.abs()>10000)||!_validBasis884(key.orientation)){
        throw const FormatException('Kinematic Collider: invalid pose');
      }
      final scale=key.scale;
      if(scale!=null&&(scale.length!=3||scale.any((v)=>!v.isFinite||v<.001||v>100)||
          (body.spec.shape!=RigidShape881.mesh&&scale.any((v)=>v!=1)))){
        throw const FormatException('Kinematic Collider: invalid or unsupported mesh scale');
      }
      scales.add(scale==null?_V881.one:_V881.from(scale));
      final raw=key.orientation??body.spec.orientation;
      final b=raw==null?_worldBasis884:[for(final v in raw)_V881.from(v)];
      final x=b[0]*(1/b[0].length),remain=b[1]-x*x.dot(b[1]), y=remain*(1/remain.length);
      final basis=[x,y,x.cross(y)];
      bases.add(basis);quats.add(_Quaternion889.from(basis));positions.add(_V881.from(key.position));
    }
    final spans=<_KinematicSpan889>[];
    for(var i=0;i+1<keys.length;i++){
      final start=keys[i].timeSeconds,end=keys[i+1].timeSeconds,dt=end-start;
      if(dt<1e-8)throw const FormatException('Kinematic Collider: pose times must increase');
      final v=(positions[i+1]-positions[i])*(1/dt);
      final w=(quats[i+1]*quats[i].conjugate).shortestOmega(dt);
      if(v.length>100||w.length>100){
        throw const FormatException('Kinematic Collider: pose velocity exceeds motion limits');
      }
      final scaleRate=(scales[i+1]-scales[i])*(1/dt);
      spans.add(_KinematicSpan889(start,end,positions[i],v,bases[i],w,positions[i+1],bases[i+1],
        scales[i],scales[i+1],scaleRate));
    }
    return _Motion889(spans);
  }
}
