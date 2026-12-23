import 'avs_language822.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_selector/file_selector.dart';
import 'platform/portable_data.dart';
import 'workflow_canvas435.dart';

// Presets are data, not runtime admission or approval. Never download or
// execute a custom node when loading a preset. The normal executor rechecks it.
const presetFamilies468=['画像・動画・その他','ACE-Step 1.5','MiniMax-Music3','YuE2','MuLa Labs / HeartMuLa','Stable Audio（環境音・効果音）'];
const presetByteLimit468=4*1024*1024;
class WorkflowPreset468 {
 const WorkflowPreset468(this.name,this.family,this.graph,this.module,this.mode,this.edge,this.mixedEdge,this.node,this.prompt);
 final String name,family,graph,module,mode,node,prompt;
 final int edge,mixedEdge;
 factory WorkflowPreset468.parse(Object? raw){
  if(raw is! Map||raw['schema']!=1)throw const FormatException('プリセット形式不正');
  String field(String key,int limit){final v=raw[key];if(v is! String||v.length>limit||v.contains('\u0000'))throw FormatException('プリセット項目不正: $key');return v;}
  final name=field('name',100).trim(),family=field('family',100),mode=field('mode',10),module=field('module',80),graph=field('graph',2000000),node=field('node',100),prompt=field('prompt',2000),edge=raw['edge'],mixed=raw['mixedEdge'];
  if(name.isEmpty||!presetFamilies468.contains(family)||!['rgb','numpy','torch'].contains(mode)||![256,512,1024].contains(edge)||![128,512].contains(mixed))throw const FormatException('プリセット設定不正');
  final parsed=parseGraph435(graph);if(parsed.isEmpty)throw const FormatException('空のワークフロー');checkGraph435(parsed);
  return WorkflowPreset468(name,family,jsonEncode(parsed),module,mode,edge as int,mixed as int,node,prompt);
 }
 Map<String,dynamic> toJson()=>{'schema':1,'name':name,'family':family,'graph':graph,'module':module,'mode':mode,'edge':edge,'mixedEdge':mixedEdge,'node':node,'prompt':prompt};
}
class WorkflowPresetStore468 {
 const WorkflowPresetStore468(this.directory);
 final Directory directory;
 Future<List<(File,WorkflowPreset468)>> list()async{
  if(!await directory.exists())return [];
  final result=<(File,WorkflowPreset468)>[];
  await for(final f in directory.list(followLinks:false)){
   if(f is! File||!f.path.endsWith('.avspreset.json'))continue;
   if(await f.length()>presetByteLimit468)throw FormatException('プリセット容量超過: ${f.uri.pathSegments.last}');
   result.add((f,WorkflowPreset468.parse(jsonDecode(await f.readAsString()))));
  }
  result.sort((a,b)=>a.$2.name.compareTo(b.$2.name));return result;
 }
 Future<void> save(WorkflowPreset468 value)async{
  final checked=WorkflowPreset468.parse(value.toJson()),bytes=utf8.encode(jsonEncode(checked.toJson()));
  if(bytes.length>presetByteLimit468)throw const FormatException('プリセット容量超過');
  await directory.create(recursive:true);
  // Unique directory allocation prevents two dock copies from overwriting.
  final temp=await directory.createTemp('.pending-');
  try{final file=File('${temp.path}/preset');await file.writeAsBytes(bytes,flush:true);await file.rename('${directory.path}/${temp.uri.pathSegments.where((v)=>v.isNotEmpty).last}.avspreset.json');}
  finally{await temp.delete(recursive:true);}
 }
 Future<void> remove(File file)async{
  if(file.parent.absolute.path!=directory.absolute.path||!file.path.endsWith('.avspreset.json')||await FileSystemEntity.type(file.path,followLinks:false)!=FileSystemEntityType.file)throw const FormatException('プリセット削除対象不正');
  await file.delete();
 }
}
// The preset manager is a transient dialog owned by the node dock, not a dock.
class WorkflowPresetDialog469 extends StatefulWidget {
 const WorkflowPresetDialog469({super.key,required this.canEdit,required this.capture,this.storeOverride});
 final bool Function() canEdit;
 final WorkflowPreset468 Function(String,String) capture;
 final WorkflowPresetStore468? storeOverride;
 @override State<WorkflowPresetDialog469> createState()=>_WorkflowPresetDialog469State();
}
class _WorkflowPresetDialog469State extends State<WorkflowPresetDialog469>{
 bool busy=false;String error='';List<(File,WorkflowPreset468)> entries=[];
 Future<WorkflowPresetStore468> store()async=>widget.storeOverride??WorkflowPresetStore468(Directory('${(await portableDataRoot()).path}/ComfyPresets'));
 @override void initState(){super.initState();action(()async{},readOnly:true);}
 Future<void> refresh()async{try{final rows=await (await store()).list();if(mounted)setState(()=>entries=rows);}catch(e){if(mounted)setState(()=>error='$e');}}
 Future<void> action(Future<void> Function() f,{bool readOnly=false})async{if(busy||(!readOnly&&!widget.canEdit()))return;setState((){busy=true;error='';});try{await f();await refresh();}catch(e){if(mounted)setState(()=>error='$e');}finally{if(mounted)setState(()=>busy=false);}}
 Future<void> add({required bool fromFile})async{
  String? imported;String suggested='ワークフロー';
  if(fromFile){final f=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'ComfyUI API JSON',extensions:['json'],uniformTypeIdentifiers:['public.json'])]);if(f==null)return;if(await f.length()>presetByteLimit468)throw const FormatException('ワークフロー容量超過');imported=jsonEncode(parseGraph435(await f.readAsString()));suggested=f.name;}
  if(!mounted||!widget.canEdit())return;
  var name=suggested,family=presetFamilies468.first;
  final accept=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,local)=>AlertDialog(scrollable:true,title: Text(avsMessage822(context,'gui.8bd15adad2daec0e')),content:Column(mainAxisSize:MainAxisSize.min,children:[TextFormField(initialValue:name,onChanged:(v)=>name=v,maxLength:100,decoration: InputDecoration(labelText:avsMessage822(context,'gui.d6aefeaa394a723e'))),DropdownButtonFormField<String>(isExpanded:true,value:family,items:[for(final f in presetFamilies468)DropdownMenuItem(value:f,child:Text(f,overflow:TextOverflow.ellipsis))],onChanged:(v){if(v!=null)local(()=>family=v);}), Text(avsMessage822(context,'gui.124fc654f2be049c'))]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.cec338903a16e857')))])));
   if(accept!=true||!mounted||!widget.canEdit())return;
   final p=imported==null?widget.capture(name,family):WorkflowPreset468(name,family,imported,'','rgb',256,128,'','');
   final target=await store();if(!mounted||!widget.canEdit())return;await target.save(p);
 }
 @override Widget build(BuildContext context)=>PopScope(canPop:!busy,child:Dialog(insetPadding:const EdgeInsets.all(12),child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:640,maxHeight:560),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
  Padding(padding:const EdgeInsets.fromLTRB(16,8,8,4),child:Row(children:[Expanded(child:Text(avsMessage822(context,'gui.536c60557f55d380'),style:Theme.of(context).textTheme.titleLarge)),IconButton(onPressed:busy?null:()=>Navigator.of(context).pop(),icon:const Icon(Icons.close),tooltip:avsMessage822(context,'gui.603bc62f3f34e958'))])),
  if(busy)const LinearProgressIndicator(),
  Expanded(child:ListView(padding:const EdgeInsets.all(12),children:[
    Text(avsMessage822(context,'gui.2b34bf04a345a573')),
   Wrap(spacing:4,children:[TextButton.icon(onPressed:widget.canEdit()&&!busy?()=>action(()=>add(fromFile:false)):null,icon:const Icon(Icons.save_outlined),label: Text(avsMessage822(context,'gui.35eedb321d070d32'))),TextButton.icon(onPressed:widget.canEdit()&&!busy?()=>action(()=>add(fromFile:true)):null,icon:const Icon(Icons.file_open),label: Text(avsMessage822(context,'gui.3ad7019927e8d09c'))),IconButton(onPressed:busy?null:()=>action(()async{},readOnly:true),icon:const Icon(Icons.refresh),tooltip:avsMessage822(context,'gui.a7b4340659f3db38'))]),
   if(error.isNotEmpty)Text(error,style:TextStyle(color:Theme.of(context).colorScheme.error)),
   if(entries.isEmpty&&!busy&&error.isEmpty) Text(avsMessage822(context,'gui.80bf4717b2f0863c')),
   for(final entry in entries)ListTile(title:Text(entry.$2.name),subtitle:Text(entry.$2.family),onTap:widget.canEdit()&&!busy?(){if(widget.canEdit())Navigator.of(context).pop(entry.$2);}:null,trailing:IconButton(tooltip:avsMessage822(context,'gui.d5422ce56f400206'),icon:const Icon(Icons.delete_outline),onPressed:widget.canEdit()&&!busy?()=>action(()async{final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(avsFormat822(context,'format.cf45fdd5bb663ff4',{'v1': (entry.$2.name).toString()})),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.8deafb711f09a3a2')))]));if(ok!=true||!mounted||!widget.canEdit())return;final target=await store();if(mounted&&widget.canEdit())await target.remove(entry.$1);}):null)),
  ])),
 ]))));
}
