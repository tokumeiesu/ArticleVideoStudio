import 'puppet_key_sample685.dart';
import 'puppet_bone_refresh681.dart';
import 'puppet_welding673.dart';
import 'puppet_path_nested671.dart';
import 'puppet_document.dart';
import 'puppet_grid_deformer612.dart';
import 'puppet_path614.dart';
import 'puppet_path_physics690.dart';
import 'puppet_pose606.dart';
import 'puppet_keys609.dart';

/// Admission checks for the *existing* shared pose evaluator. No alternative
/// live warp implementation: a supported model takes exactly the editor path.
/// Unkeyed cages are checked too, as the pose evaluator skips zero work.
class NijiLiveRig641 {
  static const deformers={'GridDeformer','PathDeformer'};
  static const metadata={'DepthRigRoot','DepthBone'};
  final int grids,paths,bones;
  const NijiLiveRig641(this.grids,this.paths,this.bones);
  static NijiLiveRig641 validate(PuppetDocument doc){
    if(!PuppetPathPhysics690.withinBudget719(doc))throw const FormatException('Path physics driver limit exceeded');
    for(final p in doc.parts.where((p)=>p.raw['type']=='PathDeformer'&&p.raw['dynamic_deformation']==true)){
      if(!PuppetPath614.directDynamicScope689(doc,p.index)&&!PuppetPathNested671.mixedScope708(doc,p.index))throw FormatException('${p.name}: Dynamic Path階層・物理未対応');
    }
    if(PuppetWelding673.has(doc))return validate(PuppetWelding673.scopeDocument(doc));
    final children=<int,List<PuppetPart>>{},ids=<Object?,PuppetPart>{};
    for(final p in doc.parts){
      final id=p.raw['uuid'];
      if(id is! int||id<0||ids.containsKey(id))throw const FormatException('実演ノードUUID不正・重複');
      ids[id]=p;
      if(p.parent!=null)children.putIfAbsent(p.parent!,()=>[]).add(p);
    }
    List<PuppetPart> kids(PuppetPart p)=>children[p.index]??const <PuppetPart>[];
    bool plain(PuppetPart p)=>p.raw['lockToRoot']!=true&&p.raw['pinToMesh']!=true&&p.raw['autoResizedMesh']!=true&&!p.raw.keys.any((k)=>k.toLowerCase().contains('weld')||(k.toLowerCase().contains('depth')&&!(k=='depths'&&deformers.contains(p.raw['type']))));
    Never fail(PuppetPart p,String reason)=>throw FormatException('${p.name}: $reason');
    var grids=0,paths=0,bones=0;
    for(final p in doc.parts){
      final type=p.raw['type'],parent=p.parent==null?null:doc.parts[p.parent!].raw['type'];
      if(metadata.contains(type)){
        // The authored skeleton is editor-only, and the baked deform bindings
        // are evaluated normally. Never admit drawable descendants or live
        // parameter bindings without complete baked targets (checked below).
        if(p.mesh!=null|| (type=='DepthRigRoot'?parent!='Node':!metadata.contains(parent)) ||kids(p).any((c)=>c.raw['type']!='DepthBone'))fail(p,'骨格メタデータの階層未対応');
        if(type=='DepthBone')bones++;
        continue;
      }
      if(!plain(p))fail(p,'特殊拘束・Welding・Depth拡張未対応');
      if(type=='GridDeformer'){
        grids++;
        if(p.mesh!=null||!PuppetGridDeformer612.editableScope631(doc,p.index))fail(p,'Grid階層未対応');
        PuppetGridDeformer612.read(p);
      }else if(type=='PathDeformer'){
        paths++;
        if(p.mesh!=null)fail(p,'Pathメッシュ未対応');
        for(final key in ['dynamic_deformation','physics_only']){if(p.raw[key]!=null&&p.raw[key] is! bool)fail(p,'Path属性不正: $key');}
        final pathSpec=PuppetPath614.read(p);
        if(p.raw['physics']!=null)PuppetPathMotion690(PuppetPathPhysics690.read(p),pathSpec.points);
        if(PuppetPathNested671.root(doc,p.index)!=p.index||kids(p).any((c)=>c.raw['type']=='PathDeformer')){
          if(!PuppetPathNested671.scope(doc,p.index)&&!PuppetPathNested671.mixedScope708(doc,p.index))fail(p,'多重Path階層未対応');
          continue;
        }
        int? a=p.parent;while(a!=null){final n=doc.parts[a];if(n.raw['type']!='Node'||!plain(n))fail(p,'Path親階層未対応');a=n.parent;}
        final direct=kids(p);
        if(direct.isEmpty||direct.any((c)=>c.raw['type']!='Part'||c.mesh==null||kids(c).isNotEmpty||!plain(c)))fail(p,'Path直接Part階層のみ対応');
        if(direct.fold<int>(0,(sum,c)=>sum+c.vertices.length~/2)>2000)fail(p,'Pathプレビュー頂点上限');
      }
    }
    // Validate the entire grid, not just the default key. The shared evaluator
    // now resolves sparse/cubic bindings. Validate authored keys before streaming.
    for(var i=0;i<doc.parameters.length;i++){
      final param=doc.parameters[i],bs=param['bindings'];
      if(bs==null)continue;
      if(bs is! List)throw const FormatException('実演バインディング配列不正');
      final seen=<Object?>{};
      final bakedBoneDrivers=PuppetBoneRefresh681.covered(doc,i);
      for(final b in bs){
        if(b is! Map)throw const FormatException('実演バインディング不正');
        final p=ids[b['node']];
        if(p==null)throw const FormatException('実演バインディングの対象なし');
        if(metadata.contains(p.raw['type'])){
          if(p.raw['type']=='DepthBone'&&bakedBoneDrivers.contains(b['node'])&&PuppetBoneRefresh681.channels.contains(b['param_name']))continue;
          fail(p,'動的骨格バインディング未対応');
        }
        if(!deformers.contains(p.raw['type'])||b['param_name']!='deform')continue;
        if(!seen.add(b['node']))fail(p,'変形バインディング重複');
        final ax=PuppetAxis606.read(param,0),ay=param['is_vec2']==true?PuppetAxis606.read(param,1):null;
        try{
          PuppetKeySample685.read(ax.points,ay?.points??<double>[0],b,PuppetKey609.coordinateCount(p),(v)=>puppetNumbers(v is Map?v['vertexOffsets']:v));
        }catch(e){fail(p,'変形キー配列・補間不正: $e');}
      }
    }
    return NijiLiveRig641(grids,paths,bones);
  }
}
