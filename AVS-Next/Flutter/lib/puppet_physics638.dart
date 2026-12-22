import 'puppet_document.dart';
import 'puppet_physics637.dart';
import 'puppet_pose606.dart';

/// Model-wide, transient CPU preview. All anchors are sampled from the manual
/// input pose, then distinct target parameters are evaluated together. No
/// recursive driver feedback, saved keys, or wall-clock state in the document.
class PuppetPhysicsSession638 {
  PuppetPhysicsSession638(this.doc){
    final candidates=<(int,int,PuppetPhysics637)>[];
    final counts=<int,int>{};
    for(final part in doc.parts.where((p)=>p.raw['type']=='SimplePhysics')){
      if(!part.visible)continue;
      try{
        final target=PuppetPhysics637.target(doc,part);if(target==null)continue;
        counts[target]=(counts[target]??0)+1;
        if(!puppetPlainPhysics637(part))throw const FormatException('未対応のドライバー属性');
        final spec=PuppetPhysics637.read(part);
        PuppetPhysics637.acceleration(doc,spec);
        PuppetPhysics637.driven(doc,target,{},(0.0,0.0));
        candidates.add((part.index,target,spec));
      }catch(e){issues.add('${part.name}: $e');}
    }
    for(final (index,target,spec) in candidates){
      if(counts[target]!=1){issues.add('${doc.parts[index].name}: 同一パラメータの複数ドライバーは未対応');continue;}
      if(drivers.length>=32){issues.add('${doc.parts[index].name}: 32ドライバー上限');continue;}
      // Reject physics-driven anchor feedback rather than silently treating it
      // as ordinary manual input. Only ordinary Node ancestors are supported.
      try{
        final chain=<int>{index};var parent=doc.parts[index].parent;
        while(parent!=null){final p=doc.parts[parent];if(p.raw['type']!='Node')throw const FormatException('物理アンカーは通常Node階層のみ');chain.add(parent);parent=p.parent;}
        for(final i in chain){if(doc.parts[i].raw['lockToRoot']==true)throw const FormatException('lockToRoot アンカー未対応');}
        final ids=chain.map((i)=>doc.parts[i].raw['uuid']).toSet();
        for(final id in counts.keys){final bs=doc.parameters[id]['bindings'];if(bs is List&&bs.any((b)=>b is Map&&ids.contains(b['node'])))throw const FormatException('物理出力によるアンカー依存は未対応');}
        drivers.add(_Driver638(index,target,spec,PuppetPhysicsMotion637(spec,PuppetPhysics637.acceleration(doc,spec))));
      }catch(e){issues.add('${doc.parts[index].name}: $e');}
    }
  }
  final PuppetDocument doc;
  final drivers=<_Driver638>[];
  final issues=<String>[];
  final runtimeIssues=<String>[];
  int get activeCount=>drivers.length;
  Map<int,(double,double)> outputs={};
  void reset(){for(final d in drivers){d.initialized=false;d.motion.reset();}outputs={};runtimeIssues.clear();}
  static (double,double) localVector(List<double> m,double x,double y){
    final det=m[0]*m[3]-m[1]*m[2];
    if(!det.isFinite||det.abs()<1e-10)throw const FormatException('物理アンカーの逆変換不可');
    return ((m[3]*x-m[2]*y)/det,(-m[1]*x+m[0]*y)/det);
  }
  static (double,double) anchor(PuppetPart p,bool local){
    if(!local)return (p.matrix[4],p.matrix[5]);
    final tr=p.raw['transform'];final t=tr is Map?tr['trans']:null;
    return t is List&&t.length>=2?((t[0] as num).toDouble(),(t[1] as num).toDouble()):(0.0,0.0);
  }
  PuppetPose606 step(Map<int,(double,double)> base,double dt){
    if(!dt.isFinite||dt<0)throw const FormatException('物理時間不正');
    final input=PuppetPose606.evaluate(doc,base);runtimeIssues.clear();
    final values=Map<int,(double,double)>.of(base),nextOutputs=<int,(double,double)>{};
    // Fail closed if the pose evaluator could not evaluate some bindings: an
    // incomplete input pose is not a trustworthy anchor for physics.
    if(input.unsupported>0){runtimeIssues.add('入力姿勢に未対応バインディング ${input.unsupported} 件');for(final d in drivers){d.initialized=false;}outputs={};return input;}
    for(final d in drivers){try{
      final p=input.document.parts[d.index],spec=d.spec,m=d.motion;
      if(!p.visible){d.initialized=false;continue;}
      final (x,y)=anchor(p,spec.localOnly);
      if(!x.isFinite||!y.isFinite||x.abs()>1e6||y.abs()>1e6)throw const FormatException('アンカー座標範囲外');
      if(!d.initialized){m.reset();m.ax=x;m.ay=y;m.bx=x;m.by=y+spec.length;d.initialized=true;}
      m.step(dt,x,y);
      final dx=m.bx-m.ax,dy=m.by-m.ay;
      // Legacy updateOutputs uses inverse world transform for direction, but
      // global distance for length; local_only uses the local-space bob.
      final (lx,ly)=spec.localOnly?(m.bx,m.by):localVector(p.matrix,dx,dy);
      final output=spec.map(dx,dy,localX:lx,localY:ly);
      if(!output.$1.isFinite||!output.$2.isFinite)throw const FormatException('物理出力不正');
      final driven=PuppetPhysics637.driven(doc,d.target,{},output)[d.target]!;
      nextOutputs[d.target]=driven;values[d.target]=driven;
    }catch(e){d.initialized=false;runtimeIssues.add('${doc.parts[d.index].name}: $e');}}
    outputs=nextOutputs;
    return outputs.isEmpty?input:PuppetPose606.evaluate(doc,values);
  }
}
class _Driver638 {
  _Driver638(this.index,this.target,this.spec,this.motion);
  final int index,target;
  final PuppetPhysics637 spec;
  final PuppetPhysicsMotion637 motion;
  bool initialized=false;
}
