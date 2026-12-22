import 'puppet_document.dart';
import 'puppet_path614.dart';
import 'puppet_path_nested671.dart';
import 'puppet_path_physics690.dart';
import 'puppet_physics637.dart';
import 'puppet_physics638.dart';
import 'puppet_pose606.dart';
import 'puppet_physics_gpu742.dart';
import 'puppet_path_physics_gpu741.dart';
import 'puppet_path_physics_gpu741_bridge.dart';

int _nextConnectedPhysicsGpuToken742 = 1;
int _allocateConnectedPhysicsGpuToken742() {
  final token = _nextConnectedPhysicsGpuToken742;
  _nextConnectedPhysicsGpuToken742 = (_nextConnectedPhysicsGpuToken742 + 1) & 0xffffffff;
  if (_nextConnectedPhysicsGpuToken742 == 0) _nextConnectedPhysicsGpuToken742 = 1;
  return token;
}

/// A stable topological schedule. Nodes blocked by an unavailable producer,
/// or by a cycle, are excluded together with all their downstream consumers.
class PuppetPhysicsSchedule639 {
  PuppetPhysicsSchedule639(Map<int,Set<int>> dependencies){
    final pending=dependencies.keys.toList()..sort();
    final done=<int>{};
    while(pending.isNotEmpty){
      final ready=pending.where((id)=>dependencies[id]!.every(done.contains)).toList();
      if(ready.isEmpty)break;
      layers.add(List.unmodifiable(ready));done.addAll(ready);pending.removeWhere(done.contains);
    }
    blocked.addAll(pending);
  }
  final layers=<List<int>>[];
  final blocked=<int>{};
}

/// Numeric-only snapshot, tied to its originating session. No pose documents
/// or textures retained, and no mutable integrator objects shared.
typedef _MotionState650 = (bool,double,double,double,double,double,double,double);
class PuppetPhysicsCheckpoint650 {
  PuppetPhysicsCheckpoint650._(this._owner,Map<int,_MotionState650> states,Map<int,(double,double)> outputs,Map<int,PathPhysicsState690> paths):pathStates690=Map.unmodifiable(paths),_states=Map.unmodifiable(states),_outputs=Map.unmodifiable(outputs);
  final Object _owner;
  final Map<int,PathPhysicsState690> pathStates690;
  final Map<int,_MotionState650> _states;
  final Map<int,(double,double)> _outputs;
}

/// Transient model test. Each layer samples the pose produced by all earlier
/// layers. This deterministic AVS CPU policy is not the upstream driver loop.
class PuppetPhysicsSession639 {
  PuppetPhysicsSession639(this.doc,{this.allowGpuSkin737=false,this.allowGpuPhysics639=false}){
    // Reject all Path drivers on overflow rather than silently running the first 32.
    if(!PuppetPathPhysics690.withinBudget719(doc)){
      issues.add('Path physics: ${PuppetPathPhysics690.driverLimit719} driver limit exceeded');
    }else for(final part in doc.parts.where((p)=>p.raw['type']=='PathDeformer'&&p.raw['physics']!=null)){
      try{
        if((!PuppetPath614.directDynamicScope689(doc,part.index)&&!PuppetPathNested671.mixedScope708(doc,part.index))||_paths690.length>=PuppetPathPhysics690.driverLimit719)throw const FormatException('Path physics scope');
        _paths690[part.index]=PuppetPathMotion690(PuppetPathPhysics690.read(part),PuppetPath614.read(part).points);
      }catch(e){issues.add('${part.name}: $e');}
    }
    final counts=<int,int>{},candidates=<_Driver639>[];
    for(final part in doc.parts.where((p)=>p.raw['type']=='SimplePhysics'&&p.visible)){
      try{
        final target=PuppetPhysics637.target(doc,part);if(target==null)continue;
        counts[target]=(counts[target]??0)+1;
        if(!puppetPlainPhysics637(part))throw const FormatException('未対応のドライバー属性');
        final spec=PuppetPhysics637.read(part);
        final g=PuppetPhysics637.acceleration(doc,spec);
        PuppetPhysics637.driven(doc,target,{},(0.0,0.0));
        final chain=<int>{part.index};var parent=part.parent;
        while(parent!=null){final p=doc.parts[parent];if(p.raw['type']!='Node')throw const FormatException('物理アンカーは通常Node階層のみ');chain.add(parent);parent=p.parent;}
        for(final i in chain){if(doc.parts[i].raw['lockToRoot']==true)throw const FormatException('lockToRoot アンカー未対応');}
        candidates.add(_Driver639(part.index,target,spec,PuppetPhysicsMotion637(spec,g),chain.map((i)=>doc.parts[i].raw['uuid']).toSet(),_allocateConnectedPhysicsGpuToken742()));
      }catch(e){issues.add('${part.name}: $e');}
    }
    for(final d in candidates){
      if(counts[d.target]!=1){issues.add('${doc.parts[d.index].name}: 同一パラメータの複数ドライバーは未対応');continue;}
      if(_drivers.length>=32){issues.add('${doc.parts[d.index].name}: 32ドライバー上限');continue;}
      _drivers[d.target]=d;
    }
    final graph=<int,Set<int>>{};
    for(final d in _drivers.values){
      final dependencies=<int>{};
      // Conservative: any binding to this anchor or an ancestor counts.
      // Include invalid/duplicate producers, so consumers cannot silently use
      // stale output or pretend that a missing upstream driver ran.
      for(final id in counts.keys){final bs=doc.parameters[id]['bindings'];if(bs is List&&bs.any((b)=>b is Map&&d.anchorIds.contains(b['node'])))dependencies.add(id);}
      graph[d.target]=dependencies;
    }
    _dependencies=graph;
    schedule=PuppetPhysicsSchedule639(graph);
    for(final id in schedule.blocked){issues.add('${doc.parts[_drivers[id]!.index].name}: 循環または利用不能な物理アンカー依存');}
  }
  final PuppetDocument doc;
  final bool allowGpuSkin737;
  final bool allowGpuPhysics639;
  final _drivers=<int,_Driver639>{};
  final _paths690=<int,PuppetPathMotion690>{};
  int get pathCount690=>_paths690.length;
  late final Map<int,Set<int>> _dependencies;
  late final PuppetPhysicsSchedule639 schedule;
  final issues=<String>[],runtimeIssues=<String>[];
  int get activeCount=>schedule.layers.fold<int>(0,(n,l)=>n+l.length)+pathCount690;
  int get layerCount=>schedule.layers.length;
  Map<int,(double,double)> outputs={};
  // A rejected whole-frame evaluation must not consume any driver time.
  bool rolledBack730=false;
  void reset(){rolledBack730=false;for(final p in _paths690.values){p.reset();p.invalidateGpuState741();}for(final d in _drivers.values){d.initialized=false;d.motion.reset();d.invalidateGpu742();}outputs={};runtimeIssues.clear();}
  PuppetPhysicsCheckpoint650 checkpoint650(){
    if(runtimeIssues.isNotEmpty)throw StateError('Cannot checkpoint failed physics');
    return _snapshot730();
  }
  PuppetPhysicsCheckpoint650 _snapshot730(){
    return PuppetPhysicsCheckpoint650._(this,{for(final d in _drivers.values)d.target:(d.initialized,d.motion.ax,d.motion.ay,d.motion.bx,d.motion.by,d.motion.omega,d.motion.vx,d.motion.vy)},outputs,{for(final e in _paths690.entries)e.key:e.value.checkpoint()});
  }
  void restore650(PuppetPhysicsCheckpoint650 checkpoint){
    if(!identical(checkpoint._owner,this))throw ArgumentError('Physics checkpoint belongs to another session');
    for(final d in _drivers.values){
      final v=checkpoint._states[d.target]!,m=d.motion;
      d.initialized=v.$1;m.ax=v.$2;m.ay=v.$3;m.bx=v.$4;m.by=v.$5;m.omega=v.$6;m.vx=v.$7;m.vy=v.$8;d.invalidateGpu742();
    }
    for(final e in _paths690.entries){e.value.restore(checkpoint.pathStates690[e.key]!);e.value.invalidateGpuState741();}
    outputs=Map.of(checkpoint._outputs);runtimeIssues.clear();rolledBack730=false;
  }
  /// Reconstruct a checkpoint frame without advancing the solver or its root.
  PuppetPose606 currentPose690(Map<int,(double,double)> base)=>PuppetPose606.evaluate(doc,{...base,...outputs},allowGpuSkin737:allowGpuSkin737,pathPhysics690:_paths690.isEmpty?null:(part,delta){
    final motion=_paths690[part.index];return motion==null||!part.visible?(part.raw['physics_only']==true?List<double>.filled(delta.length,0.0):delta):motion.current(delta);
  });
  PuppetPose606 step(Map<int,(double,double)> base,double dt){
    if(!dt.isFinite||dt<0)throw const FormatException('物理時間不正');
    final input=PuppetPose606.evaluate(doc,base);runtimeIssues.clear();rolledBack730=false;
    final before=_snapshot730();
    PuppetPose606 reject730(String reason){
      final previous=List<String>.of(runtimeIssues);
      restore650(before);rolledBack730=true;
      runtimeIssues.addAll(previous);runtimeIssues.add(reason);return input;
    }
    final values=Map<int,(double,double)>.of(base),next=<int,(double,double)>{};
    if(input.unsupported>0)return reject730('入力姿勢に未対応バインディング ${input.unsupported} 件');
    var pose=input;
    for(final layer in schedule.layers){
      var changed=false;
      final candidates=<({int id,_Driver639 driver,double x,double y})>[];
      for(final id in layer){
        final d=_drivers[id]!;
        if(!_dependencies[id]!.every(next.containsKey)){d.initialized=false;d.invalidateGpu742();runtimeIssues.add('${doc.parts[d.index].name}: 上流物理出力なし');continue;}
        try{
          final p=pose.document.parts[d.index],spec=d.spec,m=d.motion;
          if(!p.visible){d.initialized=false;d.invalidateGpu742();continue;}
          final (x,y)=PuppetPhysicsSession638.anchor(p,spec.localOnly);
          if(!x.isFinite||!y.isFinite||x.abs()>1e6||y.abs()>1e6)throw const FormatException('アンカー座標範囲外');
          if(!d.initialized){m.reset();m.ax=x;m.ay=y;m.bx=x;m.by=y+spec.length;d.invalidateGpu742();d.initialized=true;}
          candidates.add((id:id,driver:d,x:x,y:y));
        }catch(e){d.initialized=false;d.invalidateGpu742();runtimeIssues.add('${doc.parts[d.index].name}: $e');}
      }
      final gpuInputs=<List<double>>[],gpuFlags=<List<int>>[];
      for(final c in candidates){
        final d=c.driver,m=d.motion,s=d.spec,token=d.gpuToken742;
        gpuInputs.add([m.ax,m.ay,m.bx,m.by,m.omega,m.vx,m.vy,0.0,c.x,c.y,dt.clamp(0.0,.05).toDouble(),d.motion.g,s.length,s.frequency,s.angleDamping,s.lengthDamping]);
        gpuFlags.add(PuppetPhysicsGpu742.tokenFlags(s.model=='spring_pendulum'?1:0,s.localOnly?1:0,token));
      }
      // GPU keeps each driver's RK4 integrator state in a tokenized slot. The
      // CPU double-precision motion remains canonical for checkpoints and is
      // advanced in parallel; only the four render offsets return from GPU.
      final gpuBatch=allowGpuPhysics639&&candidates.isNotEmpty?PuppetPhysicsGpu742.step(gpuInputs,gpuFlags):null;
      final gpuResults=gpuBatch!=null&&gpuBatch.length==candidates.length?gpuBatch:null;
      if(gpuResults==null){for(final c in candidates){c.driver.invalidateGpu742();}}
      for(var ci=0;ci<candidates.length;ci++){
        final c=candidates[ci],id=c.id,d=c.driver,m=d.motion,s=d.spec;
        try{
          // Advance canonical CPU shadow first. A GPU result is accepted only
          // while its compact deformation and bob position agree with it.
          m.step(dt,c.x,c.y);
          final cpuDx=m.bx-m.ax,cpuDy=m.by-m.ay;
          var dx=cpuDx,dy=cpuDy,lx=0.0,ly=0.0;
          final gpuRow=gpuResults!=null&&ci<gpuResults.length?gpuResults[ci]:null;
          if(gpuRow!=null&&PuppetPhysicsGpu742.matches(gpuRow,dx:cpuDx,dy:cpuDy,bobX:m.bx,bobY:m.by)){
            dx=gpuRow[0];dy=gpuRow[1];
            if(s.localOnly){lx=gpuRow[2];ly=gpuRow[3];}
            else{final local=PuppetPhysicsSession638.localVector(pose.document.parts[d.index].matrix,dx,dy);lx=local.$1;ly=local.$2;}
          }else{
            if(gpuRow!=null)d.invalidateGpu742();
            final local=PuppetPhysicsSession638.localVector(pose.document.parts[d.index].matrix,dx,dy);
            lx=s.localOnly?m.bx:local.$1;ly=s.localOnly?m.by:local.$2;
          }
          final out=s.map(dx,dy,localX:lx,localY:ly);
          if(!out.$1.isFinite||!out.$2.isFinite)throw const FormatException('物理出力不正');
          final driven=PuppetPhysics637.driven(doc,id,{},out)[id]!;
          next[id]=driven;values[id]=driven;changed=true;
        }catch(e){d.initialized=false;d.invalidateGpu742();runtimeIssues.add('${doc.parts[d.index].name}: $e');}
      }
      // One pose evaluation per dependency layer, not per driver. If a newly
      // generated value exposes an unsupported binding, discard this frame.
      if(changed){
        try{
          pose=PuppetPose606.evaluate(doc,values);
          if(pose.unsupported>0)throw FormatException('物理出力姿勢に未対応バインディング ${pose.unsupported} 件');
        }catch(e){return reject730('$e');}
      }
    }
    if(_paths690.isNotEmpty){
      try{
        // First collect the canonical post-parameter Path offsets. GPU batching is
        // admitted only for independent direct paths; nested/ambiguous scopes stay CPU.
        final basePathDeltas=<int,List<double>>{};
        final basePathPose=PuppetPose606.evaluate(doc,values,pathPhysics690:(part,delta){
          basePathDeltas[part.index]=List<double>.of(delta);return delta;
        });
        if(basePathPose.unsupported>0)throw const FormatException('Path physics input pose failed');
        final gpuRows=<List<double>>[],gpuIndices=<int>[];
        var gpuEligible=allowGpuPhysics639;
        for(final entry in _paths690.entries){
          final part=basePathPose.document.parts[entry.key];
          if(!part.visible)continue;
          if(!PuppetPath614.directDynamicScope689(doc,entry.key)){gpuEligible=false;break;}
          final delta=basePathDeltas[entry.key];
          if(delta==null){gpuEligible=false;break;}
          final row=entry.value.gpuInput741(part,delta,dt);
          if(row==null){gpuEligible=false;break;}
          gpuRows.add(row);gpuIndices.add(entry.key);
        }
        // Keep the double-precision CPU state canonical for checkpoints and
        // rollback. The GPU keeps its own persistent float state and only
        // returns compact offsets; the two are compared before GPU output is used.
        final cpuPathOffsets=<int,List<double>>{};
        final gpuOffsets=<int,List<double>>{};
        if(gpuEligible&&gpuRows.isNotEmpty){
          for(var i=0;i<gpuIndices.length;i++){
            final index=gpuIndices[i],motion=_paths690[index]!;
            cpuPathOffsets[index]=motion.step(basePathPose.document.parts[index],basePathDeltas[index]!,dt);
          }
          final gpuValues=PuppetPathPhysicsGpu741.step(gpuRows);
          if(gpuValues!=null&&gpuValues.length==gpuIndices.length){
            for(var i=0;i<gpuIndices.length;i++){
              final index=gpuIndices[i],motion=_paths690[index]!,cpu=cpuPathOffsets[index]!;
              if(motion.gpuOffsetsMatch741(gpuValues[i],cpu)){
                gpuOffsets[index]=motion.gpuOffsets741(gpuValues[i]);
              }else{
                motion.invalidateGpuState741();
              }
            }
          }else{
            for(final index in gpuIndices){_paths690[index]!.invalidateGpuState741();}
          }
        }else{
          // A CPU-only scope may have advanced since the last GPU frame. Force
          // a fresh GPU slot before that Path can re-enter the direct subset.
          for(final motion in _paths690.values){motion.invalidateGpuState741();}
        }
        final result=PuppetPose606.evaluate(doc,values,pathPhysics690:(part,delta){
          final motion=_paths690[part.index];
          if(motion==null||!part.visible)return part.raw['physics_only']==true?List<double>.filled(delta.length,0.0):delta;
          final gpuOffset=gpuOffsets[part.index];
          final cpuOffset=cpuPathOffsets[part.index];
          return gpuOffset??cpuOffset??motion.step(part,delta,dt);
        });
        if(result.unsupported>0)throw const FormatException('Path physics pose failed');
        pose=result;
      }catch(e){return reject730('$e');}
    }
    outputs=next;return allowGpuSkin737?currentPose690(base):pose;
  }
}
class _Driver639 {
  _Driver639(this.index,this.target,this.spec,this.motion,this.anchorIds,this.gpuToken742);
  final int index,target;
  int gpuToken742;
  void invalidateGpu742(){gpuToken742=_allocateConnectedPhysicsGpuToken742();}
  final PuppetPhysics637 spec;
  final PuppetPhysicsMotion637 motion;
  final Set<dynamic> anchorIds;
  bool initialized=false;
}
