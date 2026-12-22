part of 'workflow_canvas435.dart';

// Explicit frontend widget order for the supported core subset. Unknown nodes,
// bypass/mute, dynamically converted widgets and seed automation are not guessed.
const _visualFields558=<String,List<String>>{
 'CheckpointLoaderSimple':['ckpt_name'],'CLIPTextEncode':['text'],
 'EmptyLatentImage':['width','height','batch_size'],
 'KSampler':['seed','@seed_control','steps','cfg','sampler_name','scheduler','denoise'],
 'VAEDecode':[],'SaveImage':['filename_prefix'],'ImageInvert':[],
 'ImageRotate':['rotation'],'ImageFlip':['flip_method'],
 'ImageScale':['upscale_method','width','height','crop'],'ImageScaleBy':['upscale_method','scale_by'],
};
(Map<String,dynamic>,Map<String,Offset>) decodeComfyVisual558(String text){
 if(text.length>4000000)throw const FormatException('画面形式容量上限');
 final raw=jsonDecode(text);
 if(raw is! Map||raw['version']!=0.4||raw['nodes'] is! List||raw['links'] is! List)throw const FormatException('ComfyUI 0.4 画面形式のみ対応');
 if(raw['groups'] is List&&(raw['groups'] as List).isNotEmpty||raw['reroutes'] is List&&(raw['reroutes'] as List).isNotEmpty||raw['definitions']!=null)throw const FormatException('グループ・リルート・サブグラフは公式GUIで開いてください');
 final nodes=raw['nodes'] as List,links=raw['links'] as List;
 if(nodes.length>128||links.length>2048)throw const FormatException('ノード・接続数上限');
 final graph=<String,dynamic>{},positions=<String,Offset>{},slots=<String,List<String>>{},wanted=<String,List<Object?>>{};
 for(final n in nodes){
  if(n is! Map||n['id'] is! int||n['id']<=0||n['type'] is! String||n['mode']!=0||n['pos'] is! List||(n['pos'] as List).length!=2)throw const FormatException('ノード形式・モード非対応');
  final id=n['id'].toString(),type=n['type'] as String,fields=_visualFields558[type];
  if(fields==null||graph.containsKey(id))throw FormatException('未対応または重複ノード: $type');
  final pos=n['pos'] as List;if(pos.any((v)=>v is! num||!v.isFinite||v.abs()>30000))throw const FormatException('座標不正');
  positions[id]=Offset((pos[0] as num).toDouble(),(pos[1] as num).toDouble());
  final widgets=n['widgets_values']??const [];if(widgets is! List||widgets.length!=fields.length)throw FormatException('ウィジェット形式非対応: $type');
  final inputs=Map<String,dynamic>.of(workflowTemplates435[type]!);
  for(var i=0;i<fields.length;i++){final key=fields[i],value=widgets[i];if(key=='@seed_control'){if(value!='fixed')throw const FormatException('seed自動変更は公式GUIで使用してください');continue;}final base=inputs[key];if(base is String&&value is! String||base is int&&value is! int||base is double&&(value is! num||!value.isFinite))throw FormatException('値の型不一致: $type/$key');inputs[key]=value;}
  final ports=n['inputs']??const [];if(ports is! List)throw const FormatException('入力端子不正');
  final names=<String>[],ids=<Object?>[];
  for(final port in ports){if(port is! Map||port['name'] is! String||port['widget']!=null)throw const FormatException('変換ウィジェット非対応');final key=port['name'] as String;if(!inputs.containsKey(key)||socketTypes435[key]==null||names.contains(key)||port['type']!=socketTypes435[key]||port['link']!=null&&port['link'] is! int)throw const FormatException('端子形式不一致');names.add(key);ids.add(port['link']);}
  if(inputs.keys.where(socketTypes435.containsKey).any((k)=>!names.contains(k)))throw const FormatException('必要端子不足');
  slots[id]=names;wanted[id]=ids;graph[id]={'class_type':type,'inputs':inputs};
 }
 final used=<int>{};
 for(final l in links){if(l is! List||l.length!=6||l.take(5).any((v)=>v is! int)||!used.add(l[0] as int))throw const FormatException('リンク形式不正');final from=l[1].toString(),to=l[3].toString(),out=l[2] as int,slot=l[4] as int;if(!graph.containsKey(from)||!graph.containsKey(to)||slot<0||slot>=slots[to]!.length||wanted[to]![slot]!=l[0])throw const FormatException('リンク参照不一致');final types=outputs435[graph[from]['class_type']]!,key=slots[to]![slot];if(out<0||out>=types.length||types[out]!=socketTypes435[key]||l[5]!=types[out])throw const FormatException('リンク型不一致');graph[to]['inputs'][key]=[from,out];}
 for(final e in wanted.entries){for(var i=0;i<e.value.length;i++){if(e.value[i]!=null&&!isLink435(graph[e.key]['inputs'][slots[e.key]![i]]))throw const FormatException('欠落リンク');}}
 if(positions.isNotEmpty){final minX=positions.values.map((p)=>p.dx).reduce((a,b)=>a<b?a:b),minY=positions.values.map((p)=>p.dy).reduce((a,b)=>a<b?a:b);for(final id in positions.keys.toList()){final p=positions[id]!-Offset(minX,minY)+const Offset(24,24);if(p.dx>30000||p.dy>30000)throw const FormatException('座標範囲上限');positions[id]=p;}}
 checkGraph435(graph);return (graph,positions);
}
String encodeComfyVisual558(Map<String,dynamic> graph,Map<String,Offset> positions){
 checkGraph435(graph);if(graph.length>128)throw const FormatException('最大128ノード');
 final ids=<String,int>{};var serial=0;for(final id in graph.keys){ids[id]=++serial;}
 final nodes=<Map<String,dynamic>>[],links=<List<dynamic>>[],byId=<String,Map<String,dynamic>>{};
 for(final e in graph.entries){final n=e.value,type=n['class_type'] as String,fields=_visualFields558[type],inputs=n['inputs'] as Map;
  if(fields==null||inputs.keys.toSet().difference(workflowTemplates435[type]!.keys.toSet()).isNotEmpty||workflowTemplates435[type]!.keys.any((k)=>!inputs.containsKey(k)))throw FormatException('画面形式非対応: $type');
  final pos=positions[e.key]??const Offset(24,24);if(!pos.isFinite||pos.dx.abs()>30000||pos.dy.abs()>30000)throw const FormatException('座標不正');
  final ports=<Map<String,dynamic>>[for(final k in inputs.keys)if(socketTypes435.containsKey(k)){'name':k,'type':socketTypes435[k],'link':null}];
  final outs=<Map<String,dynamic>>[for(final t in outputs435[type]!){'name':t,'type':t,'links':<int>[]}];
  final row=<String,dynamic>{'id':ids[e.key],'type':type,'pos':[pos.dx,pos.dy],'size':[236,100+38*fields.length],'flags':<String,dynamic>{},'order':nodes.length,'mode':0,'inputs':ports,'outputs':outs,'properties':{'Node name for S&R':type},'widgets_values':[for(final k in fields)k=='@seed_control'?'fixed':inputs[k]]};nodes.add(row);byId[e.key]=row;
 }
 for(final e in graph.entries){final inputs=e.value['inputs'] as Map,ports=byId[e.key]!['inputs'] as List;for(var slot=0;slot<ports.length;slot++){final port=ports[slot] as Map,l=inputs[port['name']];if(l==null)continue;if(!isLink435(l))throw const FormatException('入力端子値不正');final from=l[0] as String,out=l[1] as int,number=links.length+1;port['link']=number;final source=(byId[from]!['outputs'] as List)[out] as Map;(source['links'] as List).add(number);links.add([number,ids[from],out,ids[e.key],slot,port['type']]);}}
 final text=const JsonEncoder.withIndent('  ').convert({'last_node_id':serial,'last_link_id':links.length,'nodes':nodes,'links':links,'groups':[],'config':{},'extra':{},'version':0.4});decodeComfyVisual558(text);return text;
}
