import 'avs_language822.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'comfy_portable758.dart' show comfyOrientationChoices777;
part 'comfy_visual558.dart';

/// The graph is the same API JSON passed to the existing private runtime.
/// Unknown nodes/fields are preserved; execution admission stays in the runtime.
const workflowTemplates435=<String,Map<String,dynamic>>{
 'EmptyImage':{'width':256,'height':256,'batch_size':1,'color':0x102030},
 'ImageInvert':{'image':null},
 'ImagePadForOutpaint':{'image':null,'left':0,'top':0,'right':0,'bottom':0,'feathering':40},
 'ImageCrop':{'image':null,'width':256,'height':256,'x':0,'y':0},
 'PrimitiveBoundingBox':{'width':256,'height':256,'x':0,'y':0},
 'ImageCropV2':{'image':null,'crop_region':null},
 'MaskPreview':{'mask':null,'filename_prefix':'ComfyUI'},
 'PreviewImage':{'images':null},
 'LoadImage':{'image':''},
 'ImageScale':{'image':null,'upscale_method':'bilinear','width':512,'height':512,'crop':'disabled'},
 'ImageScaleBy':{'image':null,'upscale_method':'bilinear','scale_by':1.0},
 'PorterDuffImageComposite':{'source':null,'source_alpha':null,'destination':null,'destination_alpha':null,'mode':'DST'},
 'JoinImageWithAlpha':{'image':null,'alpha':null},
 'SplitImageWithAlpha':{'image':null},
 'ImageToMask':{'image':null,'channel':'red'},
 'ImageColorToMask':{'image':null,'color':0x00ff00},
 'SolidMask':{'value':1.0,'width':512,'height':512},
 'InvertMask':{'mask':null},
 'ThresholdMask':{'mask':null,'value':0.5},
 'GrowMask':{'mask':null,'expand':0,'tapered_corners':true},
 'MaskComposite':{'destination':null,'source':null,'x':0,'y':0,'operation':'multiply'},
 'CropMask':{'mask':null,'x':0,'y':0,'width':512,'height':512},
 'FeatherMask':{'mask':null,'left':0,'top':0,'right':0,'bottom':0},
 'MaskToImage':{'mask':null},
 'ImageCompositeMasked':{'destination':null,'source':null,'x':0,'y':0,'resize_source':false,'mask':null},
 'ImageRotate':{'image':null,'rotation':'none'},
 'ImageStitch':{'image1':null,'direction':'right','match_image_size':false,'spacing_width':0,'spacing_color':'white','image2':null},
 'ImageFlip':{'image':null,'flip_method':'x-axis: vertically'},
 'AVSBlendSolidImages':{'a':null,'b':null,'weight':50},
 'SaveImage':{'images':null,'filename_prefix':'AVS'},
 'SaveAudio':{'audio':null,'filename_prefix':'AVS Audio'},
 'AVSVideoGenerate559':{'prompt':'','negative':'','width':256,'height':256,'steps':12,'seed':42,'frames':5,'fps':8},
 'AVSSaveVideo559':{'video':null,'filename_prefix':'AVS Video'},
 'AVSLoadImage':{},
 'CheckpointLoaderSimple':{'ckpt_name':'v1-5-pruned-emaonly-fp16.safetensors'},
 'CLIPTextEncode':{'text':'','clip':null},
 'EmptyLatentImage':{'width':512,'height':512,'batch_size':1},
 'KSampler':{'model':null,'positive':null,'negative':null,'latent_image':null,'seed':42,'steps':20,'cfg':6.5,'sampler_name':'euler_ancestral','scheduler':'karras','denoise':1.0},
 'VAEDecode':{'samples':null,'vae':null},
};
const socketTypes435={'source_alpha':'MASK','destination_alpha':'MASK','alpha':'MASK','mask':'MASK','destination':'IMAGE','source':'IMAGE','image1':'IMAGE','image2':'IMAGE','crop_region':'BOUNDING_BOX','video':'VIDEO','audio':'AUDIO','image':'IMAGE','images':'IMAGE','a':'IMAGE','b':'IMAGE','clip':'CLIP','model':'MODEL','positive':'CONDITIONING','negative':'CONDITIONING','latent_image':'LATENT','samples':'LATENT','vae':'VAE'};
const outputs435=<String,List<String>>{'PorterDuffImageComposite':['IMAGE','MASK'],'JoinImageWithAlpha':['IMAGE'],'SplitImageWithAlpha':['IMAGE','MASK'],'ImagePadForOutpaint':['IMAGE','MASK'],'ImageToMask':['MASK'],'ImageColorToMask':['MASK'],'SolidMask':['MASK'],'InvertMask':['MASK'],'ThresholdMask':['MASK'],'GrowMask':['MASK'],'MaskComposite':['MASK'],'CropMask':['MASK'],'FeatherMask':['MASK'],'MaskToImage':['IMAGE'],'ImageCompositeMasked':['IMAGE'],'EmptyImage':['IMAGE'],'AVSLoadImage':['IMAGE'],'LoadImage':['IMAGE','MASK'],'PrimitiveBoundingBox':['BOUNDING_BOX'],'ImageCrop':['IMAGE'],'ImageCropV2':['IMAGE'],'MaskPreview':[],'PreviewImage':[],'ImageInvert':['IMAGE'],'ImageScale':['IMAGE'],'ImageScaleBy':['IMAGE'],'ImageRotate':['IMAGE'],'ImageStitch':['IMAGE'],'ImageFlip':['IMAGE'],'AVSBlendSolidImages':['IMAGE'],'SaveImage':[],'SaveAudio':[],'AVSVideoGenerate559':['VIDEO'],'AVSSaveVideo559':[],'CheckpointLoaderSimple':['MODEL','CLIP','VAE'],'CLIPTextEncode':['CONDITIONING'],'EmptyLatentImage':['LATENT'],'KSampler':['LATENT'],'VAEDecode':['IMAGE']};
// Session-only schema hints from an explicitly approved catalog inspection.
// They are not execution approval and are never serialized into API graphs.
typedef Catalog467=Map<String,Map<String,dynamic>>;
const Catalog467 emptyCatalog467={};
const _handleKinds472={'MODEL','CLIP','VAE','CONDITIONING','LATENT'};
const _kinds467={'INT','FLOAT','STRING','BOOLEAN','IMAGE','AUDIO',..._handleKinds472};
Catalog467 parseCatalog467(Object? raw){
 if(raw is! List||raw.length>128)throw const FormatException('ノード一覧形式不正');
 final result=<String,Map<String,dynamic>>{};
 for(final n in raw){
  if(n is! Map||n['name'] is! String||n['inputs'] is! List||n['outputs'] is! List)throw const FormatException('ノード定義不正');
  final name=n['name'] as String,inputs=n['inputs'] as List,outputs=n['outputs'] as List;
  if(name.isEmpty||name.length>128||workflowTemplates435.containsKey(name)||result.containsKey(name)||inputs.length>32||outputs.isEmpty||outputs.length>8||outputs.any((v)=>!_kinds467.contains(v)))throw const FormatException('ノード定義範囲不正');
  final fields=<String,Map<String,dynamic>>{};
  for(final f in inputs){
   if(f is! Map||f['name'] is! String||!_kinds467.contains(f['kind'])||f['required'] is! bool||!f.containsKey('default'))throw const FormatException('入力定義不正');
   final key=f['name'] as String,d=f['default'],kind=f['kind'];
   if(!RegExp(r'^[A-Za-z_][A-Za-z0-9_]{0,63}$').hasMatch(key)||fields.containsKey(key)||!((kind=='IMAGE'||kind=='AUDIO'||_handleKinds472.contains(kind))?d==null:kind=='INT'?d is int:kind=='FLOAT'?d is num&&d.isFinite:kind=='STRING'?d is String&&d.runes.length<=4096:d is bool))throw const FormatException('入力初期値不正');
   final choices=f['choices473'];
   if(choices!=null&&(kind!='STRING'||choices is! List||choices.isEmpty||choices.length>128||choices.any((v)=>v is! String||v.isEmpty||v.runes.length>256||v.runes.any((c)=>c<32))||choices.toSet().length!=choices.length||!choices.contains(d)))throw const FormatException('選択肢定義不正');
   if(f.containsKey('multiline473')&&(kind!='STRING'||f['multiline473']!=true||choices!=null))throw const FormatException('複数行入力定義不正');
   fields[key]={'kind':kind,'required':f['required'],'default':kind=='FLOAT'?(d as num).toDouble():d,if(choices!=null)'choices473':List<String>.from(choices as List),if(f['multiline473']==true)'multiline473':true};
  }
  result[name]={'fields':fields,'outputs':List<String>.from(outputs)};
 }
 return result;
}
Map<String,Map<String,dynamic>> fields467(dynamic node,Catalog467 catalog)=> (catalog[node['class_type']]?['fields'] as Map<String,Map<String,dynamic>>?)?? {for(final e in (comfyOrientationChoices777[node['class_type']]??const <String,List<String>>{}).entries) e.key:{'kind':'STRING','required':true,'default':e.value.first,'choices473':e.value}};
Map<String,dynamic> defaults467(String type,Catalog467 catalog)=>{for(final e in fields467({'class_type':type},catalog).entries)if(e.value['required']==true)e.key:e.value['default']};
bool compatible467(String actual,String expected)=>actual==expected||actual==unknownPort450||expected==unknownPort450||(actual=='INT'&&expected=='FLOAT');
void disconnect467(dynamic node,String input,Catalog467 catalog){final f=fields467(node,catalog)[input];(node['inputs'] as Map)[input]=f==null?null:f['default'];}
const unknownPort450='未検証';
List<String> graphOutputs450(Map<String,dynamic> g,String id,[Catalog467 catalog=emptyCatalog467]){
 final n=g[id];if(n==null)return const [];
 final known=outputs435[n['class_type']];if(known!=null)return known;
 final declared=catalog[n['class_type']]?['outputs'];if(declared is List<String>)return declared;
 var count=1;for(final other in g.values){for(final v in (other['inputs'] as Map).values){if(isLink435(v)&&v[0]==id&&v[1]>=0&&v[1]<8&&v[1]+1>count)count=(v[1] as int)+1;}}
 return List.filled(count,unknownPort450);
}
String? graphInputType450(dynamic n,String input,[Catalog467 catalog=emptyCatalog467]){
 if(n['class_type']=='MaskComposite'&&const {'destination','source'}.contains(input))return 'MASK';
 if(workflowTemplates435.containsKey(n['class_type']))return socketTypes435[input];
 final p=n['inputs'] as Map;if(!p.containsKey(input))return null;
 final declared=fields467(n,catalog)[input];if(declared!=null)return declared['kind'] as String;final v=p[input];
 return v==null||isLink435(v)?unknownPort450:null;
}
List<(String,int)> socketOptions435(Map<String,dynamic> g,String id,String input,[Catalog467 catalog=emptyCatalog467]){
 final n=g[id];if(n==null)return const [];final expected=graphInputType450(n,input,catalog);if(expected==null)return const [];
 final options=<(String,int)>[];for(final e in g.entries){if(e.key==id)continue;final outputs=graphOutputs450(g,e.key,catalog);for(var i=0;i<outputs.length;i++){if(compatible467(outputs[i],expected))options.add((e.key,i));}}return options;
}
Map<String,dynamic> parseGraph435(String text){
 final raw=jsonDecode(text);final g=raw is Map&&raw.length==1&&raw.containsKey('prompt')?raw['prompt']:raw;
 if(g is! Map<String,dynamic>||g.length>128)throw const FormatException('API形式のノードグラフが必要です（最大128ノード）');
 for(final e in g.entries){if(e.value is! Map||e.value['class_type'] is! String||e.value['inputs'] is! Map<String,dynamic>)throw const FormatException('ノード形式不正');}
 return g;
}
bool isLink435(Object? v)=>v is List&&v.length==2&&v[0] is String&&v[1] is int;
void checkGraph435(Map<String,dynamic> g,[Catalog467 catalog=emptyCatalog467]){
 final done=<String>{},visiting=<String>{};
 void visit(String id){if(done.contains(id))return;if(!visiting.add(id))throw const FormatException('循環接続');
 final n=g[id];if(n==null)throw const FormatException('接続先がありません');
 for(final e in (n['inputs'] as Map).entries){final v=e.value;if(isLink435(v)){final l=v as List;final source=l[0] as String,index=l[1] as int;if(index<0)throw const FormatException('出力番号不正');visit(source);final sourceType=g[source]['class_type'];final out=outputs435[sourceType]??(catalog[sourceType]?['outputs'] as List<String>?);final expected=graphInputType450(n,e.key as String,catalog);if(out!=null&&(index>=out.length||(expected!=null&&!compatible467(out[index],expected))))throw const FormatException('端子の型が一致しません');}}
 visiting.remove(id);done.add(id);}
 for(final id in g.keys){visit(id);}
}
const graphLayoutExtension436='avswf';
String encodeWorkflowLayout436(Map<String,dynamic> graph,Map<String,Offset> positions){
 checkGraph435(graph);
 return jsonEncode({'schema':1,'graph':graph,'positions':{for(final e in positions.entries)if(graph.containsKey(e.key))e.key:[e.value.dx,e.value.dy]}});
}
(Map<String,dynamic>,Map<String,Offset>) decodeWorkflowLayout436(String text){
 if(text.length>4000000)throw const FormatException('ワークフロー容量上限');
 final raw=jsonDecode(text);
 if(raw is! Map||raw['schema']!=1||raw['positions'] is! Map)throw const FormatException('配置形式不正');
 final graph=parseGraph435(jsonEncode(raw['graph']));checkGraph435(graph);
 final positions=<String,Offset>{};
 for(final e in (raw['positions'] as Map).entries){final v=e.value;if(e.key is! String||!graph.containsKey(e.key)||v is! List||v.length!=2||v.any((x)=>x is! num||!x.isFinite||x<0||x>30000))throw const FormatException('ノード座標不正');positions[e.key as String]=Offset((v[0] as num).toDouble(),(v[1] as num).toDouble());}
 return (graph,positions);
}
class _Port436 {
 const _Port436(this.node,this.index);final String node;final int index;
}
const _nodeWidth436=236.0;
List<String> _inputs436(dynamic n,[Catalog467 catalog=emptyCatalog467])=>[for(final k in (n['inputs'] as Map).keys)if(k is String&&graphInputType450(n,k,catalog)!=null)k];
List<String> searchNodes479(Iterable<String> types,String query){
 final terms=query.toLowerCase().trim().split(RegExp(r'\s+')).where((x)=>x.isNotEmpty).toList();
 final list=types.toSet().where((name){final lower=name.toLowerCase();return terms.every(lower.contains);}).toList();
 list.sort((a,b)=>a.toLowerCase().compareTo(b.toLowerCase()));return list;
}
class WorkflowCanvas435 extends StatefulWidget{
 const WorkflowCanvas435({super.key,required this.controller,required this.enabled,this.catalog=emptyCatalog467,this.viewportHeight=350,this.fillViewport=false,this.savedPositions,this.savedGroups,this.previews=const {},this.mediaPreviews559=const {},this.run,this.stop});
 final Map<String,Offset>? savedPositions;final List<Set<String>>? savedGroups;final Map<String,Uint8List> previews;final Map<String,Widget> mediaPreviews559;final VoidCallback? run,stop;
 final TextEditingController controller;final bool enabled;final Catalog467 catalog;final double viewportHeight;final bool fillViewport;
 @override State<WorkflowCanvas435> createState()=>_WorkflowCanvas435State();
}
class _WorkflowCanvas435State extends State<WorkflowCanvas435> with AutomaticKeepAliveClientMixin<WorkflowCanvas435>{
 @override bool get wantKeepAlive=>true;
 late final positions=widget.savedPositions??<String,Offset>{};late final groups558=widget.savedGroups??<Set<String>>[];final selection=<String>{};final canvasFocus=FocusNode();bool multi558=false;String? selected;String error='';bool fileBusy=false;
 final camera=TransformationController();
 Offset? addAt479;bool searching479=false,inspector557=false,hadGraph557=false;
 Size viewport557=Size.zero;
 Future<void> saveLayout(Map<String,dynamic> graph)async{setState(()=>fileBusy=true);try{checkGraph435(graph,widget.catalog);final text=encodeWorkflowLayout436(graph,positions);final loc=await getSaveLocation(suggestedName:'workflow.avswf',acceptedTypeGroups:[const XTypeGroup(label:'AVS workflow',extensions:[graphLayoutExtension436])]);if(loc!=null)await XFile.fromData(Uint8List.fromList(utf8.encode(text)),name:'workflow.avswf').saveTo(loc.path);}catch(e){if(mounted)setState(()=>error='$e');}finally{if(mounted)setState(()=>fileBusy=false);}}
 Future<void> loadLayout()async{final old=widget.controller.text;setState(()=>fileBusy=true);try{final f=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'AVS workflow',extensions:[graphLayoutExtension436])]);if(f==null)return;if(await f.length()>8*1024*1024)throw const FormatException('配置ファイル容量上限');final layout=decodeWorkflowLayout436(await f.readAsString());if(!mounted||!widget.enabled||widget.controller.text!=old)return;checkGraph435(layout.$1,widget.catalog);setState((){positions..clear()..addAll(layout.$2);groups558.clear();selection.clear();selected=null;hadGraph557=false;error='';camera.value=Matrix4.identity();});widget.controller.text=jsonEncode(layout.$1);}catch(e){if(mounted)setState(()=>error='$e');}finally{if(mounted)setState(()=>fileBusy=false);}}
 Future<void> loadApi557()async{
  if(fileBusy||!widget.enabled)return;final before=widget.controller.text;setState(()=>fileBusy=true);
  try{final f=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'ComfyUI API JSON',extensions:['json'])]);if(f==null)return;
   if(await f.length()>8*1024*1024)throw const FormatException('JSON容量上限');final raw=await f.readAsString();final decoded=jsonDecode(raw);final visual=decoded is Map&&decoded['nodes'] is List;final layout=visual?decodeComfyVisual558(raw):null;final graph=layout?.$1??parseGraph435(raw);checkGraph435(graph,widget.catalog);
   if(!mounted||!widget.enabled||widget.controller.text!=before)return;
   setState((){positions.clear();groups558.clear();if(layout!=null)positions.addAll(layout.$2);selection.clear();selected=null;hadGraph557=false;error='';camera.value=Matrix4.identity();});widget.controller.text=jsonEncode(graph);
  }catch(e){if(mounted)setState(()=>error='ワークフロー読込: $e（非対応形式は公式GUIで開いてください）');}finally{if(mounted)setState(()=>fileBusy=false);}
 }
 Future<void> saveVisual558(Map<String,dynamic> graph)async{if(fileBusy||!widget.enabled)return;setState(()=>fileBusy=true);try{final text=encodeComfyVisual558(graph,positions);final loc=await getSaveLocation(suggestedName:'workflow.json',acceptedTypeGroups:[const XTypeGroup(label:'ComfyUI workflow',extensions:['json'])]);if(loc!=null)await XFile.fromData(Uint8List.fromList(utf8.encode(text)),name:'workflow.json').saveTo(loc.path);}catch(e){if(mounted)setState(()=>error='$e');}finally{if(mounted)setState(()=>fileBusy=false);}}
 Future<void> saveApi557(Map<String,dynamic> graph)async{
  if(fileBusy||!widget.enabled)return;setState(()=>fileBusy=true);
  try{checkGraph435(graph,widget.catalog);final data=Uint8List.fromList(utf8.encode(const JsonEncoder.withIndent('  ').convert(graph)));final loc=await getSaveLocation(suggestedName:'workflow_api.json',acceptedTypeGroups:[const XTypeGroup(label:'ComfyUI API JSON',extensions:['json'])]);if(loc!=null)await XFile.fromData(data,name:'workflow_api.json').saveTo(loc.path);
  }catch(e){if(mounted)setState(()=>error='$e');}finally{if(mounted)setState(()=>fileBusy=false);}
 }
 @override void initState(){super.initState();widget.controller.addListener(changed);}
 @override void dispose(){widget.controller.removeListener(changed);camera.dispose();canvasFocus.dispose();super.dispose();}
 void changed(){if(mounted)setState((){});}
 void select558(String id){canvasFocus.requestFocus();setState((){if(multi558||HardwareKeyboard.instance.isShiftPressed||HardwareKeyboard.instance.isControlPressed||HardwareKeyboard.instance.isMetaPressed){if(!selection.add(id))selection.remove(id);}else{selection..clear()..add(id);}selected=selection.isEmpty?null:selection.last;});}
 void group558(){if(!widget.enabled||selection.isEmpty)return;setState((){for(final group in groups558){group.removeAll(selection);}groups558.removeWhere((g)=>g.isEmpty);groups558.add(selection.toSet());});}
 void ungroup558(){if(!widget.enabled)return;setState(()=>groups558.removeWhere((g)=>g.any(selection.contains)));}
 Rect groupRect558(Set<String> group,Map<String,dynamic> g){final ids=group.where((id)=>positions.containsKey(id)&&g.containsKey(id)).toList();if(ids.isEmpty)return Rect.zero;Rect rect=positions[ids.first]!&Size(_nodeWidth436,_nodeHeight557(g,ids.first));for(final id in ids.skip(1)){rect=rect.expandToInclude(positions[id]!&Size(_nodeWidth436,_nodeHeight557(g,id)));}return Rect.fromLTRB(rect.left-12,rect.top-30,rect.right+12,rect.bottom+12);}
 void moveGroup558(Set<String> group,Offset delta){setState((){for(final id in group){final old=positions[id];if(old!=null)positions[id]=Offset((old.dx+delta.dx).clamp(0.0,30000.0).toDouble(),(old.dy+delta.dy).clamp(0.0,30000.0).toDouble());}});}
 void remove558(Map<String,dynamic> g){if(!widget.enabled)return;final ids=selection.toSet();if(ids.isEmpty&&selected!=null)ids.add(selected!);g.removeWhere((k,_)=>ids.contains(k));for(final v in g.values){final m=v['inputs'] as Map;for(final k in m.keys.toList()){final l=m[k];if(isLink435(l)&&ids.contains((l as List)[0]))disconnect467(v,k as String,widget.catalog);}}save(g);setState((){selected=null;selection.clear();});}
 Map<String,dynamic>? clipboard558;Map<String,Offset> clipboardPositions558={};
 void copy558(Map<String,dynamic> g){clipboard558=parseGraph435(jsonEncode({for(final id in selection)if(g.containsKey(id))id:g[id]}));clipboardPositions558={for(final id in selection)if(positions.containsKey(id))id:positions[id]!};}
 void paste558(Map<String,dynamic> g,{bool keepExternal=false}){if(!widget.enabled||clipboard558==null||clipboard558!.isEmpty)return;final copy=parseGraph435(jsonEncode(clipboard558));if(g.length+copy.length>128){setState(()=>error='最大128ノード');return;}final ids=<String,String>{};var i=1;for(final id in copy.keys){while(g.containsKey('n$i')||ids.containsValue('n$i')){i++;}ids[id]='n$i';}for(final e in copy.entries){final inputs=e.value['inputs'] as Map;for(final k in inputs.keys.toList()){final link=inputs[k];if(isLink435(link)){final l=link as List;final mapped=ids[l[0]];if(mapped!=null){inputs[k]=[mapped,l[1]];}else if(!keepExternal||!g.containsKey(l[0])){disconnect467(e.value,k as String,widget.catalog);}}}g[ids[e.key]!]=e.value;}try{checkGraph435(g,widget.catalog);for(final e in ids.entries){final pos=(clipboardPositions558[e.key]??const Offset(24,24))+const Offset(36,36);positions[e.value]=Offset(pos.dx.clamp(0.0,30000.0).toDouble(),pos.dy.clamp(0.0,30000.0).toDouble());}save(g);setState((){selection..clear()..addAll(ids.values);selected=selection.last;});}catch(e){setState(()=>error='$e');}}
 KeyEventResult keys558(FocusNode focus,KeyEvent event,Map<String,dynamic> g){if(event is! KeyDownEvent||!focus.hasPrimaryFocus)return KeyEventResult.ignored;final key=event.logicalKey,cmd=HardwareKeyboard.instance.isControlPressed||HardwareKeyboard.instance.isMetaPressed; if(cmd&&key==LogicalKeyboardKey.enter){if(HardwareKeyboard.instance.isAltPressed){widget.stop?.call();}else{widget.run?.call();}return KeyEventResult.handled;}if(!widget.enabled)return KeyEventResult.ignored;if(cmd&&key==LogicalKeyboardKey.keyA){setState((){selection..clear()..addAll(g.keys);selected=selection.isEmpty?null:selection.last;});}else if(cmd&&key==LogicalKeyboardKey.keyG){group558();}else if(cmd&&key==LogicalKeyboardKey.keyC){copy558(g);}else if(cmd&&key==LogicalKeyboardKey.keyV){paste558(g,keepExternal:HardwareKeyboard.instance.isShiftPressed);}else if(cmd&&key==LogicalKeyboardKey.keyS){if(!fileBusy)saveLayout(g);}else if(cmd&&key==LogicalKeyboardKey.keyO){if(!fileBusy)loadApi557();}else if(key==LogicalKeyboardKey.delete||key==LogicalKeyboardKey.backspace){remove558(g);}else if(key==LogicalKeyboardKey.period){_fit557(g,only:selection);}else{return KeyEventResult.ignored;}return KeyEventResult.handled;}
 void save(Map<String,dynamic> g){try{checkGraph435(g,widget.catalog);widget.controller.text=jsonEncode(g);setState(()=>error='');}catch(e){setState(()=>error='$e');}}
 void add(Map<String,dynamic> g,String type,{Offset? at}){if(g.length>=128){setState(()=>error='最大128ノード');return;}var i=1;while(g.containsKey('n$i')){i++;}final id='n$i';g[id]={'class_type':type,'inputs':Map<String,dynamic>.of(workflowTemplates435[type]??defaults467(type,widget.catalog))};if(at!=null)positions[id]=Offset(at.dx.clamp(0.0,30000.0).toDouble(),at.dy.clamp(0.0,30000.0).toDouble());save(g);setState((){selected=id;selection..clear()..add(id);});}
 Future<void> search479({Offset? at})async{
  if(!widget.enabled||searching479)return;searching479=true;
  final before=widget.controller.text;var query='';
  try{
   final result=await showDialog<String>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,update){
    final matches=searchNodes479([...workflowTemplates435.keys,...widget.catalog.keys],query);
    return AlertDialog(title: Text(avsMessage822(context,'gui.d8447587cb9bc752')),content:SizedBox(width:420,height:350,child:Column(children:[TextField(autofocus:true,onChanged:(v)=>update(()=>query=v),onSubmitted:(_){if(matches.isNotEmpty)Navigator.pop(ctx,matches.first);},decoration: InputDecoration(prefixIcon:Icon(Icons.search),hintText:avsMessage822(context,'gui.98cd569d2379f429'))),Expanded(child:ListView.builder(itemCount:matches.length,itemBuilder:(_,i)=>ListTile(dense:true,title:Text(matches[i]),onTap:()=>Navigator.pop(ctx,matches[i]))))])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.603bc62f3f34e958')))]);
   }));
   if(result==null||!mounted||!widget.enabled||widget.controller.text!=before||(!workflowTemplates435.containsKey(result)&&!widget.catalog.containsKey(result)))return;
   final graph=before.trim().isEmpty?<String,dynamic>{}:parseGraph435(before);add(graph,result,at:at);
  }catch(e){if(mounted)setState(()=>error='$e');}finally{searching479=false;}
 }
 @override Widget build(BuildContext context){
 super.build(context);
 Map<String,dynamic> g;try{g=widget.controller.text.trim().isEmpty?{}:parseGraph435(widget.controller.text);}catch(_){return Column(children:[ Text(avsMessage822(context,'gui.c7ba4a4242e4db2e')),TextButton(onPressed:widget.enabled&&!fileBusy?loadLayout:null,child: Text(avsMessage822(context,'gui.91fb299eeaccf5d0'))),TextButton(onPressed:widget.enabled&&!fileBusy?loadApi557:null,child: Text(avsMessage822(context,'gui.251bd75302306673')))]);}
 final keys=g.keys.toList();positions.removeWhere((k,_)=>!g.containsKey(k));selection.removeWhere((k)=>!g.containsKey(k));for(final group in groups558){group.removeWhere((k)=>!g.containsKey(k));}groups558.removeWhere((g)=>g.isEmpty);if(selected!=null&&!g.containsKey(selected))selected=null;_layoutNewNodes557(g);
 final id=selected,n=id==null?null:g[id];final inputs=n==null?null:n['inputs'] as Map<String,dynamic>;
 final c=Theme.of(context).colorScheme;
 final canvasWidth=positions.values.fold<double>(1200,(m,p)=>p.dx+_nodeWidth436+40>m?p.dx+_nodeWidth436+40:m);
 final canvasHeight=keys.fold<double>(600,(m,k){final bottom=positions[k]!.dy+_nodeHeight557(g,k)+40;return bottom>m?bottom:m;});
 final toolbar=SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:[PopupMenuButton<String>(tooltip:avsMessage822(context,'gui.154d06b7bd970bc9'),icon:const Icon(Icons.menu),enabled:widget.enabled&&!fileBusy,onSelected:(v){if(v=='open')loadApi557();if(v=='save')saveApi557(g);if(v=='visual')saveVisual558(g);},itemBuilder:(_)=> [PopupMenuItem(value:'open',child:Text(avsMessage822(context,'gui.251bd75302306673'))),PopupMenuItem(value:'save',child:Text(avsMessage822(context,'gui.c2317aa2a2472b37'))),PopupMenuItem(value:'visual',child:Text(avsMessage822(context,'gui.56acad7609c0e2f5')))]),TextButton.icon(onPressed:widget.enabled&&!fileBusy?()=>saveLayout(g):null,icon:const Icon(Icons.save_outlined),label: Text(avsMessage822(context,'gui.04cca7fbffcbb105'))),TextButton.icon(onPressed:widget.enabled&&!fileBusy?loadLayout:null,icon:const Icon(Icons.folder_open),label: Text(avsMessage822(context,'gui.91fb299eeaccf5d0'))),TextButton.icon(onPressed:widget.enabled?()=>search479():null,icon:const Icon(Icons.search),label: Text(avsMessage822(context,'gui.e24eda92a4788a4c'))),IconButton(tooltip:avsMessage822(context,'gui.7e58e1707af530a6'),isSelected:multi558,onPressed:widget.enabled?()=>setState(()=>multi558=!multi558):null,icon:const Icon(Icons.select_all)),IconButton(tooltip:avsMessage822(context,'gui.8f9baa5658585ef6'),onPressed:widget.enabled&&n!=null?()=>remove558(g):null,icon:const Icon(Icons.delete_outline)),IconButton(tooltip:avsMessage822(context,'gui.3302f4d7a1725f34'),onPressed:widget.enabled&&selection.isNotEmpty?(){copy558(g);paste558(g,keepExternal:true);}:null,icon:const Icon(Icons.copy_all_outlined)),IconButton(tooltip:avsMessage822(context,'gui.62b50fdd5b3d4a34'),onPressed:widget.enabled&&selection.isNotEmpty?group558:null,icon:const Icon(Icons.group_work_outlined)),IconButton(tooltip:avsMessage822(context,'gui.0479127e6c538b78'),onPressed:widget.enabled&&groups558.any((g)=>g.any(selection.contains))?ungroup558:null,icon:const Icon(Icons.crop_free)),IconButton(tooltip:avsMessage822(context,'gui.8f54e8c9982fb995'),onPressed:keys.isEmpty?null:()=>_fit557(g),icon:const Icon(Icons.fit_screen)),IconButton(tooltip:avsMessage822(context,'gui.d12f22c8ad78c9cc'),isSelected:inspector557,onPressed:()=>setState(()=>inspector557=!inspector557),icon:const Icon(Icons.tune))]));
 final graphView=LayoutBuilder(builder:(context,bounds){
  viewport557=Size(bounds.maxWidth,bounds.maxHeight);
  if(keys.isNotEmpty&&!hadGraph557){hadGraph557=true;WidgetsBinding.instance.addPostFrameCallback((_){if(mounted)_fit557(g);});}
  if(keys.isEmpty)hadGraph557=false;
  return ClipRect(child:Stack(children:[
   Positioned.fill(child:ColoredBox(color:c.surface)),
   Positioned.fill(child:InteractiveViewer(
  transformationController:camera,constrained:false,minScale:.15,maxScale:2.5,boundaryMargin:const EdgeInsets.all(100),
  child:SizedBox(width:canvasWidth,height:canvasHeight,child:Stack(children:[
   Positioned.fill(child:IgnorePointer(child:CustomPaint(painter:_Grid557(c.outlineVariant)))),
   Positioned.fill(child:GestureDetector(behavior:HitTestBehavior.opaque,onDoubleTapDown:widget.enabled?(d)=>addAt479=d.localPosition:null,onDoubleTap:widget.enabled?()=>search479(at:addAt479):null,onSecondaryTapUp:widget.enabled?(d)=>search479(at:d.localPosition):null,onLongPressStart:widget.enabled?(d)=>search479(at:d.localPosition):null,child:const SizedBox.expand())),
   for(final group in groups558)Positioned.fromRect(rect:groupRect558(group,g),child:IgnorePointer(child:DecoratedBox(decoration:BoxDecoration(color:c.primary.withValues(alpha:.08),border:Border.all(color:c.primary.withValues(alpha:.55)),borderRadius:BorderRadius.circular(8))))),
   for(var i=0;i<groups558.length;i++)Positioned(left:groupRect558(groups558[i],g).left,top:groupRect558(groups558[i],g).top,width:groupRect558(groups558[i],g).width,height:25,child:GestureDetector(behavior:HitTestBehavior.opaque,onTap:(){canvasFocus.requestFocus();setState((){selection..clear()..addAll(groups558[i]);selected=selection.last;});},onPanUpdate:widget.enabled?(d)=>moveGroup558(groups558[i],d.delta):null,child:Padding(padding:const EdgeInsets.only(left:8),child:Text('Group ${i+1}',style:TextStyle(color:c.primary,fontWeight:FontWeight.bold))))),
   Positioned.fill(child:IgnorePointer(child:CustomPaint(painter:_Wires435(g,Map.of(positions),c.primary,widget.catalog)))),
   for(final k in keys)Positioned(left:positions[k]!.dx,top:positions[k]!.dy,width:_nodeWidth436,
    child:Material(color:c.surfaceContainerHighest,elevation:selection.contains(k)?5:2,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(8),side:BorderSide(color:selection.contains(k)?c.primary:c.outlineVariant)),clipBehavior:Clip.antiAlias,child:Column(mainAxisSize:MainAxisSize.min,children:[
     GestureDetector(behavior:HitTestBehavior.opaque,onTap:()=>select558(k),onPanStart:widget.enabled?(_){if(!selection.contains(k)){selection..clear()..add(k);selected=k;}canvasFocus.requestFocus();}:null,onPanUpdate:widget.enabled?(d)=>setState((){for(final id in selection){final old=positions[id];if(old!=null)positions[id]=Offset((old.dx+d.delta.dx).clamp(0.0,30000.0).toDouble(),(old.dy+d.delta.dy).clamp(0.0,30000.0).toDouble());}}):null,
      child:ColoredBox(color:selection.contains(k)?c.primaryContainer:c.surfaceContainerHigh,child:SizedBox(height:42,child:Padding(padding:const EdgeInsets.all(4),child:Row(children:[Expanded(child:Text(g[k]['class_type'] as String,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:11))),Text(k,style:const TextStyle(fontSize:10))]))))),
     for(var i=0;i<_portRows(g,k);i++)SizedBox(height:24,child:Row(children:[
      if(i<_inputs436(g[k],widget.catalog).length)Expanded(child:_inputPort(g,k,_inputs436(g[k],widget.catalog)[i],c))else const Spacer(),
      if(i<graphOutputs450(g,k,widget.catalog).length)Expanded(child:_outputPort(k,i,graphOutputs450(g,k,widget.catalog)[i],c))else const Spacer(),
     ])),
     for(final entry in _scalarEntries557(g[k]))_inline557(g,k,entry),
     if(widget.previews[k]!=null)SizedBox(height:144,child:Image.memory(widget.previews[k]!,fit:BoxFit.contain,errorBuilder:(_,__,___)=> Text(avsMessage822(context,'gui.b0e144163821cf08')))),
     if(widget.mediaPreviews559[k]!=null)SizedBox(height:220,child:widget.mediaPreviews559[k]),
     const SizedBox(height:4),
    ]))),
  ])),
 )),
 if(keys.isEmpty)Center(child:Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(mainAxisSize:MainAxisSize.min,children:[ Text(avsMessage822(context,'gui.d37409bbc50b6199')), Text(avsMessage822(context,'gui.aadea277a731c166')),TextButton.icon(onPressed:widget.enabled?()=>search479():null,icon:const Icon(Icons.add),label: Text(avsMessage822(context,'gui.e24eda92a4788a4c')))])))),
 if(keys.isNotEmpty&&viewport557.width>180&&viewport557.height>150)
   Positioned(right:8,bottom:8,child:Material(color:c.surfaceContainerHighest,borderRadius:BorderRadius.circular(6),
    child:SizedBox(width:126,height:84,child:AnimatedBuilder(animation:camera,builder:(_,__)=>GestureDetector(
     onTapDown:(d)=>_mapMove558(d.localPosition,canvasWidth,canvasHeight),
     onPanUpdate:(d)=>_mapMove558(d.localPosition,canvasWidth,canvasHeight),
     child:CustomPaint(painter:_Overview557(Map.of(positions),c.primary,c.outlineVariant,
      Size(canvasWidth,canvasHeight),Rect.fromPoints(camera.toScene(Offset.zero),camera.toScene(Offset(viewport557.width,viewport557.height)))))
    ))))),
 ]));
 });
 final inspector=<Widget>[
 if(inputs!=null&&id!=null)...[Text(avsFormat822(context,'format.74baf9784de709f0',{'v1': (id).toString()})),
  if(widget.catalog.containsKey(n['class_type'])) Text(avsMessage822(context,'gui.42423cf69e9fa412')),
  for(final f in fields467(n,widget.catalog).entries)if(f.value['required']==false&&!inputs.containsKey(f.key))TextButton.icon(onPressed:widget.enabled?(){inputs[f.key]=f.value['default'];save(g);}:null,icon:const Icon(Icons.add),label:Text(avsFormat822(context,'format.76c3c5cc60608472',{'v1': (f.key).toString(), 'v2': (f.value['kind']).toString()}))),
  for(final entry in inputs.entries)...[
   if(fields467(n,widget.catalog)[entry.key]?['required']==false)TextButton.icon(onPressed:widget.enabled?(){inputs.remove(entry.key);save(g);}:null,icon:const Icon(Icons.remove_circle_outline),label:Text(avsFormat822(context,'format.fdd85e162940a388',{'v1': (entry.key).toString()}))),
   if(graphInputType450(n,entry.key,widget.catalog)!=null)_socketEditor(g,id,inputs,entry),
   if(graphInputType450(n,entry.key,widget.catalog)==null||(fields467(n,widget.catalog).containsKey(entry.key)&&!isLink435(entry.value)))...[
   if(fields467(n,widget.catalog)[entry.key]?['choices473'] is List<String>)
   _choiceEditor473(id,entry,fields467(n,widget.catalog)[entry.key]!['choices473'] as List<String>,inputs,g)
   else if(fields467(n,widget.catalog)[entry.key]?['multiline473']==true&&entry.value is String)
   TextFormField(key:ValueKey((id,entry.key,'multiline473')),initialValue:entry.value as String,enabled:widget.enabled,minLines:3,maxLines:8,maxLength:4096,keyboardType:TextInputType.multiline,decoration:InputDecoration(labelText:entry.key),onChanged:(v){if(v.runes.length<=4096){inputs[entry.key]=v;save(g);}})
   else if(['ImageScale','ImageScaleBy'].contains(n['class_type'])&&['upscale_method','crop'].contains(entry.key))
   DropdownButtonFormField<String>(key:ValueKey((id,entry.key,entry.value)),value:((entry.key=='crop'?const ['disabled','center']:const ['nearest-exact','bilinear','area']).contains(entry.value)?entry.value as String:null),decoration:InputDecoration(labelText:entry.key),items:[for(final option in entry.key=='crop'?const ['disabled','center']:const ['nearest-exact','bilinear','area'])DropdownMenuItem(value:option,child:Text(option))],onChanged:widget.enabled?(v){if(v!=null){inputs[entry.key]=v;save(g);}}:null)
  else if(entry.value is bool)
   SwitchListTile(title:Text(entry.key),value:entry.value as bool,onChanged:widget.enabled?(v){inputs[entry.key]=v;save(g);}:null)
  else if(entry.value is String||entry.value is num)
   TextFormField(key:ValueKey((id,entry.key)),initialValue:entry.value.toString(),enabled:widget.enabled,decoration:InputDecoration(labelText:entry.key),onFieldSubmitted:(v){final old=entry.value,kind=fields467(n,widget.catalog)[entry.key]?['kind'];final parsed=kind=='FLOAT'?double.tryParse(v):old is int?int.tryParse(v):old is double?double.tryParse(v):v;if(parsed!=null&&(parsed is! num||parsed.isFinite)){inputs[entry.key]=parsed;save(g);}})
   ],
  ],
 ],
 if(inputs==null) Text(avsMessage822(context,'gui.1c51b8b234b20cf4')),
  Text(avsMessage822(context,'gui.1fa96f3f1e880bab')),
 ];
 final content=LayoutBuilder(builder:(context,bounds)=>Stack(children:[Positioned.fill(child:graphView),if(inspector557)Positioned(top:0,right:0,bottom:0,width:bounds.maxWidth.clamp(0.0,260.0).toDouble(),child:Material(elevation:4,color:c.surfaceContainer,child:Column(children:[Row(children:[ Expanded(child:Text(avsMessage822(context,'gui.02ee8e3db541d15e'))),IconButton(tooltip:avsMessage822(context,'gui.a3f170b121cd4c5c'),onPressed:()=>setState(()=>inspector557=false),icon:const Icon(Icons.close))]),Expanded(child:ListView(padding:const EdgeInsets.all(8),children:inspector))])))]));
 return Focus(focusNode:canvasFocus,onKeyEvent:(focus,event)=>keys558(focus,event,g),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[toolbar,
 if(widget.fillViewport)Expanded(child:content)else SizedBox(height:widget.viewportHeight,child:content),
 if(error.isNotEmpty)Tooltip(message:error,child:Text(error,maxLines:2,overflow:TextOverflow.ellipsis,style:TextStyle(color:c.error))),
 ]));
 }
 void _mapMove558(Offset local,double w,double h){final scale=(114/w<72/h?114/w:72/h);if(scale<=0)return;final scene=Offset(((local.dx-6)/scale).clamp(0.0,w).toDouble(),((local.dy-6)/scale).clamp(0.0,h).toDouble());final z=camera.value.getMaxScaleOnAxis();camera.value=Matrix4.diagonal3Values(z,z,1)..setEntry(0,3,viewport557.width/2-scene.dx*z)..setEntry(1,3,viewport557.height/2-scene.dy*z);}
 void _layoutNewNodes557(Map<String,dynamic> g){
  // Topological columns for valid graphs; malformed/cyclic graphs stay editable.
  final depth=<String,int>{};final remaining=g.keys.toSet();
  for(var pass=0;pass<g.length&&remaining.isNotEmpty;pass++){
   var changed=false;
   for(final id in remaining.toList()){
    final refs=(g[id]['inputs'] as Map).values.where(isLink435).map((v)=>(v as List)[0] as String).where(g.containsKey).toSet();
    if(!refs.every(depth.containsKey))continue;
    depth[id]=refs.fold<int>(0,(m,ref)=>depth[ref]!+1>m?depth[ref]!+1:m).clamp(0,100).toInt();remaining.remove(id);changed=true;
   }
   if(!changed)break;
  }
  final rows=<int,double>{};
  for(final id in g.keys){final col=depth[id]??0;final y=rows[col]??16.0;
   positions.putIfAbsent(id,()=>Offset(16.0+col*284.0,y.clamp(0.0,30000.0).toDouble()));
   final bottom=positions[id]!.dy+_nodeHeight557(g,id)+28;rows[col]=bottom>y?bottom:y;
  }
 }
 Iterable<MapEntry<String,dynamic>> _scalarEntries557(dynamic node)=>(node['inputs'] as Map<String,dynamic>).entries.where((e)=>e.value is String||e.value is num||e.value is bool);
 double _nodeHeight557(Map<String,dynamic> g,String id)=>48+24.0*_portRows(g,id)+38.0*_scalarEntries557(g[id]).length+(widget.previews.containsKey(id)?144:0)+(widget.mediaPreviews559.containsKey(id)?220:0);
 void _fit557(Map<String,dynamic> g,{Set<String>? only}){
  if(g.isEmpty||viewport557.width<=0||viewport557.height<=0||!viewport557.width.isFinite||!viewport557.height.isFinite)return;
  final points=g.keys.where((k)=>positions.containsKey(k)&&(only==null||only.isEmpty||only.contains(k))).toList();if(points.isEmpty)return;
  final left=points.map((k)=>positions[k]!.dx).reduce((a,b)=>a<b?a:b),top=points.map((k)=>positions[k]!.dy).reduce((a,b)=>a<b?a:b);
  final right=points.map((k)=>positions[k]!.dx+_nodeWidth436).reduce((a,b)=>a>b?a:b),bottom=points.map((k)=>positions[k]!.dy+_nodeHeight557(g,k)).reduce((a,b)=>a>b?a:b);
  final sx=(viewport557.width-24)/(right-left),sy=(viewport557.height-24)/(bottom-top),scale=(sx<sy?sx:sy).clamp(.15,1.0).toDouble();
  camera.value=Matrix4.diagonal3Values(scale,scale,1)..setEntry(0,3,(viewport557.width-(right-left)*scale)/2-left*scale)..setEntry(1,3,(viewport557.height-(bottom-top)*scale)/2-top*scale);
 }
 Widget _inline557(Map<String,dynamic> g,String id,MapEntry<String,dynamic> entry){
  final n=g[id],inputs=n['inputs'] as Map<String,dynamic>,field=fields467(n,widget.catalog)[entry.key];
  void apply(Object? value){if(!widget.enabled||value==null)return;inputs[entry.key]=value;save(g);}
  final choices=field?['choices473'];final options=choices is List<String>?choices:entry.key=='crop'&&['ImageScale','ImageScaleBy'].contains(n['class_type'])?const ['disabled','center']:entry.key=='upscale_method'&&['ImageScale','ImageScaleBy'].contains(n['class_type'])?const ['nearest-exact','bilinear','area']:null;
  if(entry.value is String&&(entry.key=='text'||n['class_type']=='AVSVideoGenerate559'&&const ['prompt','negative'].contains(entry.key)||field?['multiline473']==true))return SizedBox(height:38,child:Padding(padding:const EdgeInsets.symmetric(horizontal:6),child:Row(children:[Expanded(child:Text(entry.key,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:10))),Expanded(flex:2,child:TextButton(onPressed:widget.enabled?()async{
    final before=widget.controller.text;var draft=entry.value as String;
    final accepted=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(entry.key),content:TextFormField(initialValue:draft,minLines:4,maxLines:10,maxLength:4096,onChanged:(v)=>draft=v),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.27c55bf4ef6632d4')))]));
    if(mounted&&widget.enabled&&accepted==true&&widget.controller.text==before&&draft.runes.length<=4096)apply(draft);
   }:null,child:Text((entry.value as String).isEmpty?avsMessage822(context,'gui.27b71fabeee08eb1'):entry.value as String,maxLines:1,overflow:TextOverflow.ellipsis)))])));
  return SizedBox(height:38,child:Padding(padding:const EdgeInsets.symmetric(horizontal:6,vertical:2),child:Row(children:[SizedBox(width:76,child:Tooltip(message:entry.key,child:Text(entry.key,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:10)))),Expanded(child:
    entry.value is bool?Align(alignment:Alignment.centerRight,child:Switch(value:entry.value as bool,onChanged:widget.enabled?apply:null)):
    options!=null?DropdownButton<String>(isDense:true,isExpanded:true,value:options.contains(entry.value)?entry.value as String:null,items:[for(final option in options)DropdownMenuItem(value:option,child:Text(option,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:11)))],onChanged:widget.enabled?apply:null):
    TextFormField(key:ValueKey((id,entry.key,entry.value)),initialValue:entry.value.toString(),enabled:widget.enabled,style:const TextStyle(fontSize:11),decoration:const InputDecoration(isDense:true,contentPadding:EdgeInsets.symmetric(horizontal:6,vertical:6),border:OutlineInputBorder()),textInputAction:TextInputAction.done,onFieldSubmitted:(value){final previous=entry.value;final parsed=field?['kind']=='FLOAT'?double.tryParse(value):previous is int?int.tryParse(value):previous is double?double.tryParse(value):value;if(parsed!=null&&(parsed is! num||parsed.isFinite))apply(parsed);})
  )])));
 }
 Widget _choiceEditor473(String id,MapEntry entry,List<String> choices,Map inputs,Map<String,dynamic> g)=>DropdownButtonFormField<String>(key:ValueKey((id,entry.key,entry.value,choices.join('\u0000'))),isExpanded:true,value:choices.contains(entry.value)?entry.value as String:null,decoration:InputDecoration(labelText:entry.key,helperText:choices.contains(entry.value)?null:avsMessage822(context,'gui.c7b7e4daae95544b')),items:[for(final choice in choices)DropdownMenuItem(value:choice,child:Text(choice,overflow:TextOverflow.ellipsis))],onChanged:widget.enabled?(v){if(v!=null){inputs[entry.key]=v;save(g);}}:null);
 int _portRows(Map<String,dynamic> g,String id){final a=_inputs436(g[id],widget.catalog).length,b=graphOutputs450(g,id,widget.catalog).length;return a>b?a:b;}
 Widget _inputPort(Map<String,dynamic> g,String id,String input,ColorScheme c){
  final connected=isLink435(g[id]['inputs'][input]);
  void disconnect(){if(!widget.enabled)return;disconnect467(g[id],input,widget.catalog);save(g);}
  return DragTarget<_Port436>(onWillAcceptWithDetails:(d)=>widget.enabled&&socketOptions435(g,id,input,widget.catalog).contains((d.data.node,d.data.index)),onAcceptWithDetails:(d){if(!widget.enabled)return;try{final latest=parseGraph435(widget.controller.text);if(!latest.containsKey(id)||!(latest[id]['inputs'] as Map).containsKey(input)||!socketOptions435(latest,id,input,widget.catalog).contains((d.data.node,d.data.index)))throw const FormatException('接続対象が変更されました');latest[id]['inputs'][input]=[d.data.node,d.data.index];save(latest);}catch(e){setState(()=>error='$e');}},builder:(_,candidates,rejected)=>GestureDetector(onSecondaryTap:disconnect,onLongPress:disconnect,child:Tooltip(message:'$input : ${graphInputType450(g[id],input,widget.catalog)}',child:Container(color:candidates.isNotEmpty?c.primaryContainer:null,child:Row(children:[Icon(Icons.circle,size:11,color:connected?_portColor557(graphInputType450(g[id],input,widget.catalog)??unknownPort450,c.primary):c.outline),const SizedBox(width:3),Expanded(child:Text(input,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:10)))])))));
 }
 Widget _outputPort(String id,int index,String type,ColorScheme c){
  final dot=Icon(Icons.circle,size:12,color:type==unknownPort450?c.outline:_portColor557(type,c.primary));
  return Draggable<_Port436>(data:_Port436(id,index),maxSimultaneousDrags:widget.enabled?1:0,feedback:Material(color:c.primaryContainer,child:Padding(padding:const EdgeInsets.all(5),child:Text(type))),child:Tooltip(message:'$type : $index',child:Row(mainAxisAlignment:MainAxisAlignment.end,children:[Flexible(child:Text(type,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:10))),const SizedBox(width:3),dot])));
 }
 Widget _socketEditor(Map<String,dynamic> g,String id,Map<String,dynamic> inputs,MapEntry<String,dynamic> entry){
  final options=socketOptions435(g,id,entry.key,widget.catalog);final v=entry.value;
  final (String,int)? link=isLink435(v)?((v as List)[0] as String,v[1] as int):null;
  return Row(children:[Expanded(child:DropdownButtonFormField<(String,int)>(key:ValueKey((id,entry.key,entry.value.toString())),value:options.contains(link)?link:null,isExpanded:true,decoration:InputDecoration(labelText:'${entry.key} : ${graphInputType450(g[id],entry.key,widget.catalog)}'),items:[for(final k in options)DropdownMenuItem(value:k,child:Text('${k.$1}:${k.$2} ${g[k.$1]['class_type']}${graphOutputs450(g,k.$1,widget.catalog)[k.$2]==unknownPort450?avsMessage822(context,'gui.2e66b4d6fae68419'):''}'))],onChanged:widget.enabled?(value){if(value==null)return;inputs[entry.key]=[value.$1,value.$2];save(g);}:null)),if(link!=null)IconButton(tooltip:avsMessage822(context,'gui.33620bb81b28ae3a'),onPressed:widget.enabled?(){disconnect467(g[id],entry.key,widget.catalog);save(g);}:null,icon:const Icon(Icons.link_off))]);
 }

}
class _Wires435 extends CustomPainter{
 _Wires435(this.graph,this.positions,this.color,this.catalog);final Catalog467 catalog;final Map<String,dynamic> graph;final Map<String,Offset> positions;final Color color;
 @override void paint(Canvas canvas,Size size){final p=Paint()..color=color..strokeWidth=2..style=PaintingStyle.stroke;for(final e in graph.entries){for(final input in (e.value['inputs'] as Map).entries){final v=input.value;if(!isLink435(v))continue;final link=v as List;final a=positions[link[0]],b=positions[e.key];if(a==null||b==null)continue;final row=_inputs436(e.value,catalog).indexOf(input.key);final out=graphOutputs450(graph,link[0] as String,catalog);if(row<0||(link[1] as int)<0||(link[1] as int)>=out.length)continue;p.color=_portColor557(out[link[1] as int],color);final start=a+Offset(_nodeWidth436-6,54+24.0*(link[1] as int)),end=b+Offset(6,54+24.0*row);canvas.drawPath(Path()..moveTo(start.dx,start.dy)..cubicTo(start.dx+60,start.dy,end.dx-60,end.dy,end.dx,end.dy),p);}}}
 @override bool shouldRepaint(covariant _Wires435 oldDelegate)=>true;
}

Color _portColor557(String type,Color fallback)=>switch(type){'MODEL'=>const Color(0xff9c83e5),'CLIP'=>const Color(0xffe6c65e),'VAE'=>const Color(0xffdf7777),'CONDITIONING'=>const Color(0xffe5ae64),'LATENT'=>const Color(0xffd78dbd),'IMAGE'=>const Color(0xff75b4df),'AUDIO'=>const Color(0xff72c7a1),'VIDEO'=>const Color(0xff87abd9),_=>fallback};
class _Grid557 extends CustomPainter{
 _Grid557(this.color);final Color color;
 @override void paint(Canvas canvas,Size size){final p=Paint()..color=color.withValues(alpha:.35)..strokeWidth=.6;for(double x=0;x<size.width;x+=24){canvas.drawLine(Offset(x,0),Offset(x,size.height),p);}for(double y=0;y<size.height;y+=24){canvas.drawLine(Offset(0,y),Offset(size.width,y),p);}}
 @override bool shouldRepaint(covariant _Grid557 oldDelegate)=>oldDelegate.color!=color;
}
class _Overview557 extends CustomPainter{
 _Overview557(this.positions,this.color,this.border,this.extent,this.visible);final Map<String,Offset> positions;final Color color,border;final Size extent;final Rect visible;
 @override void paint(Canvas canvas,Size size){if(positions.isEmpty)return;final sx=(size.width-12)/extent.width,sy=(size.height-12)/extent.height,scale=sx<sy?sx:sy;final p=Paint()..color=color.withValues(alpha:.55);for(final point in positions.values){canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(6+point.dx*scale,6+point.dy*scale,_nodeWidth436*scale,100*scale),const Radius.circular(2)),p);}canvas.save();canvas.clipRect(Offset.zero&size);canvas.drawRect(Rect.fromLTWH(6+visible.left*scale,6+visible.top*scale,visible.width*scale,visible.height*scale),Paint()..color=border..style=PaintingStyle.stroke..strokeWidth=1.5);canvas.restore();}
 @override bool shouldRepaint(covariant _Overview557 oldDelegate)=>true;
}
