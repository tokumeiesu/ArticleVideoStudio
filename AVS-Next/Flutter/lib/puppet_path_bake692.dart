import 'dart:math' as math;
import 'core.dart';
import 'puppet_document.dart';
import 'puppet_path614.dart';
import 'puppet_path_nested671.dart';
import 'puppet_pose606.dart';
import 'puppet_key_sample685.dart';

/// Static driverless Path bake, using the shared pose evaluator. 693 extends
/// the direct operation to complete static Path subtrees (root selection only).
/// Retain the unkeyed Path nodes; remove all consumed deformation bindings.
class PuppetPathBake692 {
  static (int,List<PuppetPart>,Json,Set<Object?>) plan(PuppetDocument doc,int index,{bool physics721=false}){
    if(index<0||index>=doc.parts.length||doc.parts[index].raw['type']!='PathDeformer'||PuppetPathNested671.root(doc,index)!=index)throw const FormatException('Select outermost PathDeformer');
    if(physics721){
      if(!PuppetPathNested671.mixedScope708(doc,index))throw const FormatException('Supported mixed Path tree required');
    }else if(!PuppetPath614.directDynamicScope689(doc,index)&&!PuppetPathNested671.scope(doc,index))throw const FormatException('Direct leaf Parts or supported static Path subtree required');
    if(doc.parts.any((p)=>const {'DepthRigRoot','DepthBone'}.contains(p.raw['type'])||p.raw.keys.any((k)=>k.toLowerCase().contains('weld'))))throw const FormatException('Depth rig / Welding bake unsupported');
    final children=<PuppetPart>[],paths=<PuppetPart>[];
    void collect(PuppetPart p){
      if(p.raw['type']=='Part'){children.add(p);return;}
      if(p.raw['type']!='PathDeformer'||p.raw['physics_only']==true)throw const FormatException('Unbaked supported Path required');
      if(!physics721&&(p.raw['dynamic_deformation']==true||p.raw['physics']!=null))throw const FormatException('Static driverless Path required');
      PuppetPath614.read(p);paths.add(p);
      for(final child in doc.parts.where((n)=>n.parent==p.index)){collect(child);}
    }
    collect(doc.parts[index]);
    if(physics721&&!paths.any((p)=>p.raw['physics']!=null))throw const FormatException('Connected Physics required');
    final pathIds=<Object?>{for(final p in paths)p.raw['uuid']};
    final targets=<Object?>{...pathIds,for(final c in children)c.raw['uuid']};
    final ancestors=<dynamic>{};var parent=doc.parts[index].parent;
    while(parent!=null){final p=doc.parts[parent];ancestors.add(p.raw['uuid']);parent=p.parent;}
    if(targets.any((id)=>id is! int||doc.parts.where((p)=>p.raw['uuid']==id).length!=1)||targets.length!=children.length+paths.length)throw const FormatException('Node UUID');
    int? parameter;Json? pathBinding;
    for(var i=0;i<doc.parameters.length;i++){
      final bs=doc.parameters[i]['bindings'];if(bs==null)continue;
      if(bs is! List)throw const FormatException('Binding list');
      for(final b in bs){if(b is! Json)throw const FormatException('Binding');
        if(ancestors.contains(b['node']))throw const FormatException('Animated ancestors unsupported');
        if(!targets.contains(b['node']))continue;
        if(b['param_name']!='deform')throw const FormatException('Animated local transforms unsupported');
        if(parameter!=null&&parameter!=i)throw const FormatException('Multiple parameter interactions unsupported');
        parameter=i;
        if(pathIds.contains(b['node'])){
          if(b.keys.any((k)=>!const {'node','param_name','values','isSet','interpolate_mode'}.contains(k)))throw const FormatException('Unknown Path binding metadata');
          pathBinding??=b;
        }
      }
    }
    if(parameter==null||pathBinding==null)throw const FormatException('No authored Path deformation');
    final p=doc.parameters[parameter],xs=PuppetAxis606.read(p,0).points,ys=p['is_vec2']==true?PuppetAxis606.read(p,1).points:<double>[0];
    final cells=xs.length*ys.length;
    if(cells>64||cells*children.fold<int>(0,(n,c)=>n+c.vertices.length)>256000)throw const FormatException('Bake capacity');
    final mode=PuppetKeySample685.interpolationMode(pathBinding['interpolate_mode']);
    final bs=p['bindings'] as List;
    final seen=<dynamic>{};
    for(final b in bs.whereType<Json>().where((b)=>targets.contains(b['node']))){
      if(!seen.add(b['node']))throw const FormatException('Duplicate deformation binding');
      if(PuppetKeySample685.interpolationMode(b['interpolate_mode'])!=mode)throw const FormatException('Mixed interpolation modes unsupported');
      final node=doc.parts.firstWhere((n)=>n.raw['uuid']==b['node']);
      final width=pathIds.contains(b['node'])?PuppetPath614.read(node).coordinateCount:node.vertices.length;
      final sampler=PuppetKeySample685.read(xs,ys,b,width,(v)=>puppetNumbers(v is Map?v['vertexOffsets']:v));
      if(pathIds.contains(b['node'])){
        if(sampler.authored.isEmpty)throw const FormatException('No authored Path keys');
        for(final row in b['values'] as List){for(final cell in row as List){
          if(cell is Map&&cell.keys.any((k)=>k!='vertexOffsets'))throw const FormatException('Unknown Path key metadata');
        }}
      }
    }
    return (parameter,children,pathBinding,pathIds);
  }
  static bool allowed(PuppetDocument doc,int index,{bool physics721=false}){try{plan(doc,index,physics721:physics721);return true;}catch(_){return false;}}
  /// Returns candidate plus sampled between-key deviation in child-local units.
  /// Nonlinear composition need not match at unkeyed positions after baking.
  static (PuppetDocument,double) bake(PuppetDocument doc,int index,{bool physics721=false}){
    final (pi,children,source,pathIds)=plan(doc,index,physics721:physics721);
    final driverIds=<Object?>{if(physics721) for(final p in doc.parts) if(pathIds.contains(p.raw['uuid'])&&p.raw['physics']!=null)p.raw['uuid']};
    final p=doc.parameters[pi],xs=PuppetAxis606.read(p,0).points,ys=p['is_vec2']==true?PuppetAxis606.read(p,1).points:<double>[0];
    final grids=<int,List<List<List<List<double>>>>>{};
    for(final c in children){grids[c.index]=List.generate(xs.length,(_)=>List.generate(ys.length,(_)=><List<double>>[]));}
    PuppetPose606 evaluate(PuppetDocument d,double x,double y){final pose=PuppetPose606.evaluate(d,{pi:(x,y)});if(pose.unsupported!=0)throw const FormatException('Unsupported pose during bake');return pose;}
    for(var x=0;x<xs.length;x++){for(var y=0;y<ys.length;y++){
      final pose=evaluate(doc,xs[x],ys[y]);
      for(final c in children){final base=c.vertices,v=pose.document.parts[c.index].vertices;
        final delta=List<double>.generate(base.length,(i)=>v[i]-base[i]);
        if(delta.any((v)=>!v.isFinite||v.abs()>1e9))throw const FormatException('Bake offset overflow');
        grids[c.index]![x][y]=[for(var i=0;i<delta.length;i+=2)[delta[i],delta[i+1]]];
      }
    }}
    final candidate=doc.editRoot((root){final param=(root['param'] as List)[pi] as Json,bs=param['bindings'] as List;
      bs.removeWhere((b)=>b is Map&&pathIds.contains(b['node'])&&!driverIds.contains(b['node'])&&b['param_name']=='deform');
      // Driver keys remain as root-motion input. Only their residual is applied.
      if(physics721){
        void mark(Json node){if(driverIds.contains(node['uuid']))node['physics_only']=true;for(final child in node['children'] as List? ?? []){mark(child as Json);}}
        mark(root['nodes'] as Json);
      }
      for(final c in children){final id=c.raw['uuid'];final matches=bs.whereType<Json>().where((b)=>b['node']==id&&b['param_name']=='deform').toList();
        final b=matches.isEmpty?<String,dynamic>{'node':id,'param_name':'deform','interpolate_mode':source['interpolate_mode']??'Linear'}:matches.single;
        if(matches.isEmpty)bs.add(b);
        final old=b['values'],grid=grids[c.index]!;
        b['values']=List.generate(xs.length,(x)=>List.generate(ys.length,(y){final previous=old is List?old[x][y]:null;return previous is Map?{...previous,'vertexOffsets':grid[x][y]}:grid[x][y];}));
        b['isSet']=List.generate(xs.length,(_)=>List.filled(ys.length,true));
      }
    });
    final verified=PuppetDocument.parse(candidate.encode());
    double error=0;
    List<double> probes(List<double> a)=>[for(var i=0;i<a.length;i++)...[a[i],if(i+1<a.length)(a[i]+a[i+1])*.5]];
    for(final x in probes(xs)){for(final y in probes(ys)){
      final a=evaluate(doc,x,y),b=evaluate(verified,x,y);
      for(final c in children){final u=a.document.parts[c.index].vertices,v=b.document.parts[c.index].vertices;
        for(var i=0;i<u.length;i+=2){final dx=u[i]-v[i],dy=u[i+1]-v[i+1],distance=math.sqrt(dx*dx+dy*dy);
          // Exact authored grid samples must survive the serialized candidate.
          // Only between-key deviations may be accepted by the user.
          if(xs.contains(x)&&ys.contains(y)&&distance>1e-7*math.max(1.0,math.max(u[i].abs(),u[i+1].abs())))throw const FormatException('Bake key pose mismatch');
          error=math.max(error,distance);
        }
      }
    }}
    return (verified,error);
  }
}
