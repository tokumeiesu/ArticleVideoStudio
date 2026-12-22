import 'puppet_key_sample685.dart';
import 'puppet_bone_refresh681.dart';
import 'puppet_bone_runtime736.dart';
import 'puppet_skin628.dart';
import 'puppet_welding673.dart';
import 'puppet_path_nested671.dart';
import 'puppet_path614.dart';
import 'puppet_grid_deformer612.dart';
import 'core.dart';
import 'puppet_document.dart';

/// Legacy INP1 normalized axes; sparse and cubic sampling is shared by editor and live.
class PuppetAxis606 {
  PuppetAxis606(this.min,this.max,this.initial,this.points);
  final double min,max,initial;
  final List<double> points;
  double value(double t)=>min+(max-min)*t;
  double normalized(double v)=>((v-min)/(max-min)).clamp(0.0,1.0).toDouble();
  static PuppetAxis606 read(Json p,int axis){
    double component(String key,double fallback){final v=p[key];final n=v is List&&v.length>axis?v[axis]:axis==0?v:null;return n is num&&n.isFinite?n.toDouble():fallback;}
    final lo=component('min',-1),hi=component('max',1);if(hi<=lo)throw const FormatException('parameter range');
    final axes=p['axis_points'];final raw=axes is List&&axes.length>axis?axes[axis]:null;
    final pts=raw is List?raw.whereType<num>().map((v)=>v.toDouble()).toList():<double>[0,1];
    if(pts.isEmpty||pts.length>256||pts.any((v)=>!v.isFinite||v<0||v>1)||List.generate(pts.length-1,(i)=>pts[i]>=pts[i+1]).any((v)=>v))throw const FormatException('parameter grid');
    return PuppetAxis606(lo,hi,component('defaults',0).clamp(lo,hi).toDouble(),pts);
  }
  (int,int,double) interval(double t){if(t<=points.first)return (0,0,0);if(t>=points.last)return (points.length-1,points.length-1,0);for(var i=1;i<points.length;i++){if(t==points[i])return (i,i,0.0);if(t<points[i])return (i-1,i,(t-points[i-1])/(points[i]-points[i-1]));}throw StateError('axis');}
}
class PuppetPose606 {
  PuppetPose606(this.document,this.unsupported,{this.gridOffsets631=const {},this.gridSource661,this.directGridOffsets661=const {},this.nestedOwn674=const {},this.pathSource666,this.pathAffine666=const {},this.pathCurve668=const {},this.pathOffsets671=const {},this.weldSource694,this.weldTerms694=const {},this.gpuBonePackets737=const {},this.sourceDocument737,this.parameterValues737,this.pathPhysicsFallback690});
  final PuppetDocument document;final int unsupported;final Map<int,List<double>> gridOffsets631;
  // Includes composed nested cage offsets for supported direct leaf draws.
  // Ancestor cage propagation is still evaluated by nestedPose631 on CPU.
  final PuppetDocument? gridSource661;final Map<int,List<double>> directGridOffsets661;
  final Map<int,List<double>> nestedOwn674;
  final PuppetDocument? pathSource666;final Map<int,List<double>> pathAffine666;final Map<int,PuppetCurveTransport668> pathCurve668;
  final Map<int,List<double>> pathOffsets671;
  final PuppetDocument? weldSource694;
  final Map<int,List<PuppetWeldTerm694>> weldTerms694;
  /// Eligible direct Grid DepthBone inputs for same-device GPU skinning.
  final Map<int,PuppetSkinGpuPacket737> gpuBonePackets737;
  final PuppetDocument? sourceDocument737;
  final Map<int,(double,double)>? parameterValues737;
  final List<double> Function(PuppetPart,List<double>)? pathPhysicsFallback690;
  /// Re-evaluate canonically on CPU only if the native adapter cannot consume PMDF.
  PuppetPose606 cpuFallback737()=>gpuBonePackets737.isEmpty||sourceDocument737==null||parameterValues737==null?this:PuppetPose606.evaluate(sourceDocument737!,parameterValues737!,allowGpuSkin737:false,pathPhysics690:pathPhysicsFallback690);
  static PuppetPose606 evaluate(PuppetDocument doc,Map<int,(double,double)> values,{List<double> Function(PuppetPart,List<double>)? pathPhysics690,bool allowGpuSkin737=false}){
    for(final p in doc.parts.where((p)=>p.raw['type']=='PathDeformer'&&(p.raw['dynamic_deformation']==true||p.raw['physics_only']==true||p.raw['physics']!=null))){
      if(!PuppetPath614.directDynamicScope689(doc,p.index)&&!PuppetPathNested671.mixedScope708(doc,p.index))return PuppetPose606(doc,1);
    }
    if(PuppetWelding673.has(doc)){
      try{
        PuppetWelding673.validate(doc);
        final clean=PuppetWelding673.stripped(doc),pose=evaluate(clean,values,pathPhysics690:pathPhysics690,allowGpuSkin737:false);
        if(pose.unsupported>0)return PuppetPose606(doc,pose.unsupported);
        final terms=<int,List<PuppetWeldTerm694>>{};
        final welded=PuppetWelding673.apply(doc,pose.document,gpuTerms694:terms);
        // Discard stale GPU grid/path candidates. The new seam candidate uses
        // the fully posed pre-weld stream; canonical CPU vertices remain fallback.
        return PuppetPose606(welded,0,gridOffsets631:pose.gridOffsets631,pathOffsets671:pose.pathOffsets671,weldSource694:pose.document,weldTerms694:terms);
      }catch(_){return PuppetPose606(doc,1);}
    }
    final offsets=<int,List<double>>{},scalars=<int,Map<String,double>>{};
    final liveBoneOffsets737=<int,List<double>>{},liveBonePackets737=<int,PuppetSkinGpuPacket737>{},liveBonePacketCounts737=<int,int>{},liveBoneContributionCounts737=<int,int>{};
    var unsupported=0;
    const scalarKeys={'zSort','transform.t.x','transform.t.y','transform.r.z','transform.s.x','transform.s.y'};
    for(final entry in values.entries){if(entry.key<0||entry.key>=doc.parameters.length)continue;final p=doc.parameters[entry.key];final bs=p['bindings'];if(bs is! List)continue;
      final bakedBoneDrivers=PuppetBoneRefresh681.covered(doc,entry.key);
      // Exact canonical baked grids may be evaluated from live DepthBone
      // drivers. Manually edited/sparse/unsupported grids remain untouched.
      final parameterGpuPackets737=<int,PuppetSkinGpuPacket737>{};
      final liveBoneOffsets=PuppetBoneRuntime736.evaluate(doc,entry.key,entry.value,gpuPackets737:allowGpuSkin737?parameterGpuPackets737:null);
      final liveBoneTargets=liveBoneOffsets.keys.toSet();
      for(final b in bs){try{
        if(b is Map&&bakedBoneDrivers.contains(b['node'])&&PuppetBoneRefresh681.channels.contains(b['param_name']))continue;
        if(b is! Map)throw const FormatException('binding');final key=b['param_name'];if(key!='deform'&&!scalarKeys.contains(key))throw const FormatException('binding property');
        final target=doc.parts.firstWhere((n)=>n.raw['uuid']==b['node']&&(key!='deform'||n.mesh!=null||const {'GridDeformer','PathDeformer'}.contains(n.raw['type'])));
        if(key=='deform'&&liveBoneTargets.contains(target.index))continue;
        final ax=PuppetAxis606.read(p,0),ay=p['is_vec2']==true?PuppetAxis606.read(p,1):null;
        final xi=ax.interval(entry.value.$1),yi=ay?.interval(entry.value.$2)??(0,0,0.0);
        if(key=='deform'){
          final n=target.raw['type']=='GridDeformer'?PuppetGridDeformer612.read(target).coordinateCount:target.raw['type']=='PathDeformer'?PuppetPath614.read(target).coordinateCount:target.vertices.length;
          final sampler=PuppetKeySample685.read(ax.points,ay?.points??<double>[0],b,n,(v)=>puppetNumbers(v is Map?v['vertexOffsets']:v));
          final delta=sampler.sample(xi,yi),out=offsets.putIfAbsent(target.index,()=>List.filled(n,0.0));
          for(var i=0;i<n;i++){out[i]+=delta[i];}
        }else{
          final name=key as String,multiply=name.startsWith('transform.s.');
          final sampler=PuppetKeySample685.read(ax.points,ay?.points??<double>[0],b,1,(v){if(v is! num)throw const FormatException('scalar key');return [v.toDouble()];},neutral:multiply?1.0:0.0);
          final v=sampler.sample(xi,yi).single,dest=scalars.putIfAbsent(target.index,()=>{});dest[name]=multiply?(dest[name]??1)*v:(dest[name]??0)+v;
        }
      }catch(_){unsupported++;}}
      for(final live in liveBoneOffsets.entries){
        liveBoneContributionCounts737[live.key]=(liveBoneContributionCounts737[live.key]??0)+1;
        final out=liveBoneOffsets737.putIfAbsent(live.key,()=>List<double>.filled(live.value.length,0.0));
        if(out.length!=live.value.length){unsupported++;continue;}
        for(var i=0;i<out.length;i++){out[i]+=live.value[i];}
      }
      for(final packet in parameterGpuPackets737.entries){
        liveBonePacketCounts737[packet.key]=(liveBonePacketCounts737[packet.key]??0)+1;
        liveBonePackets737[packet.key]=packet.value;
      }
    }
    // A GPU candidate is admitted only when this is the sole deformation
    // contribution and no scalar transform changes the rig/grid matrices.
    // Otherwise keep the canonical CPU offsets.
    final hasTransformScalars737=scalars.values.any((m)=>m.keys.any((k)=>k.startsWith('transform.')));
    final gpuBonePackets737=<int,PuppetSkinGpuPacket737>{};var rejectGpuSkin738=false;
    for(final live in liveBoneOffsets737.entries){
      final packet=liveBonePackets737[live.key];
      final targetType=doc.parts[live.key].raw['type'];
      final supportedTarget=targetType=='GridDeformer'||(targetType=='PathDeformer'&&PuppetPath614.directDynamicScope689(doc,live.key));
      final canUseGpu=packet!=null&&packet.pathControls==(targetType=='PathDeformer')&&supportedTarget&&liveBonePacketCounts737[live.key]==1&&liveBoneContributionCounts737[live.key]==1&&
        !offsets.containsKey(live.key)&&!hasTransformScalars737;
      if(canUseGpu){
        offsets[live.key]=List<double>.filled(live.value.length,0.0);
        gpuBonePackets737[live.key]=packet;
      }else{
        if(packet!=null)rejectGpuSkin738=true;
        final out=offsets.putIfAbsent(live.key,()=>List<double>.filled(live.value.length,0.0));
        if(out.length!=live.value.length){unsupported++;continue;}
        for(var i=0;i<out.length;i++){out[i]+=live.value[i];}
      }
    }
    // Packet-only evaluation deliberately omits the duplicate CPU skin loop.
    // If any packet is not admitted, recompute the complete pose canonically.
    if(rejectGpuSkin738)return PuppetPose606.evaluate(doc,values,pathPhysics690:pathPhysics690,allowGpuSkin737:false);
    if(offsets.isEmpty&&scalars.isEmpty&&pathPhysics690==null)return PuppetPose606(doc,unsupported);
    final posed=doc.editRoot((root){var i=0;void walk(Json node){final id=i++,delta=offsets[id],s=scalars[id];
      if(delta!=null&&!const {'GridDeformer','PathDeformer'}.contains(node['type'])){final mesh=node['mesh'] as Json,xy=puppetNumbers(mesh['verts']);mesh['verts']=List.generate(xy.length,(j)=>(xy[j]+delta[j]).clamp(-1e9,1e9).toDouble());}
      if(s!=null){
        double base(dynamic v,double fallback)=>v is num?v.toDouble():fallback;
        if(s.containsKey('zSort'))node['zsort']=base(node['zsort'],0)+s['zSort']!;
        final tr=Map<String,dynamic>.from(node['transform'] as Map? ?? {});
        for(final item in [('trans',0,'transform.t.x',0.0),('trans',1,'transform.t.y',0.0),('rot',2,'transform.r.z',0.0),('scale',0,'transform.s.x',1.0),('scale',1,'transform.s.y',1.0)]){
          final value=s[item.$3];if(value==null)continue;final list=List<dynamic>.of(tr[item.$1] as List? ?? (item.$1=='scale'?[1.0,1.0]:[0.0,0.0,0.0]));while(list.length<=item.$2){list.add(item.$4);}final original=base(list[item.$2],item.$4);list[item.$2]=item.$1=='scale'?original*value:original+value;tr[item.$1]=list;
        }node['transform']=tr;
      }
      final c=node['children'];if(c is List){for(final child in c){walk(child as Json);}}}walk(root['nodes'] as Json);});// Standalone GridDeformers and validated direct Grid chains. Other
    // hierarchy types are deliberately not approximated as correct.
    final patches=<int,List<double>>{},gridOffsets631=<int,List<double>>{},directGridOffsets661=<int,List<double>>{},nestedOwn674=<int,List<double>>{};
    // Evaluate each nested root once, including an unkeyed outer cage when
    // an inner cage is keyed. If validation fails, never apply a partial tree.
    final nestedHandled631=<int>{};
    for(final grid in posed.parts.where((p)=>p.raw['type']=='GridDeformer')){
      final root=PuppetGridDeformer612.root631(posed,grid.index);
      if(root!=grid.index)continue;
      final chain=posed.parts.where((p)=>p.raw['type']=='GridDeformer'&&PuppetGridDeformer612.root631(posed,p.index)==root).toList();
      if(chain.length<2)continue;
      nestedHandled631.addAll(chain.map((p)=>p.index));
      if(!chain.any((p)=>offsets.containsKey(p.index)))continue;
      try{
        final (leaves,cages)=PuppetGridDeformer612.nestedPose631(doc,posed,root,offsets);
        // The nested evaluator has already folded ancestor offsets into each
        // child cage. Only publish cages with successfully evaluated direct
        // Part leaves, and use the composed (not authored) offsets for GPU.
        final leafCages665=<int,List<double>>{};
        for(final index in leaves.keys){
          final parent=posed.parts[index].parent;
          if(parent==null||leafCages665.containsKey(parent))continue;
          final composed=cages[parent];if(composed==null)continue;
          final spec=PuppetGridDeformer612.read(posed.parts[parent]);
          if(spec.x.length<=17&&spec.y.length<=17)leafCages665[parent]=List<double>.unmodifiable(composed);
        }
        patches.addAll(leaves);gridOffsets631.addAll(cages);directGridOffsets661.addAll(leafCages665);
        for(final cage in chain){final spec=PuppetGridDeformer612.read(cage);nestedOwn674[cage.index]=List<double>.unmodifiable(offsets[cage.index]??List<double>.filled(spec.coordinateCount,0.0));}
      }catch(_){unsupported++;}
    }
    for(final grid in posed.parts.where((p)=>p.raw['type']=='GridDeformer')){
      if(nestedHandled631.contains(grid.index))continue;
      final delta=offsets[grid.index];if(delta==null)continue;
      try{final spec=PuppetGridDeformer612.read(grid);
        if(grid.raw['lockToRoot']==true||grid.raw['translateChildren']==false||grid.raw.keys.any((k)=>(k!='depths'&&k.toLowerCase().contains('depth'))||k.toLowerCase().contains('weld')))throw const FormatException('Grid拡張未対応');
        var parent=grid.parent;while(parent!=null){final ancestor=posed.parts[parent];if(ancestor.raw['type']!='Node')throw const FormatException('多重Grid未対応');parent=ancestor.parent;}
        if(!PuppetGridDeformer612.directScope617(posed,grid.index))throw const FormatException('Grid子階層未対応');
        final children=posed.parts.where((p)=>p.parent==grid.index).toList();final pending=<int,List<double>>{};
        for(final child in children){if(posed.parts.any((p)=>p.parent==child.index)||child.raw.keys.any((k)=>k.toLowerCase().contains('weld')||k.toLowerCase().contains('depth')))throw const FormatException('Grid子階層未対応');pending[child.index]=spec.apply(grid,doc.parts[child.index],child,delta);}
        patches.addAll(pending);
        if(spec.x.length<=17&&spec.y.length<=17)directGridOffsets661[grid.index]=List<double>.unmodifiable(delta);
      }catch(_){unsupported++;}
    }
    final pathAffine666=<int,List<double>>{},pathCurve668=<int,PuppetCurveTransport668>{};
    final pathOffsets671=<int,List<double>>{},nestedPaths671=<int>{};
    for(final path in posed.parts.where((p)=>p.raw['type']=='PathDeformer')){
      final top=PuppetPathNested671.root(posed,path.index);if(top!=path.index)continue;
      final chain=posed.parts.where((p)=>p.raw['type']=='PathDeformer'&&PuppetPathNested671.root(posed,p.index)==top).toList();
      if(chain.length<2)continue;
      nestedPaths671.addAll(chain.map((p)=>p.index));
      if(!chain.any((p)=>offsets.containsKey(p.index)||(pathPhysics690!=null&&p.raw['physics']!=null)))continue;
      try{
        final (leaves,cages,curves)=PuppetPathNested671.mixedScope708(doc,top)?PuppetPathNested671.mixedPose708(doc,posed,top,offsets,pathPhysics690:pathPhysics690,affine723:pathAffine666):PuppetPathNested671.evaluate(doc,posed,top,offsets);
        patches.addAll(leaves);pathOffsets671.addAll(cages);pathCurve668.addAll(curves);
      }catch(_){unsupported++;}
    }
    // Static stage first, direct Dynamic Path as a post stage.
    // All child scalar/deform keys are already evaluated. Complex filters are
    // rejected by directDynamicScope689, so no competing post filter exists.
    for(final dynamicMode in [false,true]){
    for(final path in posed.parts.where((p)=>p.raw['type']=='PathDeformer'&&(p.raw['dynamic_deformation']==true)==dynamicMode)){
      if(nestedPaths671.contains(path.index))continue;
      var delta=offsets[path.index];
      if(pathPhysics690!=null&&path.raw['physics']!=null){
        try{delta=pathPhysics690(path,delta??List<double>.filled(PuppetPath614.read(path).coordinateCount,0.0));}catch(_){unsupported++;continue;}
      }
      else if(path.raw['physics_only']==true){
        // Child bindings already contain the baked deformation. The driver
        // is inactive in a plain authored pose, so its residual is zero.
        continue;
      }
      if(delta==null||(path.raw['physics_only']==true&&delta.every((v)=>v==0.0)))continue;
      try{final spec=PuppetPath614.read(path);if(dynamicMode&&!PuppetPath614.directDynamicScope689(posed,path.index))throw const FormatException('Dynamic Path階層未対応');var parent=path.parent;while(parent!=null){final ancestor=posed.parts[parent];if(ancestor.raw['type']!='Node')throw const FormatException('多重Path未対応');parent=ancestor.parent;}
        final children=posed.parts.where((p)=>p.parent==path.index).toList();final pending=<int,List<double>>{},curves=<int,PuppetCurveTransport668>{};var vertexCount=0;
        for(final child in children){if(posed.parts.any((p)=>p.parent==child.index)||child.raw.keys.any((k)=>k.toLowerCase().contains('weld')||k.toLowerCase().contains('depth')))throw const FormatException('Path子階層未対応');vertexCount+=child.vertices.length~/2;if(vertexCount>2000)throw const FormatException('Pathプレビュー頂点上限');pending[child.index]=spec.apply(path,doc.parts[path.index],doc.parts[child.index],child,delta,gpu668:(data)=>curves[child.index]=data);}
        patches.addAll(pending);pathCurve668.addAll(curves);pathOffsets671[path.index]=List<double>.unmodifiable(delta);
        // Only successfully evaluated leaves are eligible. Failure to build
        // an optional GPU matrix must not invalidate the CPU pose.
        for(final child in children){try{final m=spec.worldAffine666(path,child,delta);if(m!=null)pathAffine666[child.index]=List<double>.unmodifiable(m);}on FormatException{/* retain CPU pose */}}
      }catch(_){unsupported++;}
    }
    }
    if(patches.isEmpty)return PuppetPose606(posed,unsupported,gridOffsets631:gridOffsets631,gpuBonePackets737:Map.unmodifiable(gpuBonePackets737),sourceDocument737:doc,parameterValues737:Map.unmodifiable(values),pathPhysicsFallback690:pathPhysics690);
    final warped=posed.editRoot((root){var i=0;void walk(Json node){final xy=patches[i++];if(xy!=null)(node['mesh'] as Json)['verts']=xy;final children=node['children'];if(children is List){for(final c in children){walk(c as Json);}}}walk(root['nodes'] as Json);});
    return PuppetPose606(warped,unsupported,gridOffsets631:gridOffsets631,gridSource661:directGridOffsets661.isEmpty?null:posed,directGridOffsets661:directGridOffsets661,nestedOwn674:Map.unmodifiable(nestedOwn674),pathSource666:pathAffine666.isEmpty?null:posed,pathAffine666:Map.unmodifiable(pathAffine666),pathCurve668:Map.unmodifiable(pathCurve668),pathOffsets671:Map.unmodifiable(pathOffsets671),gpuBonePackets737:Map.unmodifiable(gpuBonePackets737),sourceDocument737:doc,parameterValues737:Map.unmodifiable(values),pathPhysicsFallback690:pathPhysics690);
  }
}
