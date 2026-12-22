import 'puppet_path614.dart';
import 'puppet_path_nested671.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:math' as math;
import 'core.dart';
import 'inp2_codec733.dart';

/// INP1 and INP2 document framing. INP1 tail bytes remain verbatim; INP2
/// typed blobs, textures and vendor sections are preserved through edits.
class PuppetPart {
  PuppetPart(this.index,this.parent,this.depth,this.raw,this.matrix,this.opacity,this.z);
  final int index,depth; final int? parent; final Json raw;
  final List<double> matrix; final double opacity,z;
  String get name=>raw['name']?.toString()??'Part $index';
  int get textureIndex {final t=raw['textures'];return t is List&&t.isNotEmpty&&t.first is int?t.first as int:-1;}
  bool get visible=>raw['enabled']!=false&&raw['avs_visible']!=false;
  Json? get mesh=>raw['mesh'] is Json?raw['mesh'] as Json:null;
  List<double> get vertices=>mesh==null?[]:puppetNumbers(mesh!['verts']);
  List<int> get indices=>mesh==null?[]:puppetNumbers(mesh!['indices']).map((v)=>v.toInt()).toList();
  List<double> get worldVertices{final a=vertices,m=matrix;return [for(var i=0;i<a.length;i+=2)...[m[0]*a[i]+m[2]*a[i+1]+m[4],m[1]*a[i]+m[3]*a[i+1]+m[5]]];}
}
/// Known leaf physics driver has no mesh/vertex-index references. Unknown
/// extensions or child nodes still keep topology edits protected.
bool puppetPlainPhysics637(PuppetPart p)=>p.raw['type']=='SimplePhysics'&&p.mesh==null&&(p.raw['children']==null||p.raw['children'] is List&&(p.raw['children'] as List).isEmpty)&&p.raw.keys.every(const {'uuid','name','type','enabled','zsort','transform','lockToRoot','children','param','model_type','map_mode','gravity','length','frequency','angle_damping','length_damping','output_scale','local_only','opacity','avs_visible'}.contains);
bool puppetNormalBlend614(Json raw){final v=raw['avs_blend']??raw['blend_mode'];return v==null||v==0||(v is String&&v.toLowerCase()=='normal');}
List<double> puppetNumbers(dynamic raw){if(raw is! List||raw.length>60000)throw const FormatException('メッシュ配列不正');final out=<double>[];void add(dynamic n){if(n is! num||!n.isFinite||n.abs()>1e9)throw const FormatException('座標不正');out.add(n.toDouble());}for(final n in raw){if(n is List){if(n.length!=2)throw const FormatException('座標ペア不正');for(final v in n){add(v);}}else{add(n);}}return out;}
List<double> _compose(List<double> a,List<double> b)=>[a[0]*b[0]+a[2]*b[1],a[1]*b[0]+a[3]*b[1],a[0]*b[2]+a[2]*b[3],a[1]*b[2]+a[3]*b[3],a[0]*b[4]+a[2]*b[5]+a[4],a[1]*b[4]+a[3]*b[5]+a[5]];
double _number(dynamic v,double fallback){if(v==null)return fallback;if(v is! num||!v.isFinite||v.abs()>1e9)throw const FormatException('数値不正');return v.toDouble();}
List<double> _local(dynamic raw){if(raw==null)return [1,0,0,1,0,0];if(raw is! Map)throw const FormatException('変形不正');double at(String key,int i,double fallback){final v=raw[key];if(v==null)return fallback;if(v is! List||v.length<=i)throw const FormatException('変形成分不正');return _number(v[i],fallback);}final r=at('rot',2,0),sx=at('scale',0,1),sy=at('scale',1,1);return [math.cos(r)*sx,math.sin(r)*sx,-math.sin(r)*sy,math.cos(r)*sy,at('trans',0,0),at('trans',1,0)];}
class PuppetDocument {
  PuppetDocument._(this.root,this.tail,this.textures,this.textureFormats,{this.formatVersion=1,this.inp2BigEndian=false,Map<String,Uint8List>? vendorExtensions})
      : _vendorExtensions=Map.unmodifiable({for(final e in (vendorExtensions??const <String,Uint8List>{}).entries)e.key:Uint8List.fromList(e.value)}){_inspect();}
  final Json root; final Uint8List tail; final List<Uint8List> textures; final List<int> textureFormats;
  final int formatVersion;
  final bool inp2BigEndian;
  final Map<String,Uint8List> _vendorExtensions;
  int get textureCount=>textures.length;
  /// Extensions are opaque for editing; expose read-only views for runtimes.
  Map<String,Uint8List> get extensions {
    if(formatVersion==2)return _vendorExtensions;
    final data=ByteData.sublistView(tail);var pos=12;
    for(final texture in textures){pos+=5+texture.length;}
    if(pos==tail.length)return const {};
    pos+=8;final count=data.getUint32(pos);pos+=4;final out=<String,Uint8List>{};
    for(var i=0;i<count;i++){final n=data.getUint32(pos);pos+=4;final name=utf8.decode(Uint8List.sublistView(tail,pos,pos+n));pos+=n;final size=data.getUint32(pos);pos+=4;out[name]=Uint8List.sublistView(tail,pos,pos+size);pos+=size;}
    return Map.unmodifiable(out);
  }

  /// Replace only the nijiexpose tracking extension, retaining the exact
  /// texture section and every unrelated extension payload in original order.
  PuppetDocument replaceTrackingExtension680(String name,Uint8List bytes){
    if(name!='com.inochi2d.inochi-session.bindings'||bytes.length>4*1024*1024)throw const FormatException('Tracking extension invalid');
    final ext=<String,Uint8List>{...extensions,name:Uint8List.fromList(bytes)};
    if(ext.length>4096)throw const FormatException('Extension count limit');
    if(formatVersion==2){return PuppetDocument._(Inp2Codec733.deepCopy(root) as Json,tail,textures,textureFormats,formatVersion:2,inp2BigEndian:inp2BigEndian,vendorExtensions:ext);}
    var pos=12;for(final texture in textures){pos+=5+texture.length;}
    Uint8List word(int n)=>(ByteData(4)..setUint32(0,n)).buffer.asUint8List();
    final b=BytesBuilder(copy:false)..add(Uint8List.sublistView(tail,0,pos))..add(ascii.encode('EXT_SECT'))..add(word(ext.length));
    for(final e in ext.entries){final key=utf8.encode(e.key);b..add(word(key.length))..add(key)..add(word(e.value.length))..add(e.value);}
    return PuppetDocument.parse(PuppetDocument._(root,b.takeBytes(),textures,textureFormats).encode());
  }

  final parts=<PuppetPart>[];
  List<Json> get parameters=>((root['param'] as List?)??[]).cast<Json>();
  static const maxBytes=256*1024*1024;
  static PuppetDocument parse(Uint8List bytes){
    if(bytes.length>maxBytes||bytes.length<12)throw const FormatException('INPサイズ不正');
    final data=ByteData.sublistView(bytes);var pos=0;
    Uint8List take(int n){if(n<0||n>bytes.length-pos)throw const FormatException('INPデータ不足');final v=Uint8List.sublistView(bytes,pos,pos+n);pos+=n;return v;}
    int word(int max){final start=pos;take(4);final n=data.getUint32(start);if(n>max)throw const FormatException('INP上限超過');return n;}
    String tag()=>ascii.decode(take(8));final magic=tag();
    if(magic=='TRNSRTS2'){final decoded=Inp2Codec733.decode(bytes);return PuppetDocument._(decoded.root,Uint8List(0),decoded.textures,decoded.textureFormats,formatVersion:2,inp2BigEndian:decoded.bigEndian,vendorExtensions:decoded.extensions);}
    if(magic!='TRNSRTS\u0000')throw const FormatException('INP1署名不正');
    final root=jsonDecode(utf8.decode(take(word(32*1024*1024))));if(root is! Json)throw const FormatException('モデルルート不正');final tailStart=pos;
    if(tag()!='TEX_SECT')throw const FormatException('テクスチャ区画なし');final count=word(4096),textures=<Uint8List>[],formats=<int>[];for(var i=0;i<count;i++){final n=word(128*1024*1024);formats.add(take(1).first);textures.add(take(n));}
    if(pos<bytes.length){if(tag()!='EXT_SECT')throw const FormatException('不明な区画');final count=word(4096),names=<String>{};for(var i=0;i<count;i++){if(!names.add(utf8.decode(take(word(65536)))))throw const FormatException('拡張名重複');take(word(128*1024*1024));}}
    if(pos!=bytes.length)throw const FormatException('余分なINPデータ');return PuppetDocument._(root,Uint8List.sublistView(bytes,tailStart),List.unmodifiable(textures),List.unmodifiable(formats));
  }
  void _inspect(){var triangles=0;void walk(dynamic raw,int? parent,int depth,List<double> matrix,double opacity,double z){if(raw is! Json||depth>128||parts.length>=4096)throw const FormatException('モデル階層不正');final m=_compose(matrix,_local(raw['transform']));final o=opacity*_number(raw['opacity'],1).clamp(0,1).toDouble()*(raw['enabled']==false||raw['avs_visible']==false?0:1),zz=z+_number(raw['zsort'],0);final p=PuppetPart(parts.length,parent,depth,raw,m,o,zz);parts.add(p);if(p.mesh!=null){final xy=p.vertices,uv=raw['type']=='Mask'&&(p.mesh!['uvs']==null||(p.mesh!['uvs'] is List&&(p.mesh!['uvs'] as List).isEmpty))?<double>[]:puppetNumbers(p.mesh!['uvs']),idx=puppetNumbers(p.mesh!['indices']);if(xy.length<6||xy.length%2!=0||(uv.length!=xy.length&&!(raw['type']=='Mask'&&uv.isEmpty))||idx.length%3!=0||idx.any((n)=>n<0||n>=xy.length~/2||n!=n.truncateToDouble())||p.worldVertices.any((n)=>!n.isFinite||n.abs()>1e9))throw const FormatException('メッシュ構造不正');triangles+=idx.length~/3;if(triangles>10000)throw const FormatException('三角形上限');}final children=raw['children']??[];if(children is! List)throw const FormatException('子ノード不正');for(final child in children){walk(child,p.index,depth+1,m,o,zz);}}
    walk(root['nodes'],null,0,[1,0,0,1,0,0],1,0);if(parameters.length>2000)throw const FormatException('パラメータ上限');for(final p in parameters){if(p['name']!=null&&p['name'] is! String)throw const FormatException('パラメータ名不正');}
  }
  Uint8List encode(){if(formatVersion==2)return Inp2Codec733.encode(root,textures,textureFormats,_vendorExtensions,bigEndian:inp2BigEndian);final json=utf8.encode(jsonEncode(root));if(json.length>32*1024*1024||json.length+12+tail.length>maxBytes)throw const FormatException('保存上限');final header=ByteData(4)..setUint32(0,json.length);return (BytesBuilder(copy:false)..add(ascii.encode('TRNSRTS\u0000'))..add(header.buffer.asUint8List())..add(json)..add(tail)).takeBytes();}
  PuppetDocument changed(int index,void Function(Json) edit){final copy=PuppetDocument._(Inp2Codec733.deepCopy(root) as Json,tail,textures,textureFormats,formatVersion:formatVersion,inp2BigEndian:inp2BigEndian,vendorExtensions:_vendorExtensions);edit(copy.parts[index].raw);final bytes=copy.encode();return PuppetDocument.parse(bytes);}
  PuppetDocument editRoot(void Function(Json) edit){final copy=Inp2Codec733.deepCopy(root) as Json;edit(copy);return PuppetDocument._(copy,tail,textures,textureFormats,formatVersion:formatVersion,inp2BigEndian:inp2BigEndian,vendorExtensions:_vendorExtensions);}
  PuppetDocument addNode(int parent,String name){
    final id=_nextResourceUuid608();
    return changed(parent,(raw){final children=raw['children'];final list=children is List?List.of(children):<dynamic>[];list.add({'uuid':id,'name':name,'type':'Node','enabled':true,'zsort':0.0,'transform':{'trans':[0.0,0.0,0.0],'rot':[0.0,0.0,0.0],'scale':[1.0,1.0]},'lockToRoot':false});raw['children']=list;});
  }
  /// Wrap one unrigged leaf Part in an identity GridDeformer. The new
  /// lattice uses parent-local coordinates; the existing Part TRS is unchanged.
  bool canWrapGrid613(int index){
    if(index<=0||index>=parts.length||extensions.isNotEmpty)return false;
    final p=parts[index];if(p.raw['type']!='Part'||p.mesh==null||p.parent==null||parts.any((n)=>n.parent==index))return false;
    // Independent sibling cages can coexist. The new wrapper is identity,
    // but the selected leaf and its ancestor chain must not be rigged.
    if(parts.any((n)=>(!const {'Node','Part','GridDeformer','PathDeformer'}.contains(n.raw['type'])&&!puppetPlainPhysics637(n))||n.raw['lockToRoot']==true||n.raw.keys.any((k)=>k.toLowerCase().contains('weld')||(k.toLowerCase().contains('depth')&&!(k=='depths'&&const {'GridDeformer','PathDeformer'}.contains(n.raw['type']))))))return false;
    final ids=parts.map((n)=>n.raw['uuid']).toList();if(ids.any((id)=>id is! int)||ids.toSet().length!=ids.length)return false;
    final protected=<dynamic>{p.raw['uuid']};var parent=p.parent;
    while(parent!=null){final a=parts[parent];if(a.raw['type']!='Node')return false;protected.add(a.raw['uuid']);parent=a.parent;}
    for(final param in parameters){final bs=param['bindings'];if(bs==null)continue;if(bs is! List)return false;for(final b in bs){if(b is! Map||!ids.contains(b['node'])||protected.contains(b['node']))return false;}}

    if(root['automation'] is List&&(root['automation'] as List).isNotEmpty||root['animations'] is List&&(root['animations'] as List).isNotEmpty)return false;
    return true;
  }
  PuppetDocument wrapGrid613(int index,int divisions){
    if(!canWrapGrid613(index)||divisions<1||divisions>16)throw const FormatException('未リグの単一PartのみGrid作成対応');
    final p=parts[index],xy=p.vertices,m=_local(p.raw['transform']);
    final xs=<double>[],ys=<double>[];
    for(var i=0;i<xy.length;i+=2){xs.add(m[0]*xy[i]+m[2]*xy[i+1]+m[4]);ys.add(m[1]*xy[i]+m[3]*xy[i+1]+m[5]);}
    List<double> axis(List<double> values){final lo=values.reduce(math.min),hi=values.reduce(math.max);if(hi-lo<divisions*1e-4)throw const FormatException('Grid範囲が小さすぎます');return List.generate(divisions+1,(i)=>lo+(hi-lo)*i/divisions);}
    final ax=axis(xs),ay=axis(ys),uuid=_nextResourceUuid608(),parent=p.parent!;
    final childIndex=parts.where((n)=>n.parent==parent).toList().indexWhere((n)=>n.index==index);
    return editRoot((r){var i=0;void walk(Json node){if(i++==parent){final children=node['children'] as List;final child=children[childIndex];children[childIndex]={'uuid':uuid,'name':'GridDeformer','type':'GridDeformer','enabled':true,'zsort':0.0,'transform':{'trans':[0.0,0.0,0.0],'rot':[0.0,0.0,0.0],'scale':[1.0,1.0]},'lockToRoot':false,'grid_axis_x':ax,'grid_axis_y':ay,'formation':0,'dynamic':false,'children':[child]};return;}for(final c in node['children'] as List? ?? []){walk(c as Json);}}walk(r['nodes'] as Json);});
  }
  /// Native INP1 PathDeformer around a single unrigged leaf Part. Control
  /// points are in the new identity parent's local frame, not world space.
  PuppetDocument wrapPath616(int index,int count,{bool spline=true,List<double>? localPoints636}){
    if(!canWrapGrid613(index)||count<2||count>8)throw const FormatException('未リグの単一PartのみPath作成対応');
    final p=parts[index],xy=p.vertices,m=_local(p.raw['transform']),xs=<double>[],ys=<double>[];
    for(var i=0;i<xy.length;i+=2){xs.add(m[0]*xy[i]+m[2]*xy[i+1]+m[4]);ys.add(m[1]*xy[i]+m[3]*xy[i+1]+m[5]);}
    final x0=xs.reduce(math.min),x1=xs.reduce(math.max),y0=ys.reduce(math.min),y1=ys.reduce(math.max),vertical=y1-y0>=x1-x0;
    if(math.max(x1-x0,y1-y0)<1e-4)throw const FormatException('Path範囲が小さすぎます');
    if(localPoints636!=null&&(localPoints636.length!=count*2||localPoints636.any((v)=>!v.isFinite||v.abs()>1e9)))throw const FormatException('Skeleton Path座標不正');
    final pts=localPoints636!=null?<double>[for(var i=0;i<localPoints636.length;i+=2)...[m[0]*localPoints636[i]+m[2]*localPoints636[i+1]+m[4],m[1]*localPoints636[i]+m[3]*localPoints636[i+1]+m[5]]]:<double>[for(var i=0;i<count;i++)...[vertical?(x0+x1)/2:x0+(x1-x0)*i/(count-1),vertical?y0+(y1-y0)*i/(count-1):(y0+y1)/2]];
    if(pts.any((v)=>!v.isFinite||v.abs()>1e9)||List.generate(count-1,(i)=>i).any((i)=>(pts[2*i]-pts[2*i+2]).abs()+(pts[2*i+1]-pts[2*i+3]).abs()<1e-6))throw const FormatException('Path制御点が重複しています');
    final uuid=_nextResourceUuid608(),parent=p.parent!,childIndex=parts.where((n)=>n.parent==parent).toList().indexWhere((n)=>n.index==index);
    return editRoot((r){var i=0;void walk(Json node){if(i++==parent){final children=node['children'] as List;final child=children[childIndex];children[childIndex]={'uuid':uuid,'name':'PathDeformer','type':'PathDeformer','enabled':true,'zsort':0.0,'transform':{'trans':[0.0,0.0,0.0],'rot':[0.0,0.0,0.0],'scale':[1.0,1.0]},'lockToRoot':false,'vertices':pts,'curve_type':spline?1:0,'physics_only':false,'dynamic_deformation':false,'children':[child]};return;}for(final c in node['children'] as List? ?? []){walk(c as Json);}}walk(r['nodes'] as Json);});
  }
  bool canWrapOuterPath671(int index){
    try{
      if(index<=0||index>=parts.length||extensions.isNotEmpty||(!PuppetPathNested671.scope(this,index,requireNested:false)&&!PuppetPathNested671.mixedScope708(this,index))||PuppetPathNested671.root(this,index)!=index)return false;
      final p=parts[index];if(p.parent==null||parts[p.parent!].raw['type']!='Node')return false;
      final ids=parts.map((n)=>n.raw['uuid']).toList();if(ids.any((id)=>id is! int)||ids.toSet().length!=ids.length)return false;
      if(['automation','animations'].any((k)=>root[k]!=null&&(root[k] is! List||(root[k] as List).isNotEmpty)))return false;
      for(final param in parameters){final bs=param['bindings'];if(bs!=null&&(bs is! List||bs.any((b)=>b is! Map||!ids.contains(b['node']))))return false;}
      return true;
    }catch(_){return false;}
  }
  /// New identity parent, preserving child UUIDs and existing bindings.
  PuppetDocument wrapOuterPath671(int index){
    if(!canWrapOuterPath671(index))throw const FormatException('外側Path作成未対応');
    final p=parts[index],spec=PuppetPath614.read(p),m=_local(p.raw['transform']),parent=p.parent!,uuid=_nextResourceUuid608();
    final pts=<double>[for(final q in spec.points)...[m[0]*q.dx+m[2]*q.dy+m[4],m[1]*q.dx+m[3]*q.dy+m[5]]];
    if(pts.any((v)=>!v.isFinite||v.abs()>1e9))throw const FormatException('外側Path座標不正');
    final childIndex=parts.where((n)=>n.parent==parent).toList().indexWhere((n)=>n.index==index);
    final next=editRoot((r){var i=0;void walk(Json node){if(i++==parent){final children=node['children'] as List;final child=children[childIndex];children[childIndex]={'uuid':uuid,'name':'PathDeformer','type':'PathDeformer','enabled':true,'zsort':0.0,'transform':{'trans':[0.0,0.0,0.0],'rot':[0.0,0.0,0.0],'scale':[1.0,1.0]},'lockToRoot':false,'vertices':pts,'curve_type':spec.spline?1:0,'physics_only':false,'dynamic_deformation':false,'children':[child]};return;}for(final c in node['children'] as List? ?? []){walk(c as Json);}}walk(r['nodes'] as Json);});
    final outer=next.parts.firstWhere((n)=>n.raw['uuid']==uuid);
    if(!PuppetPathNested671.scope(next,outer.index)&&!PuppetPathNested671.mixedScope708(next,outer.index))throw const FormatException('多重Path構造・容量未対応');
    return next;
  }
  bool canChangePathCurve616(int index){
    if(index<0||index>=parts.length||extensions.isNotEmpty)return false;
    final p=parts[index],raw=p.raw,id=raw['uuid'];
    if(raw['type']!='PathDeformer'||raw['dynamic_deformation']==true||raw['physics_only']==true||raw['physics']!=null||raw.keys.any((k)=>k.toLowerCase().contains('depth')||k.toLowerCase().contains('weld')))return false;
    if(parameters.any((p)=>p['bindings'] is List&&(p['bindings'] as List).any((b)=>b is Map&&b['node']==id)))return false;
    return true;
  }
  PuppetDocument changePathCurve616(int index,bool spline){
    if(!canChangePathCurve616(index))throw const FormatException('既存リグの曲線種別変更は未対応');
    return changed(index,(r){r['curve_type']=spline?1:0;if(r.containsKey('curveType'))r['curveType']=spline?1:0;});
  }
  int _nextResourceUuid608(){final used=<dynamic>{for(final p in parts)p.raw['uuid']};void scan(dynamic raw){if(raw is Map){if(raw.containsKey('uuid'))used.add(raw['uuid']);if(raw.containsKey('groupUUID'))used.add(raw['groupUUID']);for(final v in raw.values){scan(v);}}else if(raw is List){for(final v in raw){scan(v);}}}scan(root['param']);scan(root['groups']);var uuid=1;while(used.contains(uuid)){uuid++;}return uuid;}
  /// Same signed/unsigned 1D/2D presets as nijigenerate's parameter menu.
  PuppetDocument addParameter608({required bool xy,required bool signed}){
    final uuid=_nextResourceUuid608();
    final points=signed?<double>[0,.5,1]:<double>[0,1];final lo=signed?-1.0:0.0;
    return editRoot((root){final params=List<dynamic>.of(root['param'] as List? ?? []);params.add({'uuid':uuid,'name':'Param #${params.length}','is_vec2':xy,'min':[lo,xy?lo:0.0],'max':[1.0,1.0],'defaults':[0.0,0.0],'axis_points':[points,xy?List<double>.of(points):<double>[0]],'bindings':[]});root['param']=params;});
  }
  static PuppetDocument empty(String name){
    final root=<String,dynamic>{'meta':{'name':name,'version':'v0.8.6','rigger':'','artist':'','rights':null,'copyright':'','licenseURL':'','contact':'','reference':'','thumbnailId':4294967295,'preservePixels':false},'physics':{'pixelsPerMeter':1000.0,'gravity':9.8},'nodes':{'uuid':1,'name':'Root','type':'Node','enabled':true,'zsort':0.0,'transform':{'trans':[0.0,0.0,0.0],'rot':[0.0,0.0,0.0],'scale':[1.0,1.0]},'lockToRoot':false,'children':[]},'param':null,'automation':null,'animations':null,'groups':[]};
    return PuppetDocument._(root,Uint8List.fromList([...ascii.encode('TEX_SECT'),0,0,0,0]),const [],const []);
  }
  PuppetDocument appendImage(int parent,String name,Uint8List png,int width,int height){
    if(width<1||height<1||width>4096||height>4096||textures.length>=4096||png.length>128*1024*1024)throw const FormatException('画像サイズ上限');
    final doc=addNode(parent,name);final part=doc.parts.lastWhere((p)=>p.parent==parent);final textureIndex=textures.length;final x=width/2,y=height/2;
    final model=doc.changed(part.index,(raw){raw.addAll({'type':'Part','mesh':{'verts':[-x,-y,-x,y,x,-y,x,y],'uvs':[0.0,0.0,0.0,1.0,1.0,0.0,1.0,1.0],'indices':[0,1,2,2,1,3],'origin':[0.0,0.0]},'textures':[textureIndex,4294967295,4294967295],'blend_mode':'Normal','tint':[1.0,1.0,1.0],'screenTint':[0.0,0.0,0.0],'emissionStrength':1.0,'mask_threshold':0.5,'opacity':1.0});});
    if(formatVersion==2){return PuppetDocument._(model.root,tail,[...textures,Uint8List.fromList(png)],[...textureFormats,0],formatVersion:2,inp2BigEndian:inp2BigEndian,vendorExtensions:_vendorExtensions);}
    final prefix=12+textures.fold<int>(0,(n,t)=>n+5+t.length);final count=ByteData(4)..setUint32(0,textureIndex+1);final length=ByteData(4)..setUint32(0,png.length);
    final newTail=(BytesBuilder(copy:false)..add(ascii.encode('TEX_SECT'))..add(count.buffer.asUint8List())..add(Uint8List.sublistView(tail,12,prefix))..add(length.buffer.asUint8List())..addByte(0)..add(png)..add(Uint8List.sublistView(tail,prefix))).takeBytes();
    return PuppetDocument.parse(PuppetDocument._(model.root,newTail,[...textures,png],[...textureFormats,0]).encode());
  }
  bool canSubdivide(int i){final p=parts[i],id=p.raw['uuid'];if(id==null||p.mesh==null||p.indices.length>7500||parts.any((n)=>n.raw.keys.any((k)=>k.toLowerCase().contains('weld'))))return false;for(final param in parameters){final bindings=param['bindings'];if(bindings is List&&bindings.any((b)=>b is Map&&b['node']==id&&b['param_name']=='deform'))return false;}return true;}
  PuppetDocument subdivide(int i){if(!canSubdivide(i))throw const FormatException('変形キー付きまたは上限超過のメッシュ');return changed(i,(raw){final mesh=raw['mesh'] as Json,xy=puppetNumbers(mesh['verts']),uv=puppetNumbers(mesh['uvs']),idx=puppetNumbers(mesh['indices']).map((v)=>v.toInt()).toList(),out=<int>[],edges=<(int,int),int>{};int mid(int a,int b)=>edges.putIfAbsent((math.min(a,b),math.max(a,b)),(){final n=xy.length~/2;for(var k=0;k<2;k++){xy.add((xy[a*2+k]+xy[b*2+k])/2);uv.add((uv[a*2+k]+uv[b*2+k])/2);}return n;});for(var k=0;k<idx.length;k+=3){final a=idx[k],b=idx[k+1],c=idx[k+2],ab=mid(a,b),bc=mid(b,c),ca=mid(c,a);out.addAll([a,ab,ca,ab,b,bc,ca,bc,c,ab,bc,ca]);}mesh['verts']=xy;mesh['uvs']=uv;mesh['indices']=out;});}
}
