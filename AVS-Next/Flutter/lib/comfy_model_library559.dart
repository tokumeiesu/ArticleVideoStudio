import 'avs_language822.dart';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'environment_tasks.dart';
import 'platform/native_library.dart' as platform;

// Physical folders from the supplied upstream folder_paths.py, including aliases.
const modelCategories559=['checkpoints','configs','loras','vae','text_encoders','clip','diffusion_models','unet','clip_vision','style_models','embeddings','diffusers','vae_approx','controlnet','t2i_adapter','gligen','upscale_models','latent_upscale_models','hypernetworks','photomaker','classifiers','model_patches','audio_encoders','background_removal','frame_interpolation','geometry_estimation','optical_flow','detection'];
const modelTask559='ai.comfy.library559';
const _extensions559=['safetensors','ckpt','pt','pt2','bin','pth','pkl','sft','gguf','onnx','yaml','yml','json','txt','model','tflite','vvm','aivmx','index','npz','npy','h5','msgpack','pb','tiktoken','vocab','merges'];
bool modelSegment559(String s)=>s.isNotEmpty&&s!='.'&&s!='..'&&!s.startsWith('.')&&!s.endsWith('.')&&!s.endsWith(' ')&&!s.contains(RegExp(r'[\\/:*?"<>|\x00-\x1f]'))&&!RegExp(r'^(CON|PRN|AUX|NUL|COM[1-9¹²³]|LPT[1-9¹²³])$',caseSensitive:false).hasMatch(s.split('.').first);
bool modelName559(String name)=>modelSegment559(name)&&name.contains('.')&&_extensions559.contains(name.split('.').last.toLowerCase());
String _join559(String a,String b)=>'$a${Platform.pathSeparator}$b';
String _fold559(String p)=>platform.nativePathCaseInsensitive?p.replaceAll('\\','/').toLowerCase():p;
class ModelFile559{
 const ModelFile559(this.source,this.relative,this.file,this.size,this.modified);
 final String source,relative;final File file;final int size;final DateTime modified;
 String get category=>parked&&relative.split('/').length>1?relative.split('/')[1]:relative.split('/').first;
 bool get shared=>source=='ComfyUI';
 bool get parked=>source=='退避済み';
 String get name=>relative.split('/').last;
}
class ModelInventory559{
 const ModelInventory559(this.rows,this.issues);final List<ModelFile559> rows;final List<String> issues;
}
class ModelStore559{
 ModelStore559(this.base,{required this.mobile});final Directory base;final bool mobile;
 Directory get parent=>Directory(_join559(mobile?base.path:_join559(base.path,'private-python-v1'),'comfy-models-v1'));
 Directory get shared=>Directory(_join559(parent.path,'models'));
 Directory get parked=>Directory(_join559(parent.path,'library-parked559'));
 Future<void> _dir(Directory d,{bool create=false})async{
  final t=await FileSystemEntity.type(d.path,followLinks:false);
  if(t==FileSystemEntityType.notFound&&create){await _dir(d.parent,create:true);await d.create();}
  if(await FileSystemEntity.type(d.path,followLinks:false)!=FileSystemEntityType.directory||_fold559(await d.resolveSymbolicLinks())!=_fold559(d.absolute.path))throw StateError('リンクまたは不正な保管庫: ${d.path}');
 }
 Future<File> _target(Directory root,String relative,{bool create=false})async{
  final parts=relative.split('/');if(parts.length<2||!parts.every(modelSegment559))throw const FormatException('モデルパス不正');
  await _dir(root,create:create);var dir=root;
  for(final part in parts.take(parts.length-1)){dir=Directory(_join559(dir.path,part));await _dir(dir,create:create);}
  final f=File(_join559(dir.path,parts.last)),t=await FileSystemEntity.type(f.path,followLinks:false);
  if(t!=FileSystemEntityType.notFound&&(t!=FileSystemEntityType.file||_fold559(await f.resolveSymbolicLinks())!=_fold559(f.absolute.path)))throw StateError('リンクまたは不正なモデル');return f;
 }
 Future<ModelInventory559> inventory()async{
  final rows=<ModelFile559>[],issues=<String>[];
  final roots=<String,Directory>{'ComfyUI':shared,'退避済み':parked,'AVS / モデル':Directory(_join559(base.path,'models')),
   for(final p in ['llama/bundled274','whisper/bundled272','diffusion/bundled289','voicevox/bundled275','aivis-models'])'AVS / $p':Directory(_join559(base.path,p.replaceAll('/',Platform.pathSeparator)))};
  Future<void> scan(String source,Directory dir,String prefix)async{
   try{await _dir(dir);await for(final entry in dir.list(followLinks:false)){
     final name=entry.path.split(Platform.pathSeparator).last;if(!modelSegment559(name))continue;
     final rel=prefix.isEmpty?name:'$prefix/$name';final type=await FileSystemEntity.type(entry.path,followLinks:false);
     if(type==FileSystemEntityType.directory){await scan(source,Directory(entry.path),rel);continue;}
     if(type!=FileSystemEntityType.file){issues.add('$source/$rel: リンク・特殊ファイルを除外');continue;}
     if(!modelName559(name)&&!(source=='ComfyUI'&&rel.startsWith('classifiers/')&&!name.contains('.'))&&!(source=='退避済み'&&rel.contains('/classifiers/')&&!name.contains('.')))continue;
     final f=File(entry.path);if(_fold559(await f.resolveSymbolicLinks())!=_fold559(f.absolute.path)){issues.add('$source/$rel: リンクを除外');continue;}
     final stat=await f.stat();if(stat.type==FileSystemEntityType.file)rows.add(ModelFile559(source,rel,f,stat.size,stat.modified));
   }}catch(e){issues.add('$source/$prefix: $e');}
  }
  for(final e in roots.entries){if(await FileSystemEntity.type(e.value.path,followLinks:false)!=FileSystemEntityType.notFound)await scan(e.key,e.value,'');}
  rows.sort((a,b)=>('${a.source}/${a.relative}').compareTo('${b.source}/${b.relative}'));return ModelInventory559(rows,issues);
 }
 Future<void> _same(ModelFile559 row)async{
  if(row.shared||row.parked){final f=await _target(row.shared?shared:parked,row.relative);if(_fold559(f.path)!=_fold559(row.file.path))throw StateError('モデルパス変更');}
  final stat=await row.file.stat();if(await FileSystemEntity.type(row.file.path,followLinks:false)!=FileSystemEntityType.file||_fold559(await row.file.resolveSymbolicLinks())!=_fold559(row.file.absolute.path)||stat.size!=row.size||stat.modified!=row.modified)throw StateError('モデルが変更されました。更新してください');
 }
 Future<String> digest(ModelFile559 row)async{await _same(row);final h=await sha256.bind(row.file.openRead()).first;await _same(row);return h.toString();}
 Future<void> importFile(XFile source,String category,String name,void Function() check,void Function(String) report)async{
  final names=name.split('/');if(!modelSegment559(category)||!names.every(modelSegment559)||!modelName559(names.last)&&!(category=='classifiers'&&!names.last.contains('.')))throw const FormatException('モデル名・形式不正');
  final size=await source.length();if(size<=0)throw const FormatException('空のモデル');
  final target=await _target(shared,'$category/$name',create:true);if(await target.exists())throw StateError('既存モデルは上書きしません');
  final stageRoot=Directory(_join559(shared.parent.path,'library-staging559'));await _dir(stageRoot,create:true);final stage=await stageRoot.createTemp('import-');
  try{final part=File(_join559(stage.path,'model.part'));final out=await part.open(mode:FileMode.write);var count=0,last=0;try{await for(final data in source.openRead()){check();count+=data.length;if(count>size)throw StateError('入力ファイルが変更されました');await out.writeFrom(data);if(count-last>=64*1024*1024){last=count;report('${count~/1048576} / ${size~/1048576} MiB');}}await out.flush();}finally{await out.close();}
   check();if(count!=size||await source.length()!=size||await part.length()!=size)throw StateError('モデル容量不一致');
   final current=await _target(shared,'$category/$name');check();if(await FileSystemEntity.type(current.path,followLinks:false)!=FileSystemEntityType.notFound)throw StateError('同名モデルが存在します');await part.rename(current.path);
  }finally{await stage.delete(recursive:true);}
 }
 Future<void> relocate(ModelFile559 row,String category,String name,void Function() check)async{
  if(!row.shared||!modelSegment559(category)||!modelName559(name)&&!(category=='classifiers'&&modelSegment559(name)&&!name.contains('.')))throw const FormatException('変更先不正');
  await _same(row);final target=await _target(shared,'$category/$name',create:true);await _same(row);check();
  if(_fold559(target.path)==_fold559(row.file.path))return;
  if(await FileSystemEntity.type(target.path,followLinks:false)!=FileSystemEntityType.notFound)throw StateError('同名モデルが存在します');await row.file.rename(target.path);
 }
 Future<void> park(ModelFile559 row,void Function() check)async{
  if(!row.shared)throw StateError('共通保管庫のみ変更可能');await _same(row);await _dir(parked,create:true);final bucket=await parked.createTemp('park-');
  try{final target=await _target(parked,'${bucket.path.split(Platform.pathSeparator).last}/${row.relative}',create:true);await _same(row);check();if(await target.exists())throw StateError('退避先競合');await row.file.rename(target.path);}catch(_){if(await bucket.exists()&&await bucket.list(recursive:true).where((v)=>v is File).isEmpty)await bucket.delete(recursive:true);rethrow;}
 }
 Future<void> restore(ModelFile559 row,void Function() check)async{
  if(!row.parked)throw StateError('退避済みモデルのみ復元可能');final path=row.relative.split('/');if(path.length<3||!path.first.startsWith('park-'))throw const FormatException('退避情報不正');
  await _same(row);final target=await _target(shared,path.skip(1).join('/'),create:true);await _same(row);check();if(await FileSystemEntity.type(target.path,followLinks:false)!=FileSystemEntityType.notFound)throw StateError('同名モデルが存在します');await row.file.rename(target.path);
 }
}

class ComfyModelLibrary559 extends StatefulWidget{
 const ComfyModelLibrary559({super.key,required this.enabled,required this.canMutate,this.acquire});
 final bool enabled;final bool Function() canMutate;final Future<void> Function(Map<String,dynamic>)? acquire;
 @override State<ComfyModelLibrary559> createState()=>_ComfyModelLibrary559State();
}
class _ComfyModelLibrary559State extends State<ComfyModelLibrary559>{
 ModelStore559? store;ModelInventory559 inventory=const ModelInventory559([],[]);bool busy=false;String status='',query='',category='すべて';int page=0;
 bool get editable=>widget.enabled&&widget.canMutate()&&!busy;
 @override void initState(){super.initState();refresh();}
 Future<void> refresh()async{if(busy)return;setState(()=>busy=true);try{final root=await platform.applicationDataRoot();await root.create(recursive:true);final s=ModelStore559(Directory(_join559(await root.resolveSymbolicLinks(),'ai-runtime')),mobile:platform.bundledWorkflowSupported);final value=await s.inventory();if(mounted)setState((){store=s;inventory=value;status='${value.rows.length} ファイル';page=0;});}catch(e){if(mounted)setState(()=>status='$e');}finally{if(mounted)setState(()=>busy=false);}}
 Future<void> change(Future<void> Function(void Function(),void Function(String)) work)async{
  if(!editable)return;setState(()=>busy=true);
  try{final result=await environmentTasks.run<bool>(modelTask559,(report)async{var cancel=false;environmentTasks.setCancellation(modelTask559,()=>cancel=true);void check(){if(cancel)throw StateError('中断');}try{await work(check,report);check();return true;}finally{environmentTasks.setCancellation(modelTask559,null);}},readyMessage:'モデルファイル操作完了（推論未検証）');if(mounted)setState(()=>status=result==true?'操作完了':'中断（完了済みファイルは保持）');}catch(e){if(mounted)setState(()=>status='$e');}finally{if(mounted)setState(()=>busy=false);}
  if(mounted){final old=status;await refresh();if(mounted)setState(()=>status='$old / ${inventory.rows.length} ファイル');}
 }
 Future<String?> chooseCategory()async=>showDialog<String>(context:context,builder:(ctx)=>SimpleDialog(title: Text(avsMessage822(context,'gui.f75e1162ab48937f')),children:[for(final c in {...modelCategories559,...inventory.rows.where((r)=>r.shared).map((r)=>r.category)})SimpleDialogOption(onPressed:()=>Navigator.pop(ctx,c),child:Text(c))]));
 Future<void> importLocal()async{
  final s=store;if(s==null||!editable)return;final cat=await chooseCategory();if(cat==null||!mounted||!editable)return;
  List<XFile> files;try{files=await openFiles();}catch(e){if(mounted)setState(()=>status='$e');return;}if(!mounted||files.isEmpty||!editable)return;
  final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(avsFormat822(context,'format.b36983074444a1df',{'v1': (cat).toString(), 'v2': (files.length).toString()})),content: Text(avsMessage822(context,'gui.96d890b1e8283580')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.32074c0768c6e907')))]));if(!mounted||yes!=true||!editable)return;
  await change((check,report)async{for(final f in files){check();await s.importFile(f,cat,f.name,check,report);}});
 }
 Future<void> importFolder()async{
  final s=store;if(s==null||!editable)return;final cat=await chooseCategory();if(cat==null||!mounted||!editable)return;
  try{final chosen=await getDirectoryPath();if(chosen==null||!mounted||!editable)return;
   final directory=Directory(await Directory(chosen).resolveSymbolicLinks()),name=directory.path.split(Platform.pathSeparator).last;
   if(!modelSegment559(name))throw const FormatException('フォルダー名不正');final files=<(XFile,String)>[];
   Future<void> scan(Directory dir,String prefix)async{await for(final entry in dir.list(followLinks:false)){
    final part=entry.path.split(Platform.pathSeparator).last;if(!modelSegment559(part))continue;final path='$prefix/$part',kind=await FileSystemEntity.type(entry.path,followLinks:false);
    if(kind!=FileSystemEntityType.file&&kind!=FileSystemEntityType.directory)throw StateError('リンク・特殊ファイルを含むフォルダーは取り込めません');
    if(_fold559(await entry.resolveSymbolicLinks())!=_fold559(entry.absolute.path))throw StateError('リンクを含むフォルダーは取り込めません');
    if(kind==FileSystemEntityType.directory){await scan(Directory(entry.path),path);}else if(modelName559(part)||cat=='classifiers'&&!part.contains('.')){files.add((XFile(entry.path),path));}
   }}
   await scan(directory,name);if(!mounted||!editable)return;if(files.isEmpty)throw StateError('対応モデルファイルなし');
   final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(avsFormat822(context,'format.d41b934eb0944199',{'v1': (cat).toString(), 'v2': (name).toString(), 'v3': (files.length).toString()})),content: Text(avsMessage822(context,'gui.32ed6c0896cd8164')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.32074c0768c6e907')))]));
   if(!mounted||yes!=true||!editable)return;await change((check,report)async{for(final row in files){check();await s.importFile(row.$1,cat,row.$2,check,report);}});
  }catch(e){if(mounted)setState(()=>status='$e');}
 }
 Future<void> download()async{
  if(!editable||widget.acquire==null)return;final cat=await chooseCategory();if(cat==null||!mounted||!editable)return;var url='',name='',sha='';
  final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(avsFormat822(context,'format.1646a2b19dafe442',{'v1': (cat).toString()})),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[TextField(onChanged:(v)=>url=v,decoration: InputDecoration(labelText:avsMessage822(context,'gui.fe384e03dc5362b3'))),TextField(onChanged:(v)=>name=v,decoration: InputDecoration(labelText:avsMessage822(context,'gui.93fafe582dd7628d'))),TextField(onChanged:(v)=>sha=v,decoration: InputDecoration(labelText:avsMessage822(context,'gui.f0c3694e0c07ef26')))])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.be7cbf1dfd5ca0b3')))]));
  if(!mounted||yes!=true||!editable)return;if(!modelName559(name.trim())||url.trim().isEmpty){setState(()=>status='モデル名・URLを確認してください');return;}
  setState(()=>busy=true);try{await widget.acquire!({'models':[{'directory':cat,'name':name.trim(),'url':url.trim(),if(sha.trim().isNotEmpty)'sha256':sha.trim()}]});}catch(e){if(mounted)setState(()=>status='$e');}finally{if(mounted)setState(()=>busy=false);}if(mounted){final old=status;await refresh();if(mounted&&old.isNotEmpty)setState(()=>status='$old / ${inventory.rows.length} ファイル');}
 }
 Future<void> details(ModelFile559 row)async{
  if(!mounted)return;await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(title:Text(row.name),content:SelectableText(avsFormat822(context,'format.24596a0a160466bd',{'v1': (row.source).toString(), 'v2': (row.relative).toString(), 'v3': (row.size).toString(), 'v4': (row.modified).toString()})),actions:[TextButton(onPressed:()=>Clipboard.setData(ClipboardData(text:row.relative.split('/').skip(1).join('/'))),child: Text(avsMessage822(context,'gui.5d9aa3754f380a13'))),TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.603bc62f3f34e958')))]));
 }
 Future<void> hash(ModelFile559 row)async{final s=store;if(s==null||busy)return;setState(()=>busy=true);try{final digest=await s.digest(row);if(mounted)await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.a25e7b7a77230885')),content:SelectableText(avsFormat822(context,'format.e074efd95ab0fe5a',{'v1': (digest).toString()})),actions:[TextButton(onPressed:()=>Clipboard.setData(ClipboardData(text:digest)),child: Text(avsMessage822(context,'gui.f9d8ec40980ebdc2'))),TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.603bc62f3f34e958')))]));}catch(e){if(mounted)setState(()=>status='$e');}finally{if(mounted)setState(()=>busy=false);}}
 Future<void> relocate(ModelFile559 row)async{
  final s=store;if(s==null||!editable||!row.shared)return;final cat=await chooseCategory();if(cat==null||!mounted||!editable)return;var name=row.name;
  final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(avsFormat822(context,'format.fefc2c061040f662',{'v1': (cat).toString()})),content:Column(mainAxisSize:MainAxisSize.min,children:[TextFormField(initialValue:name,onChanged:(v)=>name=v), Text(avsMessage822(context,'gui.b3ae2dfa7edd7aae'))]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.757abcff3a6fdd81')))]));
  if(!mounted||yes!=true||!editable)return;await change((check,_)=>s.relocate(row,cat,name.trim(),check));
 }
 Future<void> move(ModelFile559 row)async{final s=store;if(s==null||!editable||!row.shared&&!row.parked)return;final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(row.parked?avsMessage822(context,'gui.02049a0299057cc0'):avsMessage822(context,'gui.c767bed61682e7ae')),content:Text('${row.relative}\n${row.parked?avsMessage822(context,'gui.07618b0562fc0ac3'):avsMessage822(context,'gui.b2265a131d87e19f')}'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(row.parked?avsMessage822(context,'gui.af9c25cdc6c1b455'):avsMessage822(context,'gui.1fb8bf82f2b52d18')))]));if(!mounted||yes!=true||!editable)return;await change((check,_)=>row.parked?s.restore(row,check):s.park(row,check));}
 @override Widget build(BuildContext context){final categories=['すべて',...{...modelCategories559,...inventory.rows.map((r)=>r.category)}];final filtered=inventory.rows.where((r)=>(category=='すべて'||category==r.category)&&'${r.source}/${r.relative}'.toLowerCase().contains(query.toLowerCase())).toList();final start=page*50,end=(start+50).clamp(0,filtered.length).toInt();return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   Text(avsMessage822(context,'gui.804c742d684d4fbd'),style:TextStyle(fontWeight:FontWeight.bold)), Text(avsMessage822(context,'gui.756a0ded842f4414')),
  Wrap(children:[IconButton(tooltip:avsMessage822(context,'gui.a7b4340659f3db38'),onPressed:busy?null:refresh,icon:const Icon(Icons.refresh)),IconButton(tooltip:avsMessage822(context,'gui.037e6e9359692a2b'),onPressed:editable?importLocal:null,icon:const Icon(Icons.file_upload_outlined)),IconButton(tooltip:avsMessage822(context,'gui.b71fb004f5d276be'),onPressed:editable?importFolder:null,icon:const Icon(Icons.create_new_folder_outlined)),IconButton(tooltip:avsMessage822(context,'gui.f6547206e8d554e0'),onPressed:editable&&widget.acquire!=null?download:null,icon:const Icon(Icons.download_outlined))]),
  TextField(decoration: InputDecoration(prefixIcon:Icon(Icons.search),hintText:avsMessage822(context,'gui.239fcf2d2a36ec25')),onChanged:(v)=>setState((){query=v;page=0;})),
  DropdownButton<String>(isExpanded:true,value:categories.contains(category)?category:'すべて',items:[for(final c in categories)DropdownMenuItem(value:c,child:Text(c=='すべて'?avsText822(context,'すべて'):c,overflow:TextOverflow.ellipsis))],onChanged:(v)=>setState((){category=v??'すべて';page=0;})),
  if(busy)const LinearProgressIndicator(),Text(status),Text(avsFormat822(context,'format.bcbcde990e130fc1',{'v1': (filtered.length).toString(), 'v2': ((filtered.fold<int>(0, (n, r) => n + r.size) / 1073741824).toStringAsFixed(2)).toString()})),
  if(inventory.issues.isNotEmpty)ExpansionTile(title:Text(avsFormat822(context,'format.93e9941059f4b194',{'v1': (inventory.issues.length).toString()})),children:[for(final issue in inventory.issues.take(100))Text(issue)]),
  for(final row in filtered.skip(start).take(50))ListTile(dense:true,title:Text(row.name,maxLines:1,overflow:TextOverflow.ellipsis),subtitle:Text('${row.source}/${row.relative}\n${(row.size/1048576).toStringAsFixed(1)} MiB',maxLines:3,overflow:TextOverflow.ellipsis),onTap:()=>details(row),trailing:PopupMenuButton<String>(onSelected:(v){if(v=='hash'){hash(row);}else if(v=='move'){move(row);}else if(v=='relocate'){relocate(row);}else{details(row);}},itemBuilder:(_)=>[ PopupMenuItem(value:'info',child:Text(avsMessage822(context,'gui.5493bd5321367e42'))),PopupMenuItem(value:'hash',enabled:!busy,child: Text(avsMessage822(context,'gui.dd0fd317636c316b'))),if(row.shared)PopupMenuItem(value:'relocate',enabled:editable,child: Text(avsMessage822(context,'gui.265d77a939a60a3d'))),if(row.shared||row.parked)PopupMenuItem(value:'move',enabled:editable,child:Text(row.parked?avsMessage822(context,'gui.af9c25cdc6c1b455'):avsMessage822(context,'gui.1fb8bf82f2b52d18')))])),
  Row(children:[IconButton(onPressed:page>0?()=>setState(()=>page--):null,icon:const Icon(Icons.chevron_left)),Expanded(child:Text('${filtered.isEmpty?0:start+1}–$end / ${filtered.length}',textAlign:TextAlign.center)),IconButton(onPressed:end<filtered.length?()=>setState(()=>page++):null,icon:const Icon(Icons.chevron_right))]),
 ]);}
}
