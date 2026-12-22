import 'puppet_sparse684.dart';
import 'puppet_standard684.dart';
import 'puppet_pose606.dart' show PuppetAxis606;
import 'dart:isolate';
import 'core.dart';
import 'puppet_document.dart';
import 'puppet_bone625.dart';
import 'puppet_keys609.dart';
import 'puppet_skin628.dart';

/// Explicit Force Depth Bone Refresh for an armed parameter. Reads native
/// scalar bone drivers, not reconstructed guesses from baked mesh offsets.
/// Sparse scalar drivers resolve on a temporary grid; shared target ownership is refused.
class PuppetBoneRefresh681 {
  static const channels=['transform.r.x','transform.r.y','transform.r.z',
    'transform.t.x','transform.t.y','transform.t.z'];
  static Future<(PuppetDocument,int)> run(PuppetDocument doc,int rig,int parameter)=>
      Isolate.run(()=>refresh(doc,rig,parameter,gpu:true));

  static Map<int,Map<int,Json>> readDrivers(PuppetDocument doc,int parameter,Set<int> ids,PuppetKey609 key,int nx,int ny){
    final raw=doc.parameters[parameter]['bindings'];
    if(raw is! List)throw const FormatException('No DepthBone parameter drivers');
    final drivers=<int,Map<int,Json>>{};
    for(final b in raw){
      if(b is! Json)throw const FormatException('Invalid parameter binding');
      if(!ids.contains(b['node']))continue;
      final channel=channels.indexOf(b['param_name'] is String?b['param_name'] as String:'');
      if(channel<0||b['interpolate_mode']!=null&&!const {'Linear','linear','Nearest','nearest'}.contains(b['interpolate_mode']))throw const FormatException('Unsupported DepthBone driver');
      final perBone=drivers.putIfAbsent(b['node'] as int,()=>{});
      if(perBone.containsKey(channel))throw const FormatException('Duplicate DepthBone driver');
      key.validateGrid(doc,b);
      final p=doc.parameters[parameter];
      final xs=PuppetAxis606.read(p,0).points,ys=p['is_vec2']==true?PuppetAxis606.read(p,1).points:<double>[0];
      final authored=List.generate(nx,(x)=>List<double?>.generate(ny,(y){
        if(b['isSet'][x][y]!=true)return null;
        final value=b['values'][x][y];
        if(value is! num||!value.isFinite||value.abs()>1e9)throw const FormatException('Sparse or invalid DepthBone driver');
        return value.toDouble();
      }));
      perBone[channel]={...b,'values':PuppetSparse684.resolve(xs,ys,authored)};
    }
    if(drivers.isEmpty)throw const FormatException('No authored DepthBone TRS drivers for armed parameter');
    return drivers;
  }

  /// Baked targets are the render source; bone drivers remain authoring data.
  /// Never suppress a driver without complete, supported target key grids.
  static final _covered=Expando<Map<int,Set<int>>>();
  static Set<int> covered(PuppetDocument doc,int parameter){
    final cached=_covered[doc]??<int,Set<int>>{};
    _covered[doc]=cached;
    return cached.putIfAbsent(parameter,(){
      final result=<int>{};
      if(!PuppetBone625.unique(doc))return result;
      final key=PuppetKey609(parameter,0,0);
      for(final rig in doc.parts.where((p)=>p.raw['type']=='DepthRigRoot')){
        try{
          final (nx,ny)=key.dimensions(doc);
          final ids=PuppetBone625.bones(doc,rig.index).map((b)=>b.raw['uuid'] as int).toSet();
          final drivers=readDrivers(doc,parameter,ids,key,nx,ny);
          final links=PuppetBone625.bindings(rig);
          if(links.isEmpty||links.length>64||nx*ny>256||ids.length>128)continue;
          var coordinates=0;
          for(final link in links){
            final sources=PuppetBone625.sources(link);
            if(sources.isEmpty||sources.any((id)=>!ids.contains(id)))throw const FormatException('Invalid bone sources');
            final target=doc.parts.firstWhere((p)=>p.raw['uuid']==link['target']);
            if(!const {'GridDeformer','PathDeformer'}.contains(target.raw['type']))throw const FormatException('Depth target');
            if(doc.parts.where((p)=>p.index!=rig.index&&p.raw['type']=='DepthRigRoot').any((p)=>PuppetBone625.bindings(p).any((b)=>b['target']==link['target'])))throw const FormatException('Shared target');
            coordinates+=PuppetKey609.coordinateCount(target);
            if(coordinates*nx*ny>1000000)throw const FormatException('Depth refresh capacity');
            final b=key.binding(doc,target.index);
            if(b==null||b['interpolate_mode']!=null&&!const {'Linear','linear','Nearest','nearest'}.contains(b['interpolate_mode']))throw const FormatException('Missing baked keys');
            key.validateGrid(doc,b);
            for(var x=0;x<nx;x++){for(var y=0;y<ny;y++){
              if(b['isSet'][x][y]!=true)throw const FormatException('Incomplete baked keys');
              PuppetKey609(parameter,x,y).offsets(doc,target.index);
            }}
          }
          result.addAll(drivers.keys);
        }catch(_){/* unsupported driver remains visible to existing diagnostics */}
      }
      return Set<int>.unmodifiable(result);
    });
  }

  /// Generate native five-point-axis templates, retaining authored flags.
  static Future<(PuppetDocument,int)> addFaceRoll(PuppetDocument doc,int rig)=>
      Isolate.run(()=>standard682(doc,rig,'Face::Roll',gpu:true));
  /// Transactional inspector refresh. Only replace complete, reproducible
  /// baked grids; hand-authored/sparse keys must use the explicit Refresh flow.
  static Future<PuppetDocument> autoRun683(PuppetDocument before,PuppetDocument edited,int rig)=>
      Isolate.run(()=>autoRefresh683(before,edited,rig,gpu:true));
  static PuppetDocument autoRefresh683(PuppetDocument before,PuppetDocument edited,int rig,{bool gpu=false}){
    PuppetBone625.check(before);PuppetBone625.check(edited);
    final ids=PuppetBone625.bones(before,rig).map((b)=>b.raw['uuid']).toSet();
    final links=PuppetBone625.bindings(before.parts[rig]);
    if(links.isEmpty)return edited;
    final targets=[for(final l in links)before.parts.indexWhere((p)=>p.raw['uuid']==l['target'])];
    if(targets.any((i)=>i<0))throw const FormatException('Missing DepthBone target');
    final affected=<int>[];
    var budget=0;
    for(var p=0;p<before.parameters.length;p++){
      final bs=before.parameters[p]['bindings'];
      if(bs==null)continue;
      if(bs is! List||bs.any((b)=>b is! Map))throw const FormatException('Invalid parameter bindings');
      final hasDriver=bs.any((b)=>ids.contains(b['node']));
      final key=PuppetKey609(p,0,0);
      final hasBake=targets.any((t)=>key.binding(before,t)!=null);
      if(!hasDriver&&!hasBake)continue;
      if(!hasDriver||!hasBake)throw const FormatException('Automatic refresh needs complete authored drivers and baked keys; use Force Depth Bone Refresh');
      final (nx,ny)=key.dimensions(before);
      budget+=nx*ny*targets.fold<int>(0,(n,t)=>n+PuppetKey609.coordinateCount(before.parts[t]));
      if(affected.length>=32||budget>1000000)throw const FormatException('Automatic refresh capacity');
      final (reference,_)=refresh(before,rig,p);
      for(final t in targets){
        final binding=key.binding(before,t);
        if(binding==null)throw const FormatException('Automatic refresh: missing baked target');
        key.validateGrid(before,binding);
        for(var x=0;x<nx;x++){for(var y=0;y<ny;y++){
          if(binding['isSet'][x][y]!=true)throw const FormatException('Automatic refresh: sparse baked keys');
          final k=PuppetKey609(p,x,y),old=k.offsets(before,t),expected=k.offsets(reference,t);
          if(old.length!=expected.length)throw const FormatException('Automatic refresh: key size mismatch');
          for(var i=0;i<old.length;i++){
            if(!old[i].isFinite||(old[i]-expected[i]).abs()>1e-5+expected[i].abs()*1e-6)throw const FormatException('Automatic refresh: manually edited keys protected');
          }
        }}
      }
      affected.add(p);
    }
    var next=edited;
    for(final p in affected){
      final (refreshed,_)=refresh(next,rig,p,gpu:gpu);
      next=refreshed;
    }
    return next;
  }
  static Future<(PuppetDocument,int)> addStandard682(PuppetDocument doc,int rig,String name)=>Isolate.run(()=>standard682(doc,rig,name,gpu:true));
  static (PuppetDocument,int) standard682(PuppetDocument doc,int rig,String name,{bool gpu=false}){
    PuppetBone625.check(doc);
    final xy=name=='Face::Yaw-Pitch'||name=='Body::Yaw-Pitch';
    if(!xy&&name!='Body::Roll'&&name!='Face::Roll')throw const FormatException('Unknown standard template');
    if(doc.parameters.any((p)=>p['name']==name))throw const FormatException('Standard parameter already exists');
    final specs=puppetStandard684.where((s)=>s.$1==name),ny=xy?5:1;
    final bones=PuppetBone625.bones(doc,rig),bindings=<Json>[];
    for(final spec in specs){
      final match=bones.where((b)=>b.raw['boneId']==spec.$2).toList();
      if(match.length!=1)throw FormatException('Standard ${spec.$2} bone required');
      final authored=List.generate(5,(_)=>List<double?>.filled(ny,null));
      for(final (x,y,v) in spec.$4){authored[(x+1)*2][xy?(y+1)*2:0]=v;}
      const axis=<double>[0,0.25,0.5,0.75,1];
      bindings.add({'node':match.single.raw['uuid'],'param_name':spec.$3,'interpolate_mode':'Linear',
        'isSet':[for(final row in authored)[for(final v in row)v!=null]],
        'values':PuppetSparse684.resolve(axis,xy?axis:<double>[0],authored)});
    }
    final added=doc.addParameter608(xy:xy,signed:true),parameter=added.parameters.length-1;
    final authored=added.editRoot((root){
      final p=(root['param'] as List)[parameter] as Json;p['name']=name;p['bindings']=bindings;
      p['axis_points']=[[0.0,0.25,0.5,0.75,1.0],xy?[0.0,0.25,0.5,0.75,1.0]:[0.0]];
      if(!xy)p['max']=[1.0,0.0];
    });
    return refresh(authored,rig,parameter,gpu:gpu);
  }

  static (PuppetDocument,int) refresh(PuppetDocument doc,int rig,int parameter,{bool gpu=false}){
    PuppetBone625.check(doc);
    if(!PuppetBone625.validIndex(doc,rig)||doc.parts[rig].raw['type']!='DepthRigRoot'||parameter<0||parameter>=doc.parameters.length)throw const FormatException('Depth rig / parameter');
    final bones=PuppetBone625.bones(doc,rig);
    final ids=bones.map((b)=>b.raw['uuid'] as int).toSet();
    final key=PuppetKey609(parameter,0,0);
    final (nx,ny)=key.dimensions(doc);
    if(nx*ny>256||bones.length>128)throw const FormatException('Depth refresh capacity');
    final drivers=readDrivers(doc,parameter,ids,key,nx,ny);
    final links=PuppetBone625.bindings(doc.parts[rig]);
    if(links.isEmpty||links.length>64)throw const FormatException('No targets / target capacity');
    final targets=<int>[];
    var coordinateCount=0;
    for(final link in links){
      final id=link['target'];
      final target=doc.parts.indexWhere((p)=>p.raw['uuid']==id);
      if(target<0)throw const FormatException('Missing DepthBone target');
      for(final other in doc.parts.where((p)=>p.index!=rig&&p.raw['type']=='DepthRigRoot')){
        if(PuppetBone625.bindings(other).any((b)=>b['target']==id))throw const FormatException('Target shared by multiple depth rigs');
      }
      final previous=key.binding(doc,target);
      if(previous!=null){
        key.validateGrid(doc,previous);
        if(previous['interpolate_mode']!=null&&!const {'Linear','linear','Nearest','nearest'}.contains(previous['interpolate_mode']))throw const FormatException('Unsupported deformation interpolation');
        for(var x=0;x<nx;x++){for(var y=0;y<ny;y++){
          PuppetKey609(parameter,x,y).offsets(doc,target);
        }}
      }
      coordinateCount+=PuppetKey609.coordinateCount(doc.parts[target]);
      targets.add(target);
    }
    if(coordinateCount*nx*ny>1000000)throw const FormatException('Depth refresh capacity');
    // Compute all results before a single root transaction. Never overwrite
    // original driver bindings or non-target parameters.
    final generated=<int,List<List<List<double>>>>{};
    for(final target in targets){
      generated[target]=List.generate(nx,(x)=>List.generate(ny,(y){
        final poses=<int,SkinPose628>{};
        for(final entry in drivers.entries){
          double value(int axis){final b=entry.value[axis];return b==null?0.0:(b['values'][x][y] as num).toDouble();}
          poses[entry.key]=SkinPose628(rotation:SkinVec628(value(0),value(1),value(2)),translation:SkinVec628(value(3),value(4),value(5)));
        }
        return PuppetSkin628.offsets(doc,rig,target,poses,gpu672:gpu);
      }));
    }
    List<List<double>> pairs(List<double> v)=>[for(var i=0;i<v.length;i+=2)[v[i],v[i+1]]];
    final next=doc.editRoot((root){
      final bindings=((root['param'] as List)[parameter] as Json)['bindings'] as List;
      for(final entry in generated.entries){
        final uuid=doc.parts[entry.key].raw['uuid'];
        final old=key.binding(doc,entry.key);
        final b=old==null?<String,dynamic>{'node':uuid,'param_name':'deform','interpolate_mode':'Linear','isSet':List.generate(nx,(_)=>List.filled(ny,false)),'values':List.generate(nx,(_)=>List<dynamic>.filled(ny,null))}:bindings.whereType<Json>().firstWhere((b)=>b['node']==uuid&&b['param_name']=='deform');
        if(old==null)bindings.add(b);
        for(var x=0;x<nx;x++){for(var y=0;y<ny;y++){
          final previous=b['values'][x][y],value=pairs(entry.value[x][y]);
          b['values'][x][y]=previous is Map?{...previous,'vertexOffsets':value}:value;
          b['isSet'][x][y]=true;
        }}
      }
    });
    return (next,targets.length*nx*ny);
  }
}
