import 'core.dart';
import 'puppet_document.dart';
import 'puppet_pose606.dart';
import 'puppet_physics639.dart';
import 'niji_session607.dart';

/// Read-only legacy INP1 animation sampling. One non-additive animation,
/// forced lanes only: never silently substitute another merge policy.
class PuppetAnimation642 {
  PuppetAnimation642._(this.name,this.timestep,this.length,this.lanes);
  final String name;
  final double timestep;
  final int length;
  final List<_Lane642> lanes;
  static List<String> names(PuppetDocument doc){
    final raw=doc.root['animations'];return raw is Map?raw.keys.whereType<String>().toList():[];
  }
  static double number(dynamic v){if(v is! num||!v.isFinite||v.abs()>1e9)throw const FormatException('Animation number');return v.toDouble();}
  static PuppetAnimation642 read(PuppetDocument doc,String name){
    final raw=doc.root['animations'];final a=raw is Map?raw[name]:null;
    if(a is! Map||a['additive']==true)throw const FormatException('非加算のINP1 Animationのみ対応');
    final dt=number(a['timestep']),length=a['length'],ls=a['lanes'];
    if(dt<=0||dt>10||length is! int||length<1||length>1000000||ls is! List||ls.length>2000)throw const FormatException('Animation length / lanes');
    final lanes=<_Lane642>[],seen=<(int,int)>{};var total=0;
    for(final l in ls){
      if(l is! Map||l['uuid'] is! int||l['target'] is! int)throw const FormatException('Animation UUID / axis');
      final index=doc.parameters.indexWhere((p)=>p['uuid']==l['uuid']),axis=l['target'] as int;
      if(index<0||axis<0||axis>1||(axis==1&&doc.parameters[index]['is_vec2']!=true)||!seen.add((index,axis)))throw const FormatException('Animation target / duplicate');
      final merge=l['merge_mode'];if(merge!=null&&merge!='Forced'&&merge!='forced'&&merge!=3)throw const FormatException('Animation merge mode未対応');
      final mode=l['interpolation'];if(!const ['Nearest','Linear','Stepped','Cubic','Bezier'].contains(mode))throw const FormatException('Animation interpolation未対応');
      final keys=l['keyframes'];if(keys is! List||keys.isEmpty||(total+=keys.length)>100000)throw const FormatException('Animation keys');
      final frames=<(int,double,double)>[];
      for(final k in keys){if(k is! Map||k['frame'] is! int)throw const FormatException('Animation frame');final f=k['frame'] as int;if(f<0||f>=length||(frames.isNotEmpty&&f<=frames.last.$1))throw const FormatException('Animation frame order');frames.add((f,number(k['value']),number(k['tension']??.5)));}
      lanes.add(_Lane642(index,axis,PuppetAxis606.read(doc.parameters[index],axis),mode as String,frames));
    }
    return PuppetAnimation642._(name,dt,length,lanes);
  }
  /// Parameter units, before range normalization; shares the runtime interpolator.
  double laneValue645(int parameter,int axis,double frame){
    if(!frame.isFinite)throw const FormatException('Animation frame');
    return lanes.firstWhere((l)=>l.index==parameter&&l.axis==axis).sample(frame.clamp(0.0,(length-1).toDouble()).toDouble());
  }
  Map<int,(double,double)> sample(Map<int,(double,double)> base,double seconds){
    if(!seconds.isFinite)throw const FormatException('Animation time');
    final frame=(seconds/timestep).clamp(0.0,(length-1).toDouble()).toDouble(),out=Map<int,(double,double)>.of(base);
    for(final lane in lanes){final v=lane.range.normalized(lane.sample(frame)),p=out[lane.index]??(0.0,0.0);out[lane.index]=lane.axis==0?(v,p.$2):(p.$1,v);}return out;
  }
}
class _Lane642 {
  _Lane642(this.index,this.axis,this.range,this.mode,this.frames);
  final int index,axis;final PuppetAxis606 range;final String mode;final List<(int,double,double)> frames;
  double sample(double f){
    if(f<=frames.first.$1)return frames.first.$2;if(f>frames.last.$1)return frames.last.$2;
    var lo=1,hi=frames.length-1;while(lo<hi){final mid=(lo+hi)~/2;if(frames[mid].$1<f){lo=mid+1;}else{hi=mid;}}
    final i=lo,a=frames[i-1],b=frames[i],t=(f-a.$1)/(b.$1-a.$1),v=a.$2,w=b.$2;
    switch(mode){case 'Nearest':return t>.5?w:v;case 'Stepped':return v;case 'Linear':return v+(w-v)*t;
      case 'Cubic':final p=frames[i<2?0:i-2].$2,q=frames[i+1<frames.length?i+1:i].$2;return (-.5*p+1.5*v-1.5*w+.5*q)*t*t*t+(p-2.5*v+2*w-.5*q)*t*t+(-.5*p+.5*w)*t+v;
      case 'Bezier':final m=2*b.$3,h=(-2*t*t*t+3*t*t+m*(2*t*t*t-3*t*t+t)).clamp(0.0,1.0).toDouble();return v+(w-v)*h;
      default:throw StateError('Animation interpolation');}
  }
}

/// Absolute project tick -> clip source time, including trimmed in-point.
/// Outside the clip: do not simulate. The caller supplies the selected clip.
class PuppetTimeline642 {
  static double? sourceSeconds(Json clip,int tick,int rate,{List<Json> nodes=const []}){
    final start=clip['start'],duration=clip['duration'],source=clip['source_in']??0;
    if(rate<=0||start is! int||duration is! int||duration<=0||source is! int||source<0)throw const FormatException('2D clip time');
    if(tick<start||tick>=start+duration)return null;
    final seen=<Object?>{};var parent=clip['parent'];
    while(parent!=null){
      if(!seen.add(parent))throw const FormatException('2D clip parent cycle');
      final folder=nodes.where((n)=>n['id']==parent).firstOrNull;
      if(folder==null)throw const FormatException('2D clip parent missing');
      final a=folder['start'],b=folder['duration'];if(a is! int||b is! int||b<=0)throw const FormatException('2D folder time');
      if(tick<a||tick>=a+b)return null;parent=folder['parent'];
    }
    return (tick-start+source)/rate;
  }
  PuppetTimeline642(this.doc,this.animation,{this.reuseStaticPose664=false,this.allowGpuSkin737=false,this.allowGpuPhysics639=false}):physics=PuppetPhysicsSession639(doc,allowGpuSkin737:allowGpuSkin737,allowGpuPhysics639:allowGpuPhysics639),base=NijiSession607(doc).defaults();
  final PuppetDocument doc;final PuppetAnimation642? animation;final PuppetPhysicsSession639 physics;final Map<int,(double,double)> base;
  // Opt in only for the read-only source snapshot owned by the renderer.
  // Editor callers may mutate raw model maps; retain their previous behavior.
  final bool reuseStaticPose664;
  /// Renderer-only opt-in. Editor previews default to canonical CPU poses.
  final bool allowGpuSkin737;
  final bool allowGpuPhysics639;
  Map<int,(double,double)>? _staticInputs664;
  PuppetPose606? _staticPose664;
  int staticEvaluations664=0;
  PuppetPose606 _evaluateStatic664(double seconds){
    final values=inputs(seconds),prior=_staticInputs664;
    if(reuseStaticPose664&&prior!=null&&_staticPose664!=null&&prior.length==values.length&&values.entries.every((e)=>prior[e.key]==e.value)){return _staticPose664!;}
    final pose=_checked(PuppetPose606.evaluate(doc,values,allowGpuSkin737:allowGpuSkin737));staticEvaluations664++;
    if(reuseStaticPose664){_staticInputs664=Map.of(values);_staticPose664=pose;}
    return pose;
  }
  static const hz=30,checkpointInterval650=60,maxCheckpoints650=128;
  int _step=-1;PuppetPose606? _pose;
  final _checkpoints650=<int,PuppetPhysicsCheckpoint650>{};
  int get checkpointCount650=>_checkpoints650.length;
  int get currentStep650=>_step;
  int lastIntegratedSteps650=0;
  Map<int,(double,double)> inputs(double seconds)=>animation?.sample(base,seconds)??base;
  void reset(){_staticInputs664=null;_staticPose664=null;staticEvaluations664=0;physics.reset();_step=-1;_pose=null;_checkpoints650.clear();lastIntegratedSteps650=0;}
  int _target(double seconds){
    if(!seconds.isFinite||seconds<0)throw const FormatException('2D timeline time');
    if(physics.issues.isNotEmpty)throw FormatException(physics.issues.join(' / '));
    final ticks=seconds*hz;
    if(!ticks.isFinite||ticks>=9007199254740991)throw const FormatException('2D timeline tick overflow');
    return (ticks+1e-8).floor();
  }
  PuppetPose606 _checked(PuppetPose606 p){if(p.unsupported>0||physics.runtimeIssues.isNotEmpty)throw FormatException('物理姿勢: ${physics.runtimeIssues.join(" / ")} / ${p.unsupported}');return p;}
  void _prepare650(int target){
    lastIntegratedSteps650=0;
    var best=-1;
    for(final tick in _checkpoints650.keys){if(tick<=target&&tick>best)best=tick;}
    if(_step<=target&&_step>=best)return;
    if(best<0){physics.reset();_step=-1;_pose=null;return;}
    final cp=_checkpoints650.remove(best)!;_checkpoints650[best]=cp;
    physics.restore650(cp);_step=best;
    _pose=_checked(physics.currentPose690(inputs(best/hz)));
  }
  void _advance650(){
    final next=_step+1;
    final p=_checked(physics.step(inputs(next/hz),next==0?0.0:1/hz));
    _step=next;_pose=p;lastIntegratedSteps650++;
    if(next%checkpointInterval650==0){
      _checkpoints650.remove(next);_checkpoints650[next]=physics.checkpoint650();
      while(_checkpoints650.length>maxCheckpoints650){
        // Keep the origin if present; retain recently visited checkpoints.
        final evict=_checkpoints650.keys.firstWhere((t)=>t!=0);_checkpoints650.remove(evict);
      }
    }
  }
  /// Synchronous reference/test entry point. UI and export use the yielding
  /// variant below; a cold seek still integrates all intervening fixed steps.
  PuppetPose606 evaluate(double seconds){
    final target=_target(seconds);
    if(physics.activeCount==0)return _evaluateStatic664(seconds);
    try{_prepare650(target);while(_step<target){_advance650();}return _pose!;}catch(_){reset();rethrow;}
  }
  /// Cooperative seek, serialized by the caller. A cancelled request retains
  /// the last completed valid tick, never publishes a partial target pose.
  Future<PuppetPose606?> evaluateAsync650(double seconds,{bool Function()? cancelled})async{
    if(cancelled?.call()==true)return null;
    final target=_target(seconds);
    if(physics.activeCount==0)return _evaluateStatic664(seconds);
    try{
      _prepare650(target);final clock=Stopwatch()..start();var batch=0;
      while(_step<target){
        if(cancelled?.call()==true)return null;
        _advance650();batch++;
        if(_step<target&&(batch>=8||clock.elapsedMilliseconds>=8)){
          await Future<void>.delayed(Duration.zero);
          if(cancelled?.call()==true)return null;
          clock.reset();batch=0;
        }
      }
      return cancelled?.call()==true?null:_pose!;
    }catch(_){reset();rethrow;}
  }
}
