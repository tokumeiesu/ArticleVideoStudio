import 'dart:convert';
import 'dart:math' as math;
import 'dart:io' show zlib;
import 'dart:ui' show Offset;
import 'mesh_texture.dart';
import 'dart:typed_data';
import 'mesh_editor.dart';
import 'gltf_action_bank867.dart';

part 'mesh_gltf_motion863.dart';
part 'mesh_gltf_action_library871.dart';
part 'mesh_gltf_nla_bake870.dart';
part 'mesh_gltf_import_skin864.dart';
part 'mesh_gltf_morph865.dart';

/// Bounded self-contained glTF 2.0 surface interchange; skin export only.
class MeshGltf {
  static const maxBytes=32*1024*1024;
  static const _magic=0x46546c67,_json=0x4e4f534a,_bin=0x004e4942;
  static Never _fail(String s)=>throw FormatException('glTF: $s');
  static Map _map(Object? v){if(v is! Map) _fail('オブジェクト不正');return v;}
  static List _list(Object? v){if(v is! List) _fail('配列不正');return v;}
  static int _int(Object? v,int max){if(v is! int||v<0||v>max)_fail('整数範囲不正');return v;}
  static Map _at(Object? v,Object? i){final a=_list(v);if(a.isEmpty)_fail('空の参照配列');return _map(a[_int(i,a.length-1)]);}
  static Map _one(Object? v){final a=_list(v);if(a.length!=1)_fail('単一要素のみ対応');return _map(a.first);}
  static List<double> _vec(Object? raw,List<double> fallback){if(raw==null)return fallback;final a=_list(raw);if(a.length!=fallback.length||a.any((x)=>x is! num||!x.isFinite||x.abs()>1e12))_fail('変形不正');return a.map((x)=>(x as num).toDouble()).toList();}
  static Future<MeshDocument> decode(Uint8List bytes,{required bool binary,int? sceneMeshNode,void Function(List<double>,double)? onSceneBounds,Future<int> Function(List<String>)? selectAction866,int? actionIndex866,void Function(Map<String,int>)? onBoneChannels868}) async {
    if(bytes.isEmpty||bytes.length>maxBytes)_fail('最大32 MiB');
    Uint8List? bin;Object? raw;
    if(binary){
      final d=ByteData.sublistView(bytes);
      if(bytes.length<20||d.getUint32(0,Endian.little)!=_magic||d.getUint32(4,Endian.little)!=2||d.getUint32(8,Endian.little)!=bytes.length)_fail('GLBヘッダー不正');
      var pos=12, chunks=0;
      while(pos<bytes.length){
        if(pos+8>bytes.length)_fail('チャンクヘッダー不正');
        final len=d.getUint32(pos,Endian.little),type=d.getUint32(pos+4,Endian.little);pos+=8;
        if(len%4!=0||len>bytes.length-pos)_fail('チャンク長不正');
        final chunk=Uint8List.sublistView(bytes,pos,pos+len);pos+=len;
        if(chunks==0&&type==_json){raw=jsonDecode(utf8.decode(chunk));}
        else if(chunks==1&&type==_bin){bin=chunk;}
        else {_fail('未対応チャンク');}chunks++;
      }
      if(chunks!=2||bin==null)_fail('JSON/BINチャンク必須');
    } else {raw=jsonDecode(utf8.decode(bytes));}
    final root=_map(raw), asset=_map(root['asset']);
    final actions=root['animations']==null?const []:_list(root['animations']);
    if(actions.length>32)_fail('アクションは最大32件です');
    if(actions.length>1||actionIndex866!=null){
      if(sceneMeshNode!=null)_fail('複数アクションは3D素材として読み込んでください');
      final names=List<String>.unmodifiable(List.generate(actions.length,(i){
        final label=_map(actions[i])['name'];
        return label is String&&label.trim().isNotEmpty?String.fromCharCodes(label.trim().runes.take(80)):'Action ${i+1}';
      }));
      final selection=actionIndex866??(selectAction866==null?null:await selectAction866(names));
      if(selection==null)_fail('読み込むアクションを選んでください');
      if(selection<0||selection>=actions.length)_fail('アクションが範囲外です');
      root['animations']=[{..._map(actions[selection]),'name':names[selection]}];
    }
    if(root.containsKey('extensions')&&(sceneMeshNode==null||_map(root['extensions']).keys.any((k)=>k!='KHR_lights_punctual')))_fail('拡張未対応');
    if(asset['version']!='2.0'||(asset['minVersion']!=null&&asset['minVersion']!='2.0'))_fail('2.0のみ対応');
    final skinned=root['skins']!=null&&_list(root['skins']).isNotEmpty;
    final animated=root['animations']!=null&&_list(root['animations']).isNotEmpty;
    if(sceneMeshNode!=null&&(skinned||animated))_fail('複合シーンでの骨格・アニメーション読み込みは未対応です。3D素材として開いてください');

    for(final k in ['extensionsRequired','extensionsUsed']){if(root[k]!=null&&_list(root[k]).any((e)=>e!='KHR_materials_unlit'&&!(sceneMeshNode!=null&&e=='KHR_lights_punctual')))_fail('$k 未対応');}
    final buffer=_one(root['buffers']);final len=_int(buffer['byteLength'],maxBytes);
    if(binary){if(buffer.containsKey('uri')||bin==null||bin.length<len||bin.length-len>3)_fail('BIN長不正');}
    else {
      final uri=buffer['uri'];if(uri is! String)_fail('埋め込みバッファ必須');
      const prefixes=['data:application/octet-stream;base64,','data:application/gltf-buffer;base64,'];
      final matching=prefixes.where((p)=>uri.startsWith(p));final prefix=matching.isEmpty?null:matching.first;
      if(prefix==null)_fail('外部バッファ未対応');
      bin=base64Decode(uri.substring(prefix.length));if(bin.length!=len)_fail('バッファ長不正');
    }
    final bufferBytes=bin;final data=ByteData.sublistView(bufferBytes,0,len);
    final scene=_one(root['scenes']),nodes=_list(root['nodes']),meshes=_list(root['meshes']);
    final morph=_GltfMorph865.forScene(root,data,scene);
    if(morph!=null&&sceneMeshNode!=null)_fail('シェイプキーを含む複合シーンは未対応です。単一3D素材として開いてください');
    if(animated&&!skinned&&morph==null)_fail('骨格・シェイプキー以外のアニメーションは未対応です');
    final bind=skinned?_GltfSkinImport864(root,data,scene,morph?.node):null;
    if((root['scene']??0)!=0||nodes.isEmpty||nodes.length>(skinned?160:sceneMeshNode==null?32:128)||meshes.isEmpty||meshes.length>32||scene.containsKey('extensions')||buffer.containsKey('extensions'))_fail('シーン上限・拡張未対応');
    // Resolve accessor range within its view, including stride and alignment.
    (Map,int,int,int) access(Object? id,{required bool positions,bool uv=false}){
      final a=_at(root['accessors'],id),v=_at(root['bufferViews'],a['bufferView']);
      if(a.containsKey('extensions')||v.containsKey('extensions')||a.containsKey('sparse')||(!uv&&a['normalized']==true)||v['buffer']!=0)_fail('未対応アクセサ');
      final component=a['componentType'];final size=component==5121?1:component==5123?2:component==5125||component==5126?4:0;
      if(uv?(a['type']!='VEC2'||!(component==5126&&a['normalized']!=true||[5121,5123].contains(component)&&a['normalized']==true)):positions?(a['type']!='VEC3'||component!=5126):(a['type']!='SCALAR'||![5121,5123,5125].contains(component)))_fail('アクセサ型不正');
      final count=_int(a['count'],positions?MeshDocument.maxVertices:MeshDocument.maxFaces*3),element=uv?size*2:positions?12:size;
      final off=_int(v['byteOffset']??0,len),length=_int(v['byteLength'],len),rel=_int(a['byteOffset']??0,length);
      final stride=_int(v['byteStride']??element,252);
      if(count==0||off+length>len||stride<element||stride%size!=0||rel%size!=0||(off+rel)%size!=0||(!positions&&v.containsKey('byteStride'))||(positions&&stride%4!=0)||rel+(count-1)*stride+element>length)_fail('アクセサ範囲・整列不正');
      return (a,off+rel,stride,count);
    }
    final points=<List<double>>[],faces=<List<int>>[],visited=<int>{};
    final cornerUv=<Offset?>[],faceMaterials=<int>[];
    final materialIds=<int>{};
    final materials=<int,MeshMaterial>{};
    final wrapped=<int,(bool,bool)>{};
    final imageCache=<(int,bool),MeshTexture>{};
    var pixelBudget=0,derivedBudget=0;
    void reserveDerived(int pixels){derivedBudget+=pixels;if(derivedBudget>MeshDocument.maxTexturePixels)_fail('変換後のデータ画像合計画素数上限');}
    double factor(Object? raw,double fallback){if(raw==null)return fallback;if(raw is! num||!raw.isFinite||raw<0||raw>1)_fail('材質係数不正');return raw.toDouble();}
    List<double> factors(Object? raw,List<double> fallback){final a=_vec(raw,fallback);if(a.any((v)=>v<0||v>1))_fail('材質係数不正');return a;}
    Future<MeshTexture> loadTexture(Object? info,int material,{bool dataMap=false}) async {
      final t=_map(info);if((t['texCoord']??0)!=0||t.containsKey('extensions'))_fail('TEXCOORD_0のみ対応');
      final tex=_at(root['textures'],t['index']);if(tex.containsKey('extensions'))_fail('画像拡張未対応');
      final sampler=tex['sampler']==null?{}:_at(root['samplers'],tex['sampler']);if(sampler.containsKey('extensions'))_fail('サンプラー拡張未対応');
      final wrapS=sampler['wrapS']??10497,wrapT=sampler['wrapT']??10497;
      if(![33071,33648,10497].contains(wrapS)||![33071,33648,10497].contains(wrapT))_fail('サンプラー境界設定不正');
      final previous=wrapped[material]??(false,false);
      wrapped[material]=(previous.$1||wrapS!=33071,previous.$2||wrapT!=33071);
      final images=_list(root['images']),id=_int(tex['source'],images.length-1);
      final cacheKey=(id,dataMap);
      if(imageCache.containsKey(cacheKey))return imageCache[cacheKey]!;
      final image=_map(images[id]);if(image.containsKey('extensions'))_fail('画像拡張未対応');
      late Uint8List encoded;late String mime;
      if(image.containsKey('bufferView')){
        if(image.containsKey('uri'))_fail('画像の二重参照');
        final view=_at(root['bufferViews'],image['bufferView']);
        final off=_int(view['byteOffset']??0,len),size=_int(view['byteLength'],len);
        if(view['buffer']!=0||view.containsKey('byteStride')||view.containsKey('extensions')||off+size>len||size==0)_fail('画像バッファ範囲不正');
        encoded=Uint8List.sublistView(bufferBytes,off,off+size);mime=image['mimeType'] is String?image['mimeType'] as String:'';
      }else{
        final uri=image['uri'];if(uri is! String)_fail('画像は埋め込みのみ対応');
        const png='data:image/png;base64,',jpeg='data:image/jpeg;base64,';
        final prefix=uri.startsWith(png)?png:uri.startsWith(jpeg)?jpeg:null;if(prefix==null)_fail('外部画像・画像形式未対応');
        mime=prefix==png?'image/png':'image/jpeg';if(image['mimeType']!=null&&image['mimeType']!=mime)_fail('画像MIME不一致');
        encoded=base64Decode(uri.substring(prefix.length));
      }
      final isPng=encoded.length>=8&&(const [137,80,78,71,13,10,26,10]).asMap().entries.every((e)=>encoded[e.key]==e.value);
      final isJpeg=encoded.length>=3&&encoded[0]==255&&encoded[1]==216&&encoded[2]==255;
      if(!(mime=='image/png'&&isPng||mime=='image/jpeg'&&isJpeg))_fail('PNG/JPEG画像形式不正');
      late MeshTexture decoded;try{decoded=await MeshTexture.fromEncoded(encoded,dataMap:dataMap);}on Exception catch(e){_fail('画像デコード失敗: $e');}pixelBudget+=decoded.width*decoded.height;if(pixelBudget>MeshDocument.maxTexturePixels)_fail('画像合計画素数上限');imageCache[cacheKey]=decoded;return decoded;
    }
    Future<MeshMaterial> readMaterial(int id) async {
      if(id==-1)return MeshMaterial([255,255,255],roughness:1,pbr:true,metallic:1);
      final m=_at(root['materials'],id),pbr=m['pbrMetallicRoughness']==null?{}:_map(m['pbrMetallicRoughness']);
      if((m['alphaMode']??'OPAQUE')!='OPAQUE'||m.containsKey('emissiveTexture')||pbr.containsKey('extensions'))_fail('透過・発光画像・拡張未対応');
      final ext=m['extensions']==null?{}:_map(m['extensions']);if(ext.keys.any((k)=>k!='KHR_materials_unlit'))_fail('材質拡張未対応');
      final color=factors(pbr['baseColorFactor'],[1,1,1,1]),em=factors(m['emissiveFactor'],[0,0,0]);
      final rgb=color.take(3).map(_srgbByte).toList();
      final texture=pbr['baseColorTexture']==null?null:await loadTexture(pbr['baseColorTexture'],id);
      final normalInfo=m['normalTexture'],aoInfo=m['occlusionTexture'],mrInfo=pbr['metallicRoughnessTexture'];
      final sourceNormal=normalInfo==null?null:await loadTexture(normalInfo,id,dataMap:true);
      if(sourceNormal!=null)reserveDerived(sourceNormal.width*sourceNormal.height);
      final normal=sourceNormal==null?null:convertNormal(sourceNormal,toAvs:true);
      final strengthRaw=normalInfo==null?1:(_map(normalInfo)['scale']??1);
      if(strengthRaw is! num||!strengthRaw.isFinite||strengthRaw<0||strengthRaw>2)_fail('法線強度は0～2のみ対応');
      final ao=aoInfo==null?null:await loadTexture(aoInfo,id,dataMap:true);
      final mr=mrInfo==null?null:await loadTexture(mrInfo,id,dataMap:true);
      final aoStrength=aoInfo==null?1.0:factor(_map(aoInfo)['strength'],1);
      if(ao!=null||mr!=null)reserveDerived(math.max(ao?.width??1,mr?.width??1)*math.max(ao?.height??1,mr?.height??1));
      final orm=ao==null&&mr==null?null:combineOrm(ao,mr,aoStrength);
      // Preserve scalar metallic/roughness; emissive RGB remains an approximation.
      final emission=List.generate(3,(i)=>color[i]>0?em[i]/color[i]:em[i]).reduce(math.max).clamp(0.0,1.0).toDouble();
      return MeshMaterial(rgb,roughness:factor(pbr['roughnessFactor'],1),pbr:true,metallic:factor(pbr['metallicFactor'],1),emission:emission,unlit:ext.containsKey('KHR_materials_unlit'),texture:texture,normalMap:normal,normalStrength:strengthRaw.toDouble(),ormMap:orm);
    }
    var primitiveCount=0;
    List<double> cross(List<double>a,List<double>b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]];
    void appendPrimitive(Map primitive,List<double> Function(List<double>) transform,bool flip,Map<(int,int),int> shared){
      if(++primitiveCount>32||primitive.containsKey('extensions')||(primitive['mode']??4)!=4||(morph==null&&primitive.containsKey('targets')))_fail('静的TRIANGLESのみ・最大32プリミティブ');
      final attrs=_map(primitive['attributes']);
      if(attrs.keys.any((k)=>(k.toString().startsWith('JOINTS_')||k.toString().startsWith('WEIGHTS_'))&&
          (bind==null||!const ['JOINTS_0','WEIGHTS_0'].contains(k))))_fail('1頂点4ボーンを超えるウェイトは未対応です');
      final p=access(attrs['POSITION'],positions:true);
      final vertices=List<List<double>>.generate(p.$4,(i)=>List.generate(3,(j)=>data.getFloat32(p.$2+i*p.$3+4*j,Endian.little)));
      if(vertices.length<3||vertices.any((v)=>v.any((x)=>!x.isFinite||x.abs()>1e12)))_fail('頂点不正');
      List<int> indices;
      if(primitive.containsKey('indices')){
        final a=access(primitive['indices'],positions:false);
        indices=List.generate(a.$4,(i){final at=a.$2+i*a.$3;return switch(a.$1['componentType']){5121=>data.getUint8(at),5123=>data.getUint16(at,Endian.little),_=>data.getUint32(at,Endian.little)};});
      }else{indices=List.generate(vertices.length,(i)=>i);}
      if(indices.isEmpty||indices.length%3!=0||faces.length+indices.length~/3>MeshDocument.maxFaces||indices.any((i)=>i>=vertices.length))_fail('面インデックス・合計上限');
      final used=indices.toSet().toList()..sort();
      final positionId=attrs['POSITION'] as int;
      final pending=used.where((i)=>!shared.containsKey((positionId,i))).toList();
      if(points.length+pending.length>MeshDocument.maxVertices)_fail('合計頂点上限（UVシーム等による分割を含む）');
      final weights=bind?.weights(attrs,vertices.length);
      final deltas=morph?.deltas(primitive,vertices.length);
      if(weights!=null){
        for(final i in used){final prev=shared[(positionId,i)];if(prev!=null&&jsonEncode(bind!.rows[prev])!=jsonEncode(weights[i]))_fail('同一頂点に複数のウェイトが指定されています');}
      }
      List<List<double>> transformed(int i)=>[
        for(final delta in deltas!)_morphSub865(transform(_morphAdd865(vertices[i],delta[i])),transform(vertices[i]))
      ];
      if(deltas!=null){
        for(final i in used){final prev=shared[(positionId,i)];
          if(prev!=null&&!morph!._sameRow(morph.rows[prev],transformed(i)))_fail('同じ頂点に異なるシェイプキー変位があります');}
      }
      for(final i in pending){
        if(deltas!=null)morph!.rows.add(transformed(i));
        shared[(positionId,i)]=points.length;points.add(transform(vertices[i]));
        if(weights!=null)bind!.rows.add(weights[i]);
      }
      final uvId=attrs['TEXCOORD_0'];List<Offset>? uv;
      if(uvId!=null){final a=access(uvId,positions:true,uv:true);if(a.$4!=vertices.length)_fail('UV頂点数不一致');
        final component=a.$1['componentType'];double read(int at)=>component==5126?data.getFloat32(at,Endian.little):component==5123?data.getUint16(at,Endian.little)/65535:data.getUint8(at)/255;
        final size=component==5126?4:component==5123?2:1;
        uv=List.generate(a.$4,(i){final at=a.$2+i*a.$3,u=read(at),v=1-read(at+size);if(!u.isFinite||!v.isFinite||u.abs()>100||v.abs()>100)_fail('UV範囲不正');return Offset(u,v);});}
      final id=primitive['material']==null?-1:_int(primitive['material'],_list(root['materials']).length-1);
      materialIds.add(id);if(materialIds.length>16)_fail('材質は最大16個');
      for(var i=0;i<indices.length;i+=3){final order=flip?[indices[i],indices[i+2],indices[i+1]]:indices.sublist(i,i+3);faces.add(order.map((j)=>shared[(positionId,j)]!).toList());cornerUv.addAll(order.map((j)=>uv?[j]));faceMaterials.add(id);}
    }
    void walk(Object? id,List<double> Function(List<double>) parent,bool parentFlip,int depth){
      final index=_int(id,nodes.length-1);
      if(depth>16||!visited.add(index))_fail('階層の深さ・循環・複数親');
      final node=_map(nodes[index]);
      if(['skin','matrix',if(index!=morph?.node)'weights',if(sceneMeshNode==null)...['extensions','camera']].any(node.containsKey))_fail('TRS形状ノードのみ対応');
      final t=_vec(node['translation'],[0,0,0]),s=_vec(node['scale'],[1,1,1]),q=_vec(node['rotation'],[0,0,0,1]);
      final norm=math.sqrt(q.fold<double>(0,(sum,x)=>sum+x*x));
      if(s.any((x)=>x==0)||(norm-1).abs()>1e-4)_fail('TRS不正');
      final u=q.take(3).map((x)=>x/norm).toList(),w=q[3]/norm;
      List<double> transform(List<double> p){
        final v=List<double>.generate(3,(j)=>p[j]*s[j]),a=cross(u,v),b=cross(u,a);
        final local=List<double>.generate(3,(j)=>v[j]+2*(w*a[j]+b[j])+t[j]);
        if(local.any((x)=>!x.isFinite||x.abs()>1e24))_fail('階層変形範囲不正');
        return parent(local);
      }
      final flip=parentFlip!=s.where((x)=>x<0).length.isOdd;
      if(node.containsKey('mesh')&&(sceneMeshNode==null||sceneMeshNode==index)){
        final mesh=_at(meshes,node['mesh']);
        if(mesh.containsKey('extensions')||(morph==null&&mesh.containsKey('weights')))_fail('メッシュ拡張未対応');
        final primitives=_list(mesh['primitives']);if(primitives.isEmpty||primitives.length>32)_fail('プリミティブ上限');
        final shared=<(int,int),int>{};for(final primitive in primitives){appendPrimitive(_map(primitive),transform,flip,shared);}
      }
      if(node.containsKey('children')){for(final child in _list(node['children'])){walk(child,transform,flip,depth+1);}}
    }
    if(bind==null){for(final id in _list(scene['nodes'])){walk(id,(p)=>p,false,1);}}
    else{
      final mesh=_at(meshes,bind.meshIndex);
      if((morph==null&&mesh.containsKey('weights'))||mesh.containsKey('extensions'))_fail('非対応のスキン付きメッシュです');
      final geometry=<_SkinVertex864,int>{};
      for(final p in _list(mesh['primitives'])){appendPrimitive(_map(p),(v)=>v,false,geometry);}
    }
    if(points.isEmpty||faces.isEmpty)_fail('シーンに形状がありません');
    final lo=List<double>.generate(3,(i)=>points.map((v)=>v[i]).reduce(math.min)),hi=List<double>.generate(3,(i)=>points.map((v)=>v[i]).reduce(math.max));
    final radius=List<double>.generate(3,(i)=>(hi[i]-lo[i])/2).reduce(math.max);if(radius<=0||!radius.isFinite)_fail('形状の大きさ不正');
    final center=List<double>.generate(3,(i)=>lo[i]+(hi[i]-lo[i])/2);
    onSceneBounds?.call(center,radius);
    final v=points.map((p)=>List<double>.generate(3,(i)=>(p[i]-center[i])/radius)).toList();
    for(final id in materialIds){materials[id]=await readMaterial(id);}
    // Keep an untextured material in slot zero whenever present, otherwise a
    // textured default would incorrectly be inherited by untextured slots.
    final ids=materialIds.toList(),plain=ids.indexWhere((id)=>materials[id]!.texture==null);
    if(plain>0){final id=ids.removeAt(plain);ids.insert(0,id);}
    if(plain<0){ // All materials are textured: use the most-shared image as the default.
      final counts=<MeshTexture,int>{};for(final id in ids){final t=materials[id]!.texture!;counts[t]=(counts[t]??0)+1;}
      final best=ids.reduce((a,b)=>counts[materials[a]!.texture!]! >= counts[materials[b]!.texture!]! ? a : b);ids.remove(best);ids.insert(0,best);
    }
    // Prefer a slot without a normal map among equivalent base-color candidates.
    // AVSM inherits the default normal and color maps; neutral overrides prevent leakage.
    final preferred=ids.indexWhere((id)=>materials[id]!.normalMap==null&&identical(materials[id]!.texture,materials[ids.first]!.texture));
    if(preferred>0){final id=ids.removeAt(preferred);ids.insert(0,id);}
    final base=materials[ids.first]!;
    final neutral=MeshTexture.parse({'width':1,'height':1,'rgb_hex':'8080ff'});
    final white=MeshTexture.parse({'width':1,'height':1,'rgb_hex':'ffffff'});
    final slots=ids.skip(1).map((id){final m=materials[id]!,j=m.toJson();
      if(base.texture!=null){if(m.texture==null)j['texture']=white.toJson();else if(identical(m.texture,base.texture))j.remove('texture');}
      if(base.normalMap!=null&&m.normalMap==null){j['normal_map']=neutral.toJson();j['normal_strength']=0.0;}
      return MeshMaterial.parse(j);
    }).toList();
    for(var i=0;i<faces.length;i++){
      final wrap=wrapped[faceMaterials[i]];if(wrap==null)continue;
      for(final p in cornerUv.sublist(i*3,i*3+3)){if(p==null)_fail('画像材質にはTEXCOORD_0が必要');if(wrap.$1&&(p.dx<0||p.dx>1)||wrap.$2&&(p.dy<0||p.dy>1))_fail('繰り返しUVの範囲外は未対応');}
    }
    final doc=MeshDocument.initial().edit(rotation:[0,0,0],rgb:base.rgb).geometry(v,faces);
    final hasUv=cornerUv.any((p)=>p!=null);
    return MeshDocument.parse({...doc.toJson(),
      'render':base.apply(doc.renderSettings).toJson(),
      if(bind!=null)...bind.document(center,radius,onBoneChannels868),
      if(morph!=null)'shape_keys852':morph.document(radius),
      if(hasUv)'uv':cornerUv.map((p)=>[p?.dx??0.0,p?.dy??0.0]).toList(),
      if(base.texture!=null)'texture':base.texture!.toJson(),
      if(base.normalMap!=null)'normal_map':base.normalMap!.toJson(),
      if(base.normalStrength!=1)'normal_strength':base.normalStrength,
      if(base.ormMap!=null)'orm_map':base.ormMap!.toJson(),
      if(slots.isNotEmpty)'palette':{'slots':slots.map((m)=>m.toJson()).toList(),'faces':faceMaterials.map(ids.indexOf).toList()}});
  }
  /// glTF uses upper-left UVs; AVSM uses lower-left UVs and 128-centered normals.
  /// Re-encode the signed vector in the new tangent basis (bitangent reverses).
  static MeshTexture convertNormal(MeshTexture source,{required bool toAvs}){
    final hex=StringBuffer();
    for(var i=0;i<source.rgbHex.length;i+=2){
      final byte=int.parse(source.rgbHex.substring(i,i+2),radix:16),sign=(i~/2)%3==1?-1:1;
      final q=toAvs?byte*2/255-1:((byte-128)/127).clamp(-1.0,1.0).toDouble();
      final v=(toAvs?128+127*q*sign:(q*sign+1)*127.5).round().clamp(0,255).toInt();
      hex.write(v.toRadixString(16).padLeft(2,'0'));
    }
    return MeshTexture.parse({'width':source.width,'height':source.height,'rgb_hex':hex.toString()});
  }
  /// glTF AO uses mix(1,R,strength), while AVSM multiplies its scalar by R.
  /// Keep metallic and roughness factors separate; pack only texture channels.
  static MeshTexture combineOrm(MeshTexture? ao,MeshTexture? mr,double strength){
    if(ao==null&&mr==null||!strength.isFinite||strength<0||strength>1)_fail('ORM入力不正');
    final w=math.max(ao?.width??1,mr?.width??1),h=math.max(ao?.height??1,mr?.height??1),hex=StringBuffer();
    for(var y=0;y<h;y++){for(var x=0;x<w;x++){
      final uv=Offset((x+.5)/w,1-(y+.5)/h),a=ao?.sample(uv)[0]??255,b=mr?.sample(uv)??[255,255,255];
      for(final v in [(255+strength*(a-255)).round(),b[1],b[2]]){hex.write(v.toRadixString(16).padLeft(2,'0'));}
    }}return MeshTexture.parse({'width':w,'height':h,'rgb_hex':hex.toString()});
  }
  static MeshTexture _exportOrm(MeshTexture? source,double factor){
    if(source!=null&&factor==1)return source;
    final w=source?.width??1,h=source?.height??1,hex=StringBuffer();
    for(var y=0;y<h;y++){for(var x=0;x<w;x++){
      final q=source?.sample(Offset((x+.5)/w,1-(y+.5)/h))??[255,255,255];
      for(final v in [(q[0]*factor).round(),q[1],q[2]]){hex.write(v.toRadixString(16).padLeft(2,'0'));}
    }}return MeshTexture.parse({'width':w,'height':h,'rgb_hex':hex.toString()});
  }
  static int _srgbByte(double x)=>((x<=.0031308?12.92*x:1.055*math.pow(x,1/2.4)-.055)*255).round().clamp(0,255).toInt();
  static double _linear(int x){final c=x/255;return c<=.04045?c/12.92:math.pow((c+.055)/1.055,2.4).toDouble();}
  static int _crc(Uint8List bytes){var c=0xffffffff;for(final b in bytes){c^=b;for(var j=0;j<8;j++){c=(c>>>1)^((c&1)!=0?0xedb88320:0);}}return c^0xffffffff;}
  /// Lossless PNG RGB8, filter zero; no platform codec needed on export.
  static Uint8List png(MeshTexture t){
    final out=BytesBuilder(copy:false)..add([137,80,78,71,13,10,26,10]);
    void chunk(String type,List<int> payload){final tag=ascii.encode(type),body=Uint8List(4+payload.length)..setRange(0,4,tag)..setRange(4,4+payload.length,payload);final h=ByteData(4)..setUint32(0,payload.length);final c=ByteData(4)..setUint32(0,_crc(body));out.add(h.buffer.asUint8List());out.add(body);out.add(c.buffer.asUint8List());}
    final ih=ByteData(13)..setUint32(0,t.width)..setUint32(4,t.height)..setUint8(8,8)..setUint8(9,2);chunk('IHDR',ih.buffer.asUint8List());
    final scan=Uint8List(t.height*(1+t.width*3));int digit(int c)=>c<=57?c-48:c-87;
    for(var y=0;y<t.height;y++){for(var x=0;x<t.width*3;x++){final i=(y*t.width*3+x)*2;scan[y*(1+t.width*3)+1+x]=digit(t.rgbHex.codeUnitAt(i))*16+digit(t.rgbHex.codeUnitAt(i+1));}}
    chunk('IDAT',zlib.encode(scan));chunk('IEND',[]);return out.takeBytes();
  }
  // Quaternion product in glTF XYZW order; local skin Ry Rx Rz differs
  // from the AVSM object transform Rz Ry Rx. Keep the orders explicit.
  static List<double> _quaternion(List<double> angles,List<int> order){
    var q=<double>[0,0,0,1];
    for(final axis in order){final a=angles[axis]*math.pi/360,r=<double>[0,0,0,math.cos(a)];r[axis]=math.sin(a);
      final x=q[0],y=q[1],z=q[2],w=q[3],u=r[0],v=r[1],t=r[2],s=r[3];
      q=[w*u+x*s+y*t-z*v,w*v-x*t+y*s+z*u,w*t+x*v-y*u+z*s,w*s-x*u-y*v-z*t];
    }
    final n=math.sqrt(q.fold<double>(0,(sum,v)=>sum+v*v));return q.map((v)=>v/n).toList();
  }
  /// GLB or self-contained JSON glTF. Static geometry bakes object transform;
  /// skinned geometry keeps rest vertices and uses an armature parent TRS.
  static Uint8List encode(MeshDocument doc,{bool binary=true,MeshMotionGltf863? motion,MeshNlaBake870? nla870,MeshActionLibrary871? library871}){
    if(library871!=null&&(motion!=null||nla870!=null||!identical(library871.geometry,doc)))_fail('Action library requires its original geometry and a separate export mode');
    final skin=doc.skin,rig=doc.armature;
    final hasMotion=MeshMotionGltf863.available(doc)||nla870?.available==true;
    if(hasMotion&&motion==null&&library871==null)_fail('アニメーションには書き出し範囲とサンプルレートの明示が必要です');
    if(motion!=null&&!hasMotion)_fail('書き出せるアニメーションがありません');
    final shapes=doc.shapeKeys852;
    if(skin==null&&rig!=null)_fail('未バインド骨格はAVSMで保存するか、スキンをバインドしてください');
    if(doc.curveRecipe!=null)throw const FormatException('カーブ設定はAVSMのみ。先に通常メッシュに確定してください');
    if(!doc.weights.isEmpty)throw const FormatException('クリース・ベベルウェイトはAVSMのみ。外部出力前に属性を解除してください');
    if(doc.logicalFaces!=null)throw const FormatException('論理面グループの外部出力は未対応。AVSMで保存するか、自動復元に戻してください');
    if(doc.hasModifiers)throw const FormatException('モディファイアを形状に適用または解除してから外部出力してください');
    if(doc.hasShaderGraph)throw const FormatException('ノード情報の外部出力は未対応。AVSMで保存するか、材質値を保持したままグラフを解除してください');
    if(doc.hasOptics)throw const FormatException('透過・IOR・環境屈折の外部出力は未対応です。AVSMで保存してください');
    if(doc.environment!=null)_fail('HDR環境付きGLB/glTF出力は未対応です。AVSMで保存してください');
    final positions=<List<double>>[],uvs=<Offset>[],keyMap=<(int,double,double),int>{},sourceIds=<int>[];
    void addPosition(int id){sourceIds.add(id);positions.add(skin==null?doc.transform(doc.vertices[id]):List<double>.of(doc.vertices[id]));}
    final groups=<int,List<int>>{},usedSlots=<int>{};
    // Preserve original vertex order for plain geometry; UV seams need distinct glTF vertices.
    if(doc.uv==null){for(var id=0;id<doc.vertices.length;id++){addPosition(id);}}
    for(var i=0;i<doc.faces.length;i++){final slot=doc.slotAt(i);usedSlots.add(slot);final indices=groups.putIfAbsent(slot,()=>[]);
      for(var j=0;j<3;j++){final id=doc.faces[i][j],uv=doc.uv?[i*3+j];
        if(uv==null){indices.add(id);}else{final key=(id,uv.dx,uv.dy);indices.add(keyMap.putIfAbsent(key,(){addPosition(id);uvs.add(Offset(uv.dx,1-uv.dy));return positions.length-1;}));}}
    }
    final bin=BytesBuilder(copy:false),views=<Map<String,dynamic>>[],accessors=<Map<String,dynamic>>[],materials=<Map<String,dynamic>>[],images=<Map<String,dynamic>>[],textures=<Map<String,dynamic>>[],primitives=<Map<String,dynamic>>[];
    int view(Uint8List bytes,{int? target}){if(bin.length+bytes.length>maxBytes)_fail('glTF buffer exceeds 32 MiB');while(bin.length%4!=0){bin.addByte(0);}final offset=bin.length;bin.add(bytes);views.add({'buffer':0,'byteOffset':offset,'byteLength':bytes.length,if(target!=null)'target':target});return views.length-1;}
    int accessor(Uint8List bytes,int component,int count,String type,{int? target,List<double>? min,List<double>? max}){accessors.add({'bufferView':view(bytes,target:target),'componentType':component,'count':count,'type':type,if(min!=null)'min':min,if(max!=null)'max':max});return accessors.length-1;}
    final pos=ByteData(positions.length*12);
    for(var i=0;i<positions.length;i++){for(var j=0;j<3;j++){pos.setFloat32(i*12+j*4,positions[i][j],Endian.little);positions[i][j]=pos.getFloat32(i*12+j*4,Endian.little);}}
    final p=accessor(pos.buffer.asUint8List(),5126,positions.length,'VEC3',target:34962,min:List.generate(3,(j)=>positions.map((v)=>v[j]).reduce(math.min)),max:List.generate(3,(j)=>positions.map((v)=>v[j]).reduce(math.max)));
    int? uvAccessor;
    if(doc.uv!=null){final uv=ByteData(uvs.length*8);for(var i=0;i<uvs.length;i++){uv.setFloat32(i*8,uvs[i].dx,Endian.little);uv.setFloat32(i*8+4,uvs[i].dy,Endian.little);}uvAccessor=accessor(uv.buffer.asUint8List(),5126,uvs.length,'VEC2',target:34962);}
    final targetAccessors=<int>[];
    for(final shape in shapes){
      final bytes=ByteData(positions.length*12),lo=[double.infinity,double.infinity,double.infinity],
        hi=[double.negativeInfinity,double.negativeInfinity,double.negativeInfinity];
      for(var i=0;i<sourceIds.length;i++){
        final delta=shape.deltas[sourceIds[i]],d=skin==null?_morphSub865(doc.transform(delta),doc.transform([0,0,0])):delta;
        for(var j=0;j<3;j++){
          final at=i*12+j*4;bytes.setFloat32(at,d[j],Endian.little);
          final v=bytes.getFloat32(at,Endian.little);lo[j]=math.min(lo[j],v);hi[j]=math.max(hi[j],v);
        }
      }
      targetAccessors.add(accessor(bytes.buffer.asUint8List(),5126,positions.length,'VEC3',target:34962,min:lo,max:hi));
    }
    int? jointAccessor,weightAccessor;
    final nodes=<Map<String,dynamic>>[{'mesh':0}],sceneNodes=<int>[0],skins=<Map<String,dynamic>>[],animations=<Map<String,dynamic>>[];
    if(skin!=null&&rig!=null){
      // JOINTS_0 indexes skin.joints, not the stable AVSM joint ID or node ID.
      final ordinals={for(var i=0;i<rig.joints.length;i++)rig.joints[i].id:i};
      final jointBytes=ByteData(positions.length*8),weightBytes=ByteData(positions.length*16);
      for(var i=0;i<sourceIds.length;i++){
        final row=skin.rows[sourceIds[i]],sum=row.fold<double>(0,(a,w)=>a+w.$2);
        for(var k=0;k<row.length;k++){
          weightBytes.setFloat32(i*16+k*4,row[k].$2/sum,Endian.little);
          if(weightBytes.getFloat32(i*16+k*4,Endian.little)>0)jointBytes.setUint16(i*8+k*2,ordinals[row[k].$1]!,Endian.little);
        }
      }
      jointAccessor=accessor(jointBytes.buffer.asUint8List(),5123,positions.length,'VEC4',target:34962);
      weightAccessor=accessor(weightBytes.buffer.asUint8List(),5126,positions.length,'VEC4',target:34962);
      final inverse=ByteData(rig.joints.length*64);
      for(var i=0;i<rig.joints.length;i++){
        final j=rig.joints[i],p=rig.world[j.id]!;
        // Rest joints have translation only; MAT4 is column-major.
        final matrix=<double>[1,0,0,0,0,1,0,0,0,0,1,0,-p[0],-p[1],-p[2],1];
        for(var k=0;k<16;k++){inverse.setFloat32(i*64+k*4,matrix[k],Endian.little);}
      }
      final inverseAccessor=accessor(inverse.buffer.asUint8List(),5126,rig.joints.length,'MAT4');
      int nodeId(int id)=>ordinals[id]!+2;
      nodes[0]['skin']=0;
      // glTF ignores skinned mesh node transforms. Put object TRS on the
      // common ancestor of the joints instead, with the mesh node identity.
      nodes.add({'name':'AVS Armature','rotation':_quaternion(doc.rotation,[2,1,0]),'scale':doc.scale,'children':[for(final j in rig.joints)if(j.parent==null)nodeId(j.id)]});
      sceneNodes.add(1);
      final (firstPose,firstTrs)=motion==null?(skin.pose,skin.trs858):nla870?.pose(motion.startUs)??skin.samplePose863(motion.startUs);
      for(final j in rig.joints){
        final children=[for(final child in rig.joints)if(child.parent==j.id)nodeId(child.id)];
        final t=firstTrs[j.id]??const BoneTrs858();
        nodes.add({'name':j.name,'translation':List.generate(3,(i)=>j.local[i]+t.location[i]),'rotation':_quaternion(firstPose[j.id]??MeshSkin.zero,[1,0,2]),if(t.scale.any((v)=>v!=1))'scale':t.scale,if(children.isNotEmpty)'children':children});
      }
      skins.add({'name':'AVS Skin','skeleton':1,'joints':[for(final j in rig.joints)nodeId(j.id)],'inverseBindMatrices':inverseAccessor});

    }
    if(motion!=null)animations.add(motion._build(doc,(id)=>rig!.joints.indexWhere((j)=>j.id==id)+2,
      (b,count,type,{min,max})=>accessor(b,5126,count,type,min:min,max:max),nla870:nla870));
    if(library871!=null){
      for(final (take,settings) in library871._takes){
        animations.add(settings._build(take,(id)=>rig!.joints.indexWhere((j)=>j.id==id)+2,
          (b,count,type,{min,max})=>accessor(b,5126,count,type,min:min,max:max),complete871:true));
      }
    }
    final textureIds=<(int,int,String),int>{};var unlit=false;
    int imageId(MeshTexture texture)=>textureIds.putIfAbsent((texture.width,texture.height,texture.rgbHex),(){images.add({'bufferView':view(png(texture)),'mimeType':'image/png'});textures.add({'sampler':0,'source':images.length-1});return textures.length-1;});
    for(final slot in usedSlots){final r=doc.renderSettings,m=slot==0?MeshMaterial(doc.rgb,specular:r.specular,roughness:r.roughness,emission:r.emission,unlit:r.unlit,pbr:r.pbr,metallic:r.metallic,occlusion:r.occlusion):doc.slots[slot-1];
      final texture=doc.ownTexture(slot)??doc.texture;
      final normal=doc.ownNormal(slot)??doc.normalMap,normalStrength=doc.ownNormal(slot)!=null?doc.ownNormalStrength(slot):doc.normalStrength;
      final orm=doc.ownOrm(slot);
      if(doc.uv==null&&(texture!=null||normal!=null||orm!=null||m.pbr&&!m.unlit&&m.occlusion!=1))_fail('画像材質にはUVが必要です');
      final textureId=texture==null?null:imageId(texture);
      final normalId=normal==null?null:imageId(convertNormal(normal,toAvs:false));
      final ormId=orm==null&&(!m.pbr||m.unlit||m.occlusion==1)?null:imageId(_exportOrm(orm,m.occlusion));
      final rgb=m.rgb.map(_linear).toList();unlit=unlit||m.unlit;
      materials.add({'name':'AVS Material $slot','doubleSided':true,'alphaMode':'OPAQUE','pbrMetallicRoughness':{'baseColorFactor':[...rgb,1.0],'metallicFactor':m.pbr?m.metallic:0.0,'roughnessFactor':m.roughness,if(textureId!=null)'baseColorTexture':{'index':textureId},if(ormId!=null)'metallicRoughnessTexture':{'index':ormId}},if(normalId!=null)'normalTexture':{'index':normalId,'scale':normalStrength},if(ormId!=null)'occlusionTexture':{'index':ormId,'strength':1.0},if(m.emission>0)'emissiveFactor':rgb.map((c)=>c*m.emission).toList(),if(m.unlit)'extensions':{'KHR_materials_unlit':{}}});
      final indices=groups[slot]!,ix=ByteData(indices.length*2);for(var i=0;i<indices.length;i++){ix.setUint16(i*2,indices[i],Endian.little);}
      final index=accessor(ix.buffer.asUint8List(),5123,indices.length,'SCALAR',target:34963);
      primitives.add({'attributes':{'POSITION':p,if(uvAccessor!=null)'TEXCOORD_0':uvAccessor,if(jointAccessor!=null)'JOINTS_0':jointAccessor,if(weightAccessor!=null)'WEIGHTS_0':weightAccessor},'indices':index,'material':materials.length-1,'mode':4,if(targetAccessors.isNotEmpty)'targets':[for(final a in targetAccessors){'POSITION':a}]});
    }
    final payload=bin.takeBytes();
    final root={'asset':{'version':'2.0','generator':'AVS Next'},'scene':0,'scenes':[{'nodes':sceneNodes}],'nodes':nodes,if(skins.isNotEmpty)'skins':skins,if(animations.isNotEmpty)'animations':animations,'meshes':[{'primitives':primitives,if(shapes.isNotEmpty)...{'weights':[for(final k in shapes)k.muted?0.0:motion==null?k.value:nla870?.shape(k,motion.startUs)??k.valueAt853(motion.startUs)],'extras':{'targetNames':shapes.map((k)=>k.name).toList()}}}],'buffers':[{'byteLength':payload.length,if(!binary)'uri':'data:application/octet-stream;base64,${base64Encode(payload)}'}],'bufferViews':views,'accessors':accessors,'materials':materials,if(unlit)'extensionsUsed':['KHR_materials_unlit'],if(textures.isNotEmpty)...{'images':images,'textures':textures,'samplers':[{'magFilter':9728,'minFilter':9728,'wrapS':33071,'wrapT':33071}]}};
    final json=utf8.encode(jsonEncode(root));if(!binary){if(json.length>maxBytes)_fail('glTF容量上限');return Uint8List.fromList(json);}
    final jsonLen=(json.length+3)&~3,binLen=(payload.length+3)&~3;
    if(28+jsonLen+binLen>maxBytes)_fail('GLB容量上限');
    final out=Uint8List(28+jsonLen+binLen),h=ByteData.sublistView(out);
    h.setUint32(0,_magic,Endian.little);h.setUint32(4,2,Endian.little);h.setUint32(8,out.length,Endian.little);
    h.setUint32(12,jsonLen,Endian.little);h.setUint32(16,_json,Endian.little);out.fillRange(20,20+jsonLen,32);out.setRange(20,20+json.length,json);
    final start=20+jsonLen;h.setUint32(start,binLen,Endian.little);h.setUint32(start+4,_bin,Endian.little);out.setRange(start+8,start+8+payload.length,payload);return out;
  }
}
