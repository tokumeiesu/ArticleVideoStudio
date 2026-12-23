import 'avs_language822.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'dock_services.dart';
import 'media_import.dart' show mediaKind;
import 'platform/native_library.dart' show applicationDataRoot, sameNativePath542;



class ComfyOutput510 {
 const ComfyOutput510(this.path,this.size,{this.modifiedMs,this.promptId});
 final String path;
 final int size;
 final int? modifiedMs;
 final String? promptId;
 static bool validPath(String path){
  final parts=path.split('/');
  return parts.every((p)=>p.isNotEmpty&&p!='.'&&p!='..'&&!p.contains('\\')&&!p.contains(':')&&!p.codeUnits.any((c)=>c<32||c==127));
 }
 static ComfyOutput510 parse(dynamic row){
  if(row is! Map||row['path'] is! String||row['size'] is! int)throw const FormatException('生成素材応答不正');
  final path=row['path'] as String,size=row['size'] as int,ext=path.split('.').last.toLowerCase();
  if(!validPath(path)||size<=0||(mediaKind(ext)==null&&!(const {'png','jpg','jpeg','webp','bmp','gif'}).contains(ext)))throw const FormatException('生成素材パス・形式不正');
  final modified=row['modified_ms'];
  if(modified!=null&&(modified is! int||modified<0))throw const FormatException('生成素材更新日時不正');
  return ComfyOutput510(path,size,modifiedMs:modified as int?,promptId:row['prompt_id'] is String?row['prompt_id'] as String:null);
 }
 Future<File> checkedFile(Directory root)async{
  if(await FileSystemEntity.type(root.path,followLinks:false)!=FileSystemEntityType.directory||!sameNativePath542(await root.resolveSymbolicLinks(),root.path))throw StateError('生成素材フォルダー不正');
  var current=root.path;final parts=path.split('/');
  for(var i=0;i<parts.length;i++){
   current='$current/${parts[i]}';
   if(await FileSystemEntity.type(current,followLinks:false)!=(i==parts.length-1?FileSystemEntityType.file:FileSystemEntityType.directory))throw StateError('生成素材が移動または変更されました');
  }
  final file=File(current),resolved=await file.resolveSymbolicLinks();
  if(!sameNativePath542(resolved,current)||!await FileSystemEntity.identical(resolved,current)||await file.length()!=size)throw StateError('生成素材が変更されました');
  if(modifiedMs!=null&&(await file.lastModified()).millisecondsSinceEpoch!=modifiedMs)throw StateError('生成素材の更新日時が変わりました');
  // The listing API may use backslashes on Windows while application-built
  // paths use '/'. Publish the OS canonical lookup, not the spelling used.
  return File(resolved);
 }
}
class ComfyOutputCatalog510 {
 const ComfyOutputCatalog510(this.running,this.pending,this.rows,this.limited,{this.archiveSaved});
 final int running,pending;
 final List<ComfyOutput510> rows;
 final bool limited;
 final bool? archiveSaved;
 static ComfyOutputCatalog510 parse(dynamic value){
  if(value is! Map||value['schema']!=1||value['running'] is! int||value['pending'] is! int||value['running']<0||value['pending']<0||value['outputs'] is! List||value['outputs'].length>500||value['limited'] is! bool)throw const FormatException('公式キュー応答不正');
  final rows=(value['outputs'] as List).map(ComfyOutput510.parse).toList(growable:false);
  if(rows.map((r)=>r.path).toSet().length!=rows.length)throw const FormatException('生成素材重複');
  return ComfyOutputCatalog510(value['running'],value['pending'],rows,value['limited'],archiveSaved:value['archive_saved511'] is bool?value['archive_saved511'] as bool:null);
 }
 static Future<ComfyOutputCatalog510> fetch(Uri session)async{
  final nonce=session.queryParameters['avs_session'];
  if(session.scheme!='http'||session.host!='127.0.0.1'||!session.hasPort||session.userInfo.isNotEmpty||nonce==null||!RegExp(r'^[0-9a-f]{32}$').hasMatch(nonce))throw StateError('内部実行セッション不正');
  final http=HttpClient()..connectionTimeout=const Duration(seconds:5);http.findProxy=(_)=>'DIRECT';
  try{
   final url=Uri(scheme:'http',host:'127.0.0.1',port:session.port,path:'/avs/outputs510');
   final request=await http.getUrl(url);request.followRedirects=false;request.headers.set('X-AVS-Session',nonce);
   final response=await request.close().timeout(const Duration(seconds:15));
   if(response.statusCode!=200)throw StateError('公式キュー・履歴 HTTP ${response.statusCode}');
   final bytes=<int>[];
   await for(final chunk in response.timeout(const Duration(seconds:10))){if(bytes.length+chunk.length>4*1024*1024)throw StateError('生成素材一覧容量超過');bytes.addAll(chunk);}
   return parse(jsonDecode(utf8.decode(bytes)));
  }finally{http.close(force:true);}
 }
}

// Submit a real standard SD 1.x workflow to the existing app-owned session.
// A successful PNG is evidence of model execution, not of every op on GPU.
class ComfyModelTrial528 {
 ComfyModelTrial528(this.session){
  final token=session.queryParameters['avs_session'];
  if(session.scheme!='http'||session.host!='127.0.0.1'||!session.hasPort||session.userInfo.isNotEmpty||token==null||!RegExp(r'^[0-9a-f]{32}$').hasMatch(token))throw StateError('内部実行セッション不正');
  _http.findProxy=(_)=>'DIRECT';
 }
 final Uri session;
 final _http=HttpClient()..connectionTimeout=const Duration(seconds:5);
 void close()=>_http.close(force:true);
 Future<dynamic> _json(String path,{Map<String,dynamic>? body})async{
  final uri=session.replace(path:path,query:'');
  final request=await (body==null?_http.getUrl(uri):_http.postUrl(uri));
  request.followRedirects=false;request.headers.set('X-AVS-Session',session.queryParameters['avs_session']!);
  if(body!=null){request.headers.contentType=ContentType.json;request.write(jsonEncode(body));}
  final response=await request.close().timeout(const Duration(seconds:20));
  if(response.statusCode!=200)throw StateError('公式API $path HTTP ${response.statusCode}');
  final bytes=<int>[];
  await for(final chunk in response.timeout(const Duration(seconds:15))){if(bytes.length+chunk.length>16*1024*1024)throw StateError('公式API応答容量超過');bytes.addAll(chunk);}
  return jsonDecode(utf8.decode(bytes));
 }
 Future<List<String>> checkpoints()async{
  final info=await _json('/object_info/CheckpointLoaderSimple');
  if(info is! Map)throw StateError('チェックポイントノード未対応');
  final node=info['CheckpointLoaderSimple'];
  final options=node is Map&&node['input'] is Map&&node['input']['required'] is Map?node['input']['required']['ckpt_name']:null;
  if(options is! List||options.isEmpty||options.first is! List)throw StateError('チェックポイント一覧未取得');
  final names=(options.first as List).whereType<String>().where((n)=>n.isNotEmpty).toSet().toList()..sort();
  return names;
 }
 static Map<String,dynamic> workflow(String checkpoint,String prefix)=>{
  '1':{'class_type':'CheckpointLoaderSimple','inputs':{'ckpt_name':checkpoint}},
  '2':{'class_type':'CLIPTextEncode','inputs':{'text':'a red square on a white background','clip':['1',1]}},
  '3':{'class_type':'CLIPTextEncode','inputs':{'text':'','clip':['1',1]}},
  '4':{'class_type':'EmptyLatentImage','inputs':{'width':256,'height':256,'batch_size':1}},
  '5':{'class_type':'KSampler','inputs':{'model':['1',0],'positive':['2',0],'negative':['3',0],'latent_image':['4',0],'seed':42,'steps':2,'cfg':7.0,'sampler_name':'euler','scheduler':'normal','denoise':1.0}},
  '6':{'class_type':'VAEDecode','inputs':{'samples':['5',0],'vae':['1',2]}},
  '7':{'class_type':'SaveImage','inputs':{'images':['6',0],'filename_prefix':prefix}},
 };
 Future<ComfyOutput510> run(String checkpoint,Directory root,bool Function() active)async{
  if(!active())throw StateError('公式セッション停止');
  if(!(await checkpoints()).contains(checkpoint))throw StateError('モデル一覧が変更されました');
  final queue=await _json('/queue');
  if(queue is! Map||queue['queue_running'] is! List||queue['queue_pending'] is! List||queue['queue_running'].isNotEmpty||queue['queue_pending'].isNotEmpty)throw StateError('他の生成ジョブの完了後に検査してください');
  final random=Random.secure(),prefix='AVS528_${List.generate(12,(_)=>random.nextInt(256).toRadixString(16).padLeft(2,'0')).join()}';
  if(!active())throw StateError('公式セッション停止');
  final reply=await _json('/prompt',body:{'prompt':workflow(checkpoint,prefix)});
  final id=reply is Map?reply['prompt_id']:null;
  if(id is! String||!RegExp(r'^[a-zA-Z0-9_-]{1,128}$').hasMatch(id))throw StateError('公式モデル実行が受理されませんでした');
  final clock=Stopwatch()..start();
  while(active()&&clock.elapsed<const Duration(minutes:30)){
   await Future<void>.delayed(const Duration(seconds:2));
   if(!active())break;
   final result=await _json('/history/$id'),job=result is Map?result[id]:null;
   if(job is! Map)continue;
   final status=job['status'];
   if(status is! Map)continue;
   if(status['status_str']=='error')throw StateError('公式モデル生成失敗（公式GUIの詳細を確認）');
   if(status['completed']!=true||status['status_str']!='success')continue;
   final catalog=await ComfyOutputCatalog510.fetch(session);
   final matches=catalog.rows.where((row)=>row.promptId==id&&row.path.startsWith('${prefix}_')&&row.path.endsWith('.png')).toList();
   if(matches.length!=1)throw StateError('完了済み公式生成ファイルが確認できません');
   final row=matches.single,file=await row.checkedFile(root);
   if(await file.length()>4*1024*1024)throw StateError('検査用PNG容量不正');
   final data=await file.readAsBytes();
   if(data.length<24||data[0]!=137||data[1]!=80||data[2]!=78||data[3]!=71||data[4]!=13||data[5]!=10||data[6]!=26||data[7]!=10)throw StateError('検査用PNG形式不正');
   int u32(int at)=>(data[at]<<24)|(data[at+1]<<16)|(data[at+2]<<8)|data[at+3];
   if(u32(8)!=13||u32(12)!=0x49484452||u32(16)!=256||u32(20)!=256)throw StateError('検査用PNGヘッダー寸法不正');
   final codec=await ui.instantiateImageCodec(data);
   try{final frame=await codec.getNextFrame();try{if(frame.image.width!=256||frame.image.height!=256)throw StateError('検査用PNG寸法不正');}finally{frame.image.dispose();}}finally{codec.dispose();}
   if(!active())throw StateError('公式セッション停止');return row;
  }
  throw StateError('生成完了未確認（監視終了。実行中のジョブは公式GUIで確認・中断してください）');
 }
}

class ComfyOutputPanel510 extends StatefulWidget {
 const ComfyOutputPanel510({super.key,required this.running,required this.outputRoot,required this.uri});
 final bool Function() running;
 final Directory? Function() outputRoot;
 final Uri uri;
 @override State<ComfyOutputPanel510> createState()=>_ComfyOutputPanel510State();
}
class _ComfyOutputPanel510State extends State<ComfyOutputPanel510> {
 bool _busy=false;
 ComfyModelTrial528? _trial;
 @override void dispose(){_trial?.close();super.dispose();}
 String _status='公式GUIで生成後、履歴から素材を登録できます。';
 ComfyOutputCatalog510? _catalog;
 final _registered=<String>{};
 Future<void> _runTrial528()async{
  if(_busy||!widget.running())return;
  setState((){_busy=true;_status='公式チェックポイント一覧を取得中';});
  ComfyModelTrial528? trial;
  try{
   trial=ComfyModelTrial528(widget.uri);_trial=trial;
   final models=await trial.checkpoints();
   if(!mounted||!widget.running())return;
   if(models.isEmpty)throw StateError('SD 1.x チェックポイントを共通保管庫へ導入してください');
   String? selected;
   final chosen=await showDialog<String>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,update)=>AlertDialog(title: Text(avsMessage822(context,'gui.306b9918e449fe5e')),content:SizedBox(width:480,height:320,child:Column(children:[ Text(avsMessage822(context,'gui.019245e36159eb75')),Expanded(child:ListView.builder(itemCount:models.length,itemBuilder:(ctx,i)=>ListTile(dense:true,selected:selected==models[i],title:Text(models[i]),onTap:()=>update(()=>selected=models[i]))))])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:selected==null?null:()=>Navigator.pop(ctx,selected),child: Text(avsMessage822(context,'gui.1406f5d9d2f0521f')))])));
   if(!mounted||!widget.running()||chosen==null)return;
   final root=widget.outputRoot();if(root==null)throw StateError('生成素材保管庫未準備');
   setState(()=>_status='実モデル生成・完了済みPNGを検査中');
   final output=await trial.run(chosen,root,()=>mounted&&widget.running());
   if(!mounted||!widget.running())return;
   final catalog=await ComfyOutputCatalog510.fetch(widget.uri);
   if(mounted&&widget.running())setState((){_catalog=catalog;_status='実モデル生成・256×256 PNGデコード成功: ${output.path}（演算器は起動時検査済み、全演算GPU証明ではありません）';});
  }catch(e){if(mounted)setState(()=>_status='実モデル検査未完了: $e');}
  finally{trial?.close();_trial=null;if(mounted)setState(()=>_busy=false);}
 }
 Future<void> _refresh()async{
  if(_busy||!widget.running())return;
  setState((){_busy=true;_status='公式キュー・履歴を取得中';});
  try{
   final catalog=await ComfyOutputCatalog510.fetch(widget.uri);
   if(!mounted||!widget.running())return;
   setState((){_catalog=catalog;_status='実行中 ${catalog.running}・待機 ${catalog.pending}・出力 ${catalog.rows.length} 件（直近100ジョブ${catalog.limited?'・500件表示上限':''}）${catalog.archiveSaved==false?'・保存履歴の更新失敗':''}';});
  }catch(e){if(mounted)setState((){_catalog=null;_status='公式履歴取得失敗: $e';});}
  finally{if(mounted)setState(()=>_busy=false);}
 }
 Future<void> _register(ComfyOutput510 row,Future<void> Function(String,int) register)async{
  if(_busy||!widget.running())return;
  setState((){_busy=true;_status='素材を再検査・登録中';});
  try{
   final fresh=await ComfyOutputCatalog510.fetch(widget.uri);
   if(!fresh.rows.any((r)=>r.path==row.path&&r.size==row.size&&r.modifiedMs==row.modifiedMs&&r.promptId==row.promptId))throw StateError('完了済み生成履歴が変更されました');
   final root=widget.outputRoot();
   if(root==null||!mounted||!widget.running())throw StateError('公式セッション停止');
   final file=await row.checkedFile(root);
   if(!mounted||!widget.running())return;
   await register(file.path,row.size);
   if(mounted)setState((){_registered.add(row.path);_status='素材プールへ登録しました: ${row.path}';});
  }catch(e){if(mounted)setState(()=>_status='素材登録失敗: $e');}
  finally{if(mounted)setState(()=>_busy=false);}
 }
 @override Widget build(BuildContext context){
  final s=DockServices.of(context),actions=s.poolActions,register=actions?.importGeneratedOutput510;
  return ExpansionTile(title: Text(avsMessage822(context,'gui.e6f1cdd15d80a9d5')),childrenPadding:const EdgeInsets.all(4),children:[
   Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   TextButton.icon(onPressed:_busy||!widget.running()?null:()=>_refresh(),icon:const Icon(Icons.refresh),label: Text(avsMessage822(context,'gui.1b2be99a9d0e189c'))),
   TextButton.icon(onPressed:_busy||!widget.running()?null:()=>_runTrial528(),icon:const Icon(Icons.fact_check),label: Text(avsMessage822(context,'gui.9414dcbfe8d56800'))),
   Text(_status),if(_busy)const LinearProgressIndicator(),
   if(_catalog!=null)for(final row in _catalog!.rows)ListTile(dense:true,title:Text(row.path),subtitle:Text('${row.size} bytes'),trailing:TextButton(onPressed:_busy||!s.writable||actions?.importActive==true||register==null||_registered.contains(row.path)?null:()=>_register(row,register),child:Text(_registered.contains(row.path)?avsMessage822(context,'gui.ca046a4306592e5d'):avsMessage822(context,'gui.cf60cb91d36f389b')))),
  ]),]);
 }
}

// Offline catalogs are private session metadata, never a scan of arbitrary media.
class ComfyArchive511 {
 const ComfyArchive511(this.session,this.savedAt,this.rows,this.limited);
 final Directory session;
 final int savedAt;
 final List<ComfyOutput510> rows;
 final bool limited;
 Directory get outputRoot=>Directory('${session.path}/data/output');
 static Future<Map<String,dynamic>> _read(File file,int limit)async{
  if(await FileSystemEntity.type(file.path,followLinks:false)!=FileSystemEntityType.file||!sameNativePath542(await file.resolveSymbolicLinks(),file.path)||await file.length()>limit)throw StateError('履歴ファイル不正');
  final value=jsonDecode(await file.readAsString());
  if(value is! Map<String,dynamic>)throw const FormatException('履歴形式不正');
  return value;
 }
 static Future<ComfyArchive511> load(Directory session)async{
  if(!session.uri.pathSegments.where((p)=>p.isNotEmpty).last.startsWith('session-')||await FileSystemEntity.type(session.path,followLinks:false)!=FileSystemEntityType.directory||!sameNativePath542(await session.resolveSymbolicLinks(),session.path))throw StateError('履歴セッション不正');
  final result=await _read(File('${session.path}/result.json'),8192);
  final value=await _read(File('${session.path}/outputs511.json'),4*1024*1024);
  if(result['persistent']!=true||result['official_backend']!=true||result['http_verified']!=true||result['websocket_verified']!=true||value['commit']!=result['commit']||value['saved_at_ms'] is! int||value['saved_at_ms']<0)throw StateError('履歴の実行元不一致');
  final catalog=ComfyOutputCatalog510.parse({...value,'running':0,'pending':0});
  if(catalog.rows.any((r)=>r.modifiedMs==null))throw const FormatException('保存履歴の更新日時不足');
  return ComfyArchive511(session,value['saved_at_ms'] as int,catalog.rows,catalog.limited);
 }
 static Future<List<ComfyArchive511>> list(Directory parent)async{
  if(!await parent.exists())return [];
  if(await FileSystemEntity.type(parent.path,followLinks:false)!=FileSystemEntityType.directory||!sameNativePath542(await parent.resolveSymbolicLinks(),parent.path))throw StateError('履歴保管庫不正');
  final archives=<ComfyArchive511>[];
  await for(final entry in parent.list(followLinks:false)){
   if(entry is! Directory)continue;
   try{final archive=await load(entry);if(archive.rows.isNotEmpty)archives.add(archive);}catch(_){/* incomplete or invalid session: do not register */}
  }
  archives.sort((a,b)=>b.savedAt.compareTo(a.savedAt));return archives;
 }
}

class ComfyArchivePanel511 extends StatefulWidget {
 const ComfyArchivePanel511({super.key});
 @override State<ComfyArchivePanel511> createState()=>_ComfyArchivePanel511State();
}
class _ComfyArchivePanel511State extends State<ComfyArchivePanel511> {
 bool _busy=false;
 String _status='停止済みセッションの保存履歴を読み込めます。';
 List<ComfyArchive511> _archives=[];
 ComfyArchive511? _selected;
 final _registered=<String>{};
 Future<void> _refresh()async{
  if(_busy)return;
  setState(()=>_busy=true);
  try{
   final base=await applicationDataRoot();
   final archives=await base.exists()?await ComfyArchive511.list(Directory('${await base.resolveSymbolicLinks()}/ai-runtime/comfy-mobile-backend507')):<ComfyArchive511>[];
   if(mounted)setState((){final previous=_selected?.session.path;_archives=archives;_selected=archives.where((a)=>a.session.path==previous).firstOrNull??archives.firstOrNull;_status='保存済み ${archives.length} セッション（完了確認済みの履歴のみ）';});
  }catch(e){if(mounted)setState(()=>_status='保存履歴取得失敗: $e');}
  finally{if(mounted)setState(()=>_busy=false);}
 }
 Future<void> _register(ComfyArchive511 archive,ComfyOutput510 row,Future<void> Function(String,int) register)async{
  if(_busy)return;
  setState(()=>_busy=true);
  try{
   final fresh=await ComfyArchive511.load(archive.session);
   if(!fresh.rows.any((r)=>r.path==row.path&&r.size==row.size&&r.modifiedMs==row.modifiedMs&&r.promptId==row.promptId))throw StateError('保存履歴が変更されました');
   final file=await row.checkedFile(fresh.outputRoot);
   if(!mounted)return;
   await register(file.path,row.size);
   if(mounted)setState((){_registered.add(file.path);_status='素材プールへ登録しました: ${row.path}';});
  }catch(e){if(mounted)setState(()=>_status='素材登録失敗: $e');}
  finally{if(mounted)setState(()=>_busy=false);}
 }
 @override Widget build(BuildContext context){
  final s=DockServices.of(context),actions=s.poolActions,register=actions?.importGeneratedOutput510,selected=_selected;
  return ExpansionTile(title: Text(avsMessage822(context,'gui.f0cebd218bcf8514')),children:[
   TextButton.icon(onPressed:_busy?null:_refresh,icon:const Icon(Icons.refresh),label: Text(avsMessage822(context,'gui.eb5007e21f24aef6'))),
   Text(_status),if(_busy)const LinearProgressIndicator(),
   if(_archives.isNotEmpty)DropdownButton<ComfyArchive511>(isExpanded:true,value:selected,items:[for(final a in _archives)DropdownMenuItem(value:a,child:Text(avsFormat822(context,'format.c3cc0a00d9adadec',{'v1': (DateTime.fromMillisecondsSinceEpoch(a.savedAt).toLocal()).toString(), 'v2': (a.rows.length).toString()}),overflow:TextOverflow.ellipsis))],onChanged:_busy?null:(v)=>setState(()=>_selected=v)),
   if(selected!=null&&selected.limited) Text(avsMessage822(context,'gui.69752e4a00a0adbc')),
   if(selected!=null)for(final row in selected.rows)ListTile(dense:true,title:Text(row.path),subtitle:Text('${row.size} bytes'),trailing:TextButton(onPressed:_busy||!s.writable||actions?.importActive==true||register==null||_registered.contains('${selected.outputRoot.path}/${row.path}')?null:()=>_register(selected,row,register),child:Text(_registered.contains('${selected.outputRoot.path}/${row.path}')?avsMessage822(context,'gui.ca046a4306592e5d'):avsMessage822(context,'gui.cf60cb91d36f389b')))),
  ]);
 }
}
