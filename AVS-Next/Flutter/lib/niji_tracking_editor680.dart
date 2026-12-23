import 'avs_language822.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'core.dart';
import 'niji_session607.dart';
import 'puppet_document.dart';
import 'puppet_pose606.dart';

/// Drafts are independent of the source model. Only the known binding extension
/// is rewritten; other extensions, texture bytes and model nodes are retained.
class NijiTrackingDraft680 {
  NijiTrackingDraft680(this.doc){
    final s=NijiSession607(doc);
    if(s.warnings.any((w)=>w.startsWith('${NijiSession607.bindingKey}:')))throw const FormatException('Tracking extension invalid; original preserved');
    rows=(jsonDecode(jsonEncode(s.bindings)) as List).cast<Json>();
    for(final b in rows){if(!NijiSession607.supported(b)||!validTarget(b))protected[b]=jsonEncode(b);}
  }
  final PuppetDocument doc;
  late final List<Json> rows;
  final protected=Map<Json,String>.identity();
  static const types=['RatioBinding','ExpressionBinding','EventBinding','CompoundBinding'];
  static const labels={'RatioBinding':'Ratio Binding','ExpressionBinding':'Expression Binding','EventBinding':'Event Binding','CompoundBinding':'Compound Binding'};
  late final List<(int,int)> targets=_targets().toList(growable:false);
  Iterable<(int,int)> _targets() sync* {
    final ids=<int,int>{};for(final p in doc.parameters){final id=p['uuid'];if(id is int)ids[id]=(ids[id]??0)+1;}
    for(final p in doc.parameters){final id=p['uuid'];if(id is! int||ids[id]!=1)continue;for(var axis=0;axis<(p['is_vec2']==true?2:1);axis++){try{PuppetAxis606.read(p,axis);yield (id,axis);}catch(_){}}}
  }
  bool validTarget(Json b)=>b['param'] is int&&b['axis'] is int&&targets.any((t)=>t.$1==b['param']&&t.$2==b['axis']);
  Json parameter(int id)=>doc.parameters.singleWhere((p)=>p['uuid']==id);
  String label(int id,int axis){final p=parameter(id);return '${p['name']??id}${p['is_vec2']==true?(axis==0?' (X)':' (Y)'):''}';}
  PuppetAxis606 range(int id,int axis)=>PuppetAxis606.read(parameter(id),axis);
  static Json payload(String type,PuppetAxis606 ax,{bool child=false})=>{
    (child?'type':'bindingType'):type,
    if(child)'weight':1.0,
    if(type=='RatioBinding')...{'sourceType':'Blendshape','sourceName':'','inverse':false,'dampenLevel':0,'inRange':[0.0,1.0],'outRange':[ax.min,ax.max]},
    if(type=='ExpressionBinding')...{'expression':'${ax.normalized(ax.initial)}','dampenLevel':0},
    if(type=='EventBinding')...{'dampenLevel':0,'value_map':[{'type':'KeyPress','id':'','value':ax.normalized(ax.initial)}]},
    if(type=='CompoundBinding')...{'method':'WeightedSum','binding_map':[payload('RatioBinding',ax,child:true)]},
  };
  void add(int id,int axis){if(rows.length>=4096||rows.any((b)=>b['param']==id&&b['axis']==axis))return;rows.add({...payload('RatioBinding',range(id,axis)), 'param':id,'axis':axis,'name':label(id,axis)});}
  void changeType(Json b,String type,PuppetAxis606 ax,{bool child=false}){
    if(protected.containsKey(b)||!types.contains(type))return;
    final keep=child?{'weight':b['weight']??1.0}:{'name':b['name'],'param':b['param'],'axis':b['axis']};
    b..clear()..addAll(payload(type,ax,child:child))..addAll(keep);
  }
  PuppetDocument save(){
    if(rows.length>4096)throw const FormatException('Too many bindings');
    for(final b in rows){if(protected[b]==jsonEncode(b))continue;if(!validTarget(b)||!NijiSession607.supported(b))throw FormatException('Invalid binding: ${b['name']??b['param']}');}
    final bytes=Uint8List.fromList(utf8.encode(jsonEncode(rows)));
    if(bytes.length>4*1024*1024)throw const FormatException('Tracking extension too large');
    return doc.replaceTrackingExtension680(NijiSession607.bindingKey,bytes);
  }
}

Future<PuppetDocument?> showNijiTrackingEditor680(BuildContext context,PuppetDocument doc,{bool live=false,Set<int> drivenIds=const {},Map<String,double> Function()? readSignals})async{
  final NijiTrackingDraft680 draft;
  try{draft=NijiTrackingDraft680(doc);}catch(e){await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Tracking'),content:Text('$e'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close'))]));return null;}
  if(!context.mounted)return null;
  return showDialog<PuppetDocument>(context:context,builder:(_)=>_TrackingEditor680(draft:draft,live:live,drivenIds:drivenIds,readSignals:readSignals));
}
class _TrackingEditor680 extends StatefulWidget {
  const _TrackingEditor680({required this.draft,required this.live,required this.drivenIds,this.readSignals});
  final NijiTrackingDraft680 draft;
  final bool live;
  final Set<int> drivenIds;
  final Map<String,double> Function()? readSignals;
  @override State<_TrackingEditor680> createState()=>_TrackingEditor680State();
}
class _TrackingEditor680State extends State<_TrackingEditor680>{
  NijiTrackingDraft680 get d=>widget.draft;
  Map<String,double> samples={};
  String? error;
  @override void initState(){super.initState();samples=widget.readSignals?.call()??{};}
  void refresh()=>setState(()=>samples=widget.readSignals?.call()??{});
  void finish(){try{Navigator.pop(context,d.save());}catch(e){setState(()=>error='$e');}}
  Widget field(String label,dynamic value,ValueChanged<String> change,{bool number=false,int lines=1,Key? key})=>TextFormField(key:key,initialValue:'${value??''}',maxLines:lines,decoration:InputDecoration(labelText:label,isDense:true),keyboardType:number?const TextInputType.numberWithOptions(decimal:true,signed:true):TextInputType.text,onChanged:change);
  Widget number(String label,dynamic value,ValueChanged<dynamic> change)=>field(label,value,(s)=>change(double.tryParse(s)??s),number:true);
  Widget dropdown(String label,String? selected,Iterable<String> options,ValueChanged<String> change,{Map<String,String> labels=const {}})=>DropdownButtonFormField<String>(key:ValueKey('$label:$selected'),value:options.contains(selected)?selected:null,isExpanded:true,decoration:InputDecoration(labelText:label,isDense:true),items:[for(final x in options)DropdownMenuItem(value:x,child:Text(labels[x]??x,overflow:TextOverflow.ellipsis))],onChanged:(v){if(v!=null)change(v);});
  Widget range(String label,Json b,String k){final value=b[k] as List;return Row(children:[Expanded(child:number('$label Min',value[0],(v)=>value[0]=v)),const SizedBox(width:6),Expanded(child:number('$label Max',value[1],(v)=>value[1]=v))]);}
  Widget card(Json b,PuppetAxis606 ax,{bool child=false,int depth=0,VoidCallback? remove}){
    final type=b[child?'type':'bindingType'] as String;
    return Card(key:ObjectKey(b),margin:const EdgeInsets.symmetric(vertical:3),child:ExpansionTile(maintainState:true,initiallyExpanded:!child,title:Text(child?(NijiTrackingDraft680.labels[type]??type):'${b['name']??'Parameter'}'),trailing:PopupMenuButton<String>(tooltip:'Binding settings',onSelected:(v){if(v=='delete'){remove?.call();return;}if(v==type)return;setState(()=>d.changeType(b,v,ax,child:child));},itemBuilder:(_)=>[for(final t in NijiTrackingDraft680.types)if(t!='CompoundBinding'||depth<8)PopupMenuItem(value:t,child:Text(NijiTrackingDraft680.labels[t]!)),if(remove!=null)const PopupMenuItem(value:'delete',child:Text('Remove'))],icon:const Icon(Icons.more_vert)),children:[
      Padding(key:ValueKey(type),padding:const EdgeInsets.fromLTRB(10,0,10,10),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Text(NijiTrackingDraft680.labels[type]??type),
        if(child)number('Weight',b['weight'],(v)=>b['weight']=v),
        if(type=='RatioBinding')...[
          dropdown('Source Type',b['sourceType'] as String?,NijiSession607.sourceTypes,(v)=>setState(()=>b['sourceType']=v)),
          field('Tracking Source',b['sourceName'],(v)=>b['sourceName']=v,key:ValueKey('source:${b['sourceName']}')), 
          if(samples.isNotEmpty)PopupMenuButton<String>(tooltip:'Choose detected source',itemBuilder:(_)=>[for(final k in samples.keys.take(256))PopupMenuItem(value:k,child:Text(k))],onSelected:(k){final i=k.indexOf(':');if(i<1)return;setState((){b['sourceType']=k.substring(0,i);b['sourceName']=k.substring(i+1);});},child:const Text('Detected sources ▾')),
          CheckboxListTile(dense:true,contentPadding:EdgeInsets.zero,title:const Text('Inverse'),value:b['inverse']==true,onChanged:(v)=>setState(()=>b['inverse']=v==true)),
          range('In Range',b,'inRange'),range('Out Range',b,'outRange'),
        ],
        if(type=='ExpressionBinding')field('Expression',b['expression'],(v)=>b['expression']=v,lines:3),
        if(type!='CompoundBinding')...[
          Text('Dampen: ${b['dampenLevel']??0}'),Slider(min:0,max:10,divisions:10,value:((b['dampenLevel'] as num?)??0).clamp(0,10).toDouble(),onChanged:(v)=>setState(()=>b['dampenLevel']=v.round())),
        ],
        if(type=='EventBinding')...[
          for(final item in (b['value_map'] as List).cast<Json>())Row(key:ObjectKey(item),children:[Expanded(child:field('KeyPress (A–Z / empty)',item['id'],(v)=>item['id']=v.toUpperCase())),const SizedBox(width:6),Expanded(child:number('Value (0–1)',item['value'],(v)=>item['value']=v)),IconButton(tooltip:'Remove event',onPressed:()=>setState(()=>(b['value_map'] as List).remove(item)),icon:const Icon(Icons.close))]),
          TextButton.icon(onPressed:(b['value_map'] as List).length>=256?null:()=>setState(()=>(b['value_map'] as List).add({'type':'KeyPress','id':'','value':0.0})),icon:const Icon(Icons.add),label:const Text('Add Event')),
        ],
        if(type=='CompoundBinding')...[
          dropdown('Method',b['method'] as String?,NijiSession607.compoundMethods,(v)=>setState(()=>b['method']=v),labels:const {'WeightedSum':'Weighted Sum','WeightedMul':'Weighted Multiply','Ordered':'Ordered'}),
          for(final item in (b['binding_map'] as List).cast<Json>())card(item,ax,child:true,depth:depth+1,remove:()=>setState(()=>(b['binding_map'] as List).remove(item))),
          TextButton.icon(onPressed:depth>=8||(b['binding_map'] as List).length>=256?null:()=>setState(()=>(b['binding_map'] as List).add(NijiTrackingDraft680.payload('RatioBinding',ax,child:true))),icon:const Icon(Icons.add),label:const Text('Add Binding')),
        ],
      ]))
    ]));
  }
  @override Widget build(BuildContext context)=>AlertDialog(title:Row(children:[const Expanded(child:Text('Tracking')),IconButton(tooltip:'Refresh sources',onPressed:refresh,icon:const Icon(Icons.refresh)),IconButton(tooltip:widget.live?'Apply to session':'Save to model',onPressed:finish,icon:const Icon(Icons.save_outlined))]),content:SizedBox(width:540,height:540,child:Column(children:[
    if(error!=null)Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error)),
    Text(widget.live?avsMessage822(context,'gui.66f230484215e146'):avsMessage822(context,'gui.e7ec3ea6dee14d42')),
    Expanded(child:ListView(children:[
      for(final t in d.targets)if(!widget.drivenIds.contains(t.$1)&&!d.rows.any((b)=>b['param']==t.$1&&b['axis']==t.$2))ListTile(dense:true,title:Text(d.label(t.$1,t.$2)),trailing:IconButton(tooltip:'Add Binding',onPressed:()=>setState(()=>d.add(t.$1,t.$2)),icon:const Icon(Icons.add))),
      for(final b in d.rows)if(d.protected.containsKey(b)||widget.drivenIds.contains(b['param']))ListTile(key:ObjectKey(b),title:Text('${b['name']??b['param']}'),subtitle:const Text('Unsupported / driven binding — preserved'))else card(b,d.range(b['param'] as int,b['axis'] as int),remove:()=>setState(()=>d.rows.remove(b))),
    ])),
  ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Cancel')),FilledButton(onPressed:finish,child:Text(widget.live?'Apply':'Save'))]);
}
