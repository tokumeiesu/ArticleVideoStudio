import 'avs_language822.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'core.dart';
import 'mesh_editor.dart';
import 'mesh_gltf.dart';
import 'modeling_scene.dart' show scenePose,sceneParentId,sceneMemberships,defaultSceneRender,defaultExtraLights;

/// Port of StudioModelingSceneGlb453: merge buffer tables with explicit index
/// offsets. Source GLBs are generated only by the existing AVSM exporter.
/// World poses stay world poses; parent IDs are kept as AVS extras, not applied twice.
class SceneGlb {
  static const tables=['bufferViews','accessors','images','samplers','textures','materials','meshes','nodes','skins'];
  static const maxBytes=128*1024*1024;
  static List<double> _mul(List<double> a,List<double> b)=>[
    a[3]*b[0]+a[0]*b[3]+a[1]*b[2]-a[2]*b[1],
    a[3]*b[1]-a[0]*b[2]+a[1]*b[3]+a[2]*b[0],
    a[3]*b[2]+a[0]*b[1]-a[1]*b[0]+a[2]*b[3],
    a[3]*b[3]-a[0]*b[0]-a[1]*b[1]-a[2]*b[2]];
  static List<double> _rotation(List r){
    final a=r.map((x)=>(x as num).toDouble()*math.pi/360).toList();
    return _mul([0,0,math.sin(a[2]),math.cos(a[2])],_mul([0,math.sin(a[1]),0,math.cos(a[1])],[math.sin(a[0]),0,0,math.cos(a[0])]));
  }
  static List<num> worldPosition(List p)=>[p[0] as num,p[2] as num,-(p[1] as num)];
  static List<double> worldRotation(List r){final q=_rotation(r);return [q[0],q[2],-q[1],q[3]];}
  static List<double> cameraRotation(List r)=>_mul([-math.sqrt(.5),0,0,math.sqrt(.5)],_rotation(r));
  static Uint8List encode(List<(Json,MeshDocument)> models,Json camera,{bool preserveAvs=false,List<Json> cameraPresets=const []}){
    if(models.isEmpty||models.length>32)throw const FormatException('シーンGLBは1〜32個の表示メッシュが必要です');
    final lists={for(final k in tables)k:<Json>[]};final bin=BytesBuilder(copy:false),roots=<int>[],extensions=<String>{};
    void shift(Map row,String key,int n){if(row[key]!=null)row[key]=(row[key] as int)+n;}
    void shiftArray(Map row,String key,int n){if(row[key]!=null)row[key]=[for(final i in row[key] as List)(i as int)+n];}
    for(final (model,doc) in models){
      final data=MeshGltf.encode(doc);final h=ByteData.sublistView(data);final length=h.getUint32(12,Endian.little),start=20+length;
      final source=jsonDecode(utf8.decode(data.sublist(20,start))) as Json;
      final bytes=(source['buffers'][0]['byteLength'] as int);if(bin.length+bytes>maxBytes)throw const FormatException('シーンGLB容量上限');
      while(bin.length%4!=0){bin.addByte(0);}final offset=bin.length;bin.add(Uint8List.sublistView(data,start+8,start+8+bytes));
      final offsets={for(final k in tables)k:lists[k]!.length};
      extensions.addAll(((source['extensionsUsed'] as List?)??[]).cast<String>());
      for(final k in tables){for(final row in ((source[k] as List?)??[]).cast<Json>()){
        switch(k){
          case 'bufferViews': row['byteOffset']=((row['byteOffset'] as int?)??0)+offset;break;
          case 'accessors':shift(row,'bufferView',offsets['bufferViews']!);break;
          case 'images':shift(row,'bufferView',offsets['bufferViews']!);break;
          case 'textures':shift(row,'source',offsets['images']!);shift(row,'sampler',offsets['samplers']!);break;
          case 'materials':final pbr=row['pbrMetallicRoughness'] as Map?;for(final t in ['baseColorTexture','metallicRoughnessTexture']){if(pbr?[t] is Map)shift(pbr![t] as Map,'index',offsets['textures']!);}for(final t in ['normalTexture','occlusionTexture','emissiveTexture']){if(row[t] is Map)shift(row[t] as Map,'index',offsets['textures']!);}break;
          case 'meshes':for(final primitive in (row['primitives'] as List).cast<Json>()){shift(primitive,'indices',offsets['accessors']!);shift(primitive,'material',offsets['materials']!);final attrs=primitive['attributes'] as Map;for(final key in attrs.keys.toList()){shift(attrs,key as String,offsets['accessors']!);} for(final target in (primitive['targets'] as List? ?? const []).cast<Map>()){for(final key in target.keys.toList()){shift(target,key as String,offsets['accessors']!);}}}break;
          case 'nodes':shift(row,'mesh',offsets['meshes']!);shift(row,'skin',offsets['skins']!);shiftArray(row,'children',offsets['nodes']!);break;
          case 'skins':shift(row,'inverseBindMatrices',offsets['accessors']!);shift(row,'skeleton',offsets['nodes']!);shiftArray(row,'joints',offsets['nodes']!);break;
        }
        lists[k]!.add(row);
      }}
      final pose=scenePose(model),scale=pose['scale'] as List;
      roots.add(lists['nodes']!.length);
      lists['nodes']!.add({'name':model['name']??model['id'],'translation':worldPosition(pose['location'] as List),'rotation':worldRotation(pose['rotation'] as List),'scale':[scale[0],scale[2],scale[1]],'children':[for(final i in source['scenes'][0]['nodes'] as List)(i as int)+offsets['nodes']!],'extras':{'avsObjectId':model['id'],if(sceneParentId(model)!=null)'avsParentId':sceneParentId(model)}});
    }
    const aspect=16/9;
    final cameras=<Json>[];
    void addCamera(String name,Json camera){final perspective=camera['perspective']==true;
      roots.add(lists['nodes']!.length);lists['nodes']!.add({'name':name,'camera':cameras.length,'translation':worldPosition(camera['location'] as List),'rotation':cameraRotation(camera['rotation'] as List)});
      cameras.add({'name':name,'type':perspective?'perspective':'orthographic',if(perspective)'perspective':{'aspectRatio':aspect,'yfov':2*math.atan(math.tan((camera['fov'] as num)*math.pi/360)/aspect),'znear':camera['near'],'zfar':camera['far']}else 'orthographic':{'xmag':(camera['ortho_scale'] as num)/2,'ymag':(camera['ortho_scale'] as num)/(2*aspect),'znear':camera['near'],'zfar':camera['far']}});
    }
    if(cameraPresets.length>32)throw const FormatException('カメラプリセット上限');
    addCamera('AVS Camera',camera);for(final preset in cameraPresets)addCamera(preset['name'] as String,Map<String,dynamic>.from(preset['settings'] as Map));
    final lights=<Json>[];
    void addLight(String name,List rotation,num strength,List color,{String kind='directional',List location=const [0,0,0],num size=4,num power=700}){
      roots.add(lists['nodes']!.length);final node=<String,dynamic>{'name':name,'rotation':cameraRotation(rotation)};
      if(kind!='directional')node['translation']=worldPosition(location);
      if(kind=='area'){final rgb=color.map((v)=>((v as num)*255).round().clamp(0,255).toInt().toRadixString(16).padLeft(2,'0')).join().toUpperCase();node['extras']={'avsLightType':'area','avsPower':power*strength,'avsSize':size,'avsColor':'#$rgb'};}
      else{node['extensions']={'KHR_lights_punctual':{'light':lights.length}};lights.add({'type':kind,'intensity':kind=='point'?power*strength:strength,'color':color});}
      lists['nodes']!.add(node);
    }
    addLight('AVS Directional Light',camera['light_rotation'] as List,camera['light_strength'] as num,[1,1,1]);
    final extra=(camera['extra_lights'] as List?)??defaultExtraLights();for(var i=0;i<extra.length;i++){final light=extra[i] as Map;if((light['strength'] as num)>0)addLight('AVS Light ${i+2}',light['rotation'] as List,light['strength'] as num,light['color'] as List,kind:light['kind'] as String? ??'directional',location:light['location'] as List? ??[0,0,0],size:light['size'] as num? ??4,power:light['power'] as num? ??700);}extensions.add('KHR_lights_punctual');
    while(bin.length%4!=0){bin.addByte(0);}final payload=bin.takeBytes();
    final root={'asset':{'version':'2.0','generator':'AVS Next Scene'},'scene':0,'scenes':[{'nodes':roots,'extras':{'avsAmbient':camera['ambient']}}],for(final k in tables)if(lists[k]!.isNotEmpty)k:lists[k],'cameras':cameras,'extensionsUsed':extensions.toList(),'extensions':{'KHR_lights_punctual':{'lights':lights}},'buffers':[{'byteLength':payload.length}]};
    // Optional AVS-specific metadata is ignored by standard glTF readers. It
    // preserves native topology/rig/material data without re-normalizing vertices.
    if(preserveAvs){final ids=models.map((m)=>m.$1['id']).toSet();root['extras']={'avsSceneSnapshot':{'schema':1,'settings':camera,'camera_presets':cameraPresets,'models':[for(final (n,d) in models){'source_id':n['id'],'name':n['name']??n['id'],'pose':n['avs_snapshot_pose']??scenePose(n),'parent':ids.contains(sceneParentId(n))?sceneParentId(n):null,'collections':sceneMemberships(n),if(n['legacy'] is Map&&n['legacy']['scene_object_view_hidden_v1']==true)'view_hidden':true,if(n['legacy'] is Map&&n['legacy']['scene_object_render_hidden_v1']==true)'render_hidden':true,if(n['legacy'] is Map&&n['legacy']['scene_pose_keys_v1'] is List)'pose_keys':n['legacy']['scene_pose_keys_v1'],if(n['legacy'] is Map&&n['legacy']['scene_curves851'] is Map)'pose_curves851':n['legacy']['scene_curves851'],if(n['legacy'] is Map&&n['legacy']['scene_relative_bind_v1'] is Map)'relative_bind':n['legacy']['scene_relative_bind_v1'],if(n['legacy'] is Map&&n['legacy']['scene_parent_animation_v1']==true)'parent_animation':true,if(n['source_in'] is int)'source_in':n['source_in'],if(n['avs_tick_rate'] is int)'tick_rate':n['avs_tick_rate'],'document':d.toJson()}]}};}
    final text=utf8.encode(jsonEncode(root)),jsonLen=(text.length+3)&~3,total=28+jsonLen+payload.length;
    if(total>maxBytes)throw const FormatException('シーンGLB容量上限');final out=Uint8List(total),header=ByteData.sublistView(out);
    for(final (offset,value) in [(0,0x46546c67),(4,2),(8,total),(12,jsonLen),(16,0x4e4f534a),(20+jsonLen,payload.length),(24+jsonLen,0x004e4942)]){header.setUint32(offset,value,Endian.little);}
    out.fillRange(20,20+jsonLen,32);out.setRange(20,20+text.length,text);out.setRange(28+jsonLen,total,payload);return out;
  }
  /// Static standard GLB scene import. Preserve dimensions via placement pose,
  /// not by independently normalizing each mesh to the same size.
  /// Native AVS snapshots are always preferred; malformed snapshots never fall back.
  static Future<Json> decodeScene(Uint8List bytes,{Json? fallbackSettings}) async {
    if(bytes.length<28||bytes.length>MeshGltf.maxBytes){
      return decodeAvsSnapshot(bytes);
    }
    final h=ByteData.sublistView(bytes),n=h.getUint32(12,Endian.little);
    if(h.getUint32(0,Endian.little)!=0x46546c67||h.getUint32(4,Endian.little)!=2||h.getUint32(8,Endian.little)!=bytes.length||n%4!=0||n>bytes.length-28||h.getUint32(16,Endian.little)!=0x4e4f534a||h.getUint32(24+n,Endian.little)!=0x004e4942||h.getUint32(20+n,Endian.little)!=bytes.length-28-n)throw const FormatException('シーンGLBチャンク不正');
    final raw=jsonDecode(utf8.decode(bytes.sublist(20,20+n)));
    if(raw is! Map)throw const FormatException('GLB JSON不正');
    final extras=raw['extras'];if(extras is Map&&extras.containsKey('avsSceneSnapshot'))return decodeAvsSnapshot(bytes);
    final nodes=raw['nodes'],scenes=raw['scenes'];
    if(nodes is! List||nodes.isEmpty||nodes.length>128||scenes is! List||scenes.length!=1||(raw['scene']??0)!=0)throw const FormatException('単一の静的シーン・最大128ノードのみ対応');
    final root=scenes[0];if(root is! Map||root['nodes'] is! List)throw const FormatException('GLBシーン階層不正');
    final seen=<int>{},meshNodes=<int>[],parents=<int,int?>{},metadata=<int,Map>{};
    final settings=<String,dynamic>{...defaultSceneRender(),...?fallbackSettings};
    final cameraPresets=<Json>[];final cameraNames=<String>{};var cameras=0,lights=0,extraCount=0;var mainLight=false;final importedLights=defaultExtraLights();
    List<double> vec(Object? v,List<double> defaults){if(v==null)return defaults;if(v is! List||v.length!=defaults.length||v.any((x)=>x is! num||!x.isFinite))throw const FormatException('GLB TRS不正');return v.map((x)=>(x as num).toDouble()).toList();}
    List<double> euler(List<double> q){
      final norm=math.sqrt(q.fold<double>(0,(s,x)=>s+x*x));if((norm-1).abs()>1e-4)throw const FormatException('GLB回転不正');
      final x=q[0]/norm,y=q[1]/norm,z=q[2]/norm,w=q[3]/norm;
      final sy=(2*(w*y-z*x)).clamp(-1.0,1.0).toDouble();
      // Match Rz Ry Rx, including the gimbal singularity.
      if(sy.abs()>1-1e-10)return [0,sy.sign*90,math.atan2(2*(w*z-x*y),1-2*(x*x+z*z))*180/math.pi];
      return [math.atan2(2*(w*x+y*z),1-2*(x*x+y*y))*180/math.pi,math.asin(sy)*180/math.pi,math.atan2(2*(w*z+x*y),1-2*(y*y+z*z))*180/math.pi];
    }
    Map at(Object? list,Object? i){if(list is! List||i is! int||i<0||i>=list.length||list[i] is! Map)throw const FormatException('GLB参照不正');return list[i] as Map;}
    double number(Object? v){if(v is! num||!v.isFinite)throw const FormatException('GLB数値不正');return v.toDouble();}
    void walk(Object? id,int? parent,int depth,Map? wrapper){
      final node=at(nodes,id);final i=id as int;
      if(depth>16||!seen.add(i)||node.containsKey('matrix')||node.containsKey('skin')||node.containsKey('weights'))throw const FormatException('GLB階層・TRS制約');
      final ex=node['extras'];if(ex is Map&&ex.containsKey('avsLightType')){
        if(ex['avsLightType']!='area'||depth!=1||node.containsKey('children')||node.containsKey('mesh')||node.containsKey('camera')||node.containsKey('extensions')||extraCount>=7||++lights>8)throw const FormatException('AVSエリアライト構造・灯数不正');
        final color=ex['avsColor'];if(color is! String||!RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(color))throw const FormatException('エリアライト色不正');
        final t=vec(node['translation'],[0,0,0]),q=vec(node['rotation'],[0,0,0,1]),s=vec(node['scale'],[1,1,1]);if(s.any((v)=>v!=1))throw const FormatException('エリアライト拡縮未対応');
        importedLights[extraCount++]={'kind':'area','location':[t[0],-t[2],t[1]],'rotation':euler(_mul([math.sqrt(.5),0,0,math.sqrt(.5)],q)),'strength':1.0,'color':[for(var i=0;i<3;i++)int.parse(color.substring(1+i*2,3+i*2),radix:16)/255],'size':number(ex['avsSize']),'power':number(ex['avsPower'])};return;
      }
      final ext=node['extensions'];
      if(node.containsKey('camera')||ext!=null){
        if(depth!=1||node.containsKey('mesh')||node.containsKey('children'))throw const FormatException('カメラ・ライトは独立ルートのみ対応');
        final q=vec(node['rotation'],[0,0,0,1]),t=vec(node['translation'],[0,0,0]),s=vec(node['scale'],[1,1,1]);if(s.any((x)=>x!=1))throw const FormatException('カメラ・ライト拡縮未対応');
        final rot=euler(_mul([math.sqrt(.5),0,0,math.sqrt(.5)],q));
        if(node.containsKey('camera')){
          if(++cameras>33)throw const FormatException('カメラ数上限');
          final c=at(raw['cameras'],node['camera']),type=c['type'];
          if(type!='perspective'&&type!='orthographic')throw const FormatException('GLBカメラ形式不正');
          final p=c[type];if(p is! Map)throw const FormatException('GLBカメラ設定不正');
          final cfg=<String,dynamic>{...settings,'location':[t[0],-t[2],t[1]],'rotation':rot,'perspective':type=='perspective','near':number(p['znear']),'far':number(p['zfar']??1000)};
          if(type=='perspective'){final aspect=number(p['aspectRatio']??16/9);cfg['fov']=2*math.atan(math.tan(number(p['yfov'])/2)*aspect)*180/math.pi;}else{cfg['ortho_scale']=number(p['xmag'])*2;}
          if(cameras==1){settings.addAll(cfg);}else{var name=node['name'] is String?(node['name'] as String).trim():'';if(name.isEmpty||name.length>80||cameraNames.contains(name))name='Camera $i';while(!cameraNames.add(name)){name='$name $i';}cameraPresets.add({'name':name,'settings':cfg});}

        }
        if(ext!=null){
          if(ext is! Map||ext.length!=1||ext['KHR_lights_punctual'] is! Map||++lights>8)throw const FormatException('最大8平行光のみ対応');
          final extensions=raw['extensions'];if(extensions is! Map||extensions['KHR_lights_punctual'] is! Map)throw const FormatException('GLBライト参照不正');
          final l=at(extensions['KHR_lights_punctual']['lights'],ext['KHR_lights_punctual']['light']);
          if(l['type']!='directional'&&l['type']!='point')throw const FormatException('スポットライトは未対応');if(l['range']!=null)throw const FormatException('距離制限付きライトは未対応');
          final color=vec(l['color'],[1,1,1]),strength=number(l['intensity']??1);if(color.any((v)=>v<0||v>1)||strength<0||strength>(l['type']=='point'?400000:4))throw const FormatException('ライトの色・強度が範囲外');
          if(l['type']=='point'){if(extraCount>=7)throw const FormatException('追加ライトは最大7灯');importedLights[extraCount++]={'kind':'point','location':[t[0],-t[2],t[1]],'rotation':rot,'strength':1.0,'color':color,'power':strength};}else if(!mainLight&&color.every((v)=>v==1)){mainLight=true;settings.addAll({'light_rotation':rot,'light_strength':strength});}else{if(extraCount>=7)throw const FormatException('色付き平行光は最大7灯');importedLights[extraCount++]={'rotation':rot,'strength':strength,'color':color};}
        }
      }
      if(ex is Map&&ex['avsObjectId'] is String)wrapper=node;
      if(node.containsKey('mesh')){meshNodes.add(i);parents[i]=parent;metadata[i]=wrapper??node;parent=i;wrapper=null;}
      final children=node['children'];if(children!=null){if(children is! List)throw const FormatException('GLB子参照不正');for(final c in children){walk(c,parent,depth+1,wrapper);}}
    }
    for(final id in root['nodes'] as List){walk(id,null,1,null);}
    if(lights>0){if(!mainLight)settings['light_strength']=0.0;settings['extra_lights']=importedLights;}
    if(meshNodes.isEmpty||meshNodes.length>32)throw const FormatException('シーンは1〜32メッシュまで');
    final models=<Json>[],sourceIds=<int,String>{};
    final names=<String>{};var documentBytes=0;
    for(final i in meshNodes){final node=metadata[i]!,ex=node['extras'];final id=ex is Map&&ex['avsObjectId'] is String?ex['avsObjectId'] as String:'gltf-$i';if(!names.add(id))throw const FormatException('GLBオブジェクトID重複');sourceIds[i]=id;}
    for(final i in meshNodes){
      final node=metadata[i]!,ex=node['extras'];late List<double> center;late double radius;
      final doc=await MeshGltf.decode(bytes,binary:true,sceneMeshNode:i,onSceneBounds:(c,r){center=c;radius=r;});
      if(radius<.001||radius>100||center.any((x)=>x.abs()>1000))throw const FormatException('配置寸法がAVSの範囲外');
      final document=doc.toJson(),size=utf8.encode(jsonEncode(document)).length;documentBytes+=size;if(size>MeshDocument.maxBytes||documentBytes>maxBytes)throw const FormatException('復元メッシュ容量上限');
      final explicitParent=ex is Map?ex['avsParentId']:null;
      final collections=ex is Map&&ex['avsCollections'] is List?ex['avsCollections']:['Collection'];
      models.add({'source_id':sourceIds[i],'name':node['name'] is String&&(node['name'] as String).trim().isNotEmpty?node['name']:'Mesh $i','pose':{'location':[center[0],-center[2],center[1]],'rotation':[0,0,0],'scale':[radius,radius,radius]},'parent':explicitParent??sourceIds[parents[i]],'collections':collections,'document':document});
    }
    if(models.any((m)=>m['parent']!=null&&!names.contains(m['parent'])))throw const FormatException('GLB親子参照不正');
    return {'settings':settings,'models':models,'camera_presets':cameraPresets};
  }
  static Json decodeAvsSnapshot(Uint8List bytes){
    if(bytes.length<28||bytes.length>maxBytes)throw const FormatException('シーンGLB容量・ヘッダー不正');
    final h=ByteData.sublistView(bytes),n=h.getUint32(12,Endian.little);
    if(h.getUint32(0,Endian.little)!=0x46546c67||h.getUint32(4,Endian.little)!=2||h.getUint32(8,Endian.little)!=bytes.length||n%4!=0||n>bytes.length-28||h.getUint32(16,Endian.little)!=0x4e4f534a||h.getUint32(24+n,Endian.little)!=0x004e4942||h.getUint32(20+n,Endian.little)!=bytes.length-28-n)throw const FormatException('シーンGLBチャンク不正');
    final root=jsonDecode(utf8.decode(bytes.sublist(20,20+n)));final extras=root is Map?root['extras']:null;final snapshot=extras is Map?extras['avsSceneSnapshot']:null;
    if(snapshot is! Map||snapshot['schema']!=1||snapshot['settings'] is! Map||snapshot['models'] is! List)throw const FormatException('AVSシーン復元情報なし（00.190以降のAVSシーンGLBを使用してください）');
    final entries=snapshot['models'] as List;if(entries.isEmpty||entries.length>32)throw const FormatException('シーンオブジェクト数不正');
    final models=<Json>[],ids=<String>{};
    for(final raw in entries){if(raw is! Map||raw['source_id'] is! String||!ids.add(raw['source_id'] as String)||raw['name'] is! String||raw['pose'] is! Map||raw['collections'] is! List||raw['document'] is! Map)throw const FormatException('AVSシーンオブジェクト不正');final doc=MeshDocument.parse(raw['document']);models.add({...Map<String,dynamic>.from(raw),'document':doc.toJson()});}
    if(models.any((m)=>m['parent']!=null&&!ids.contains(m['parent'])))throw const FormatException('AVSシーン親子参照不正');
    return {'settings':{...defaultSceneRender(),...Map<String,dynamic>.from(snapshot['settings'] as Map)},'models':models,'camera_presets':snapshot['camera_presets']??[]};
  }
}
Future<void> saveSceneGlb(BuildContext context,List<Json> models,Json camera,{List<Json> cameraPresets=const []})async{
  final docs=<(Json,MeshDocument)>[];var total=0;
  for(final model in models){final file=File(model['path'] as String);final length=await file.length();total+=length;if(length>MeshDocument.maxBytes||total>SceneGlb.maxBytes)throw const FormatException('シーン素材容量上限');docs.add((model,MeshDocument.parse(jsonDecode(await file.readAsString()))));}
  final bytes=SceneGlb.encode(docs,camera,preserveAvs:true,cameraPresets:cameraPresets);String? path;
  try{final location=await getSaveLocation(suggestedName:'scene.glb',acceptedTypeGroups:[const XTypeGroup(label:'GLB',extensions:['glb'])]);if(location==null)return;path=location.path;}
  on UnsupportedError{final dir=await (await getApplicationDocumentsDirectory()).createTemp('scene-');path='${dir.path}${Platform.pathSeparator}scene.glb';}
  await XFile.fromData(bytes,name:'scene.glb',mimeType:'model/gltf-binary').saveTo(path);
  if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(avsFormat822(context,'format.87f3e19a95eb466b',{'v1': (path).toString()}))));
}
