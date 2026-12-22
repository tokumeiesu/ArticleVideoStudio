import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';
import 'core.dart';
import 'platform/native_library.dart';
import 'environment_embedded_python.dart';
import 'environment_tasks.dart';
import 'inference_memory.dart';
import 'mesh_texture.dart';
import 'package:flutter/material.dart';

bool get internalWorkflowBridgeAvailable {
  try { return openEmbeddedPythonBridge().lookupFunction<Uint32 Function(),int Function()>('avs_python_validation_abi')()==1; } catch (_) { return false; }
}
bool iosSessionConsumed521=false;
bool get bundledWorkflowAvailable=>bundledWorkflowSupported&&internalWorkflowBridgeAvailable&&!iosSessionConsumed521;
bool _bundledBusy=false;
Future<void> setupBundledWorkflow(BuildContext context)async{
 if(!bundledWorkflowAvailable)return;
 try{await environmentTasks.run<bool>(workflowEnvironment,(report)async{report('$bundledWorkflowDescription を準備・照合してグラフ検証中');await verifyEmbeddedWorkflowEnvironment();final sample=await runBundledBuiltin({'op':'builtin','workflow':{'1':{'class_type':'EmptyImage','inputs':{'width':7,'height':3,'batch_size':1,'color':0x102030}},'2':{'class_type':'ImageInvert','inputs':{'image':['1',0]}},'3':{'class_type':'SaveImage','inputs':{'images':['2',0],'filename_prefix':'AVS'}}}});if(sample['executed']!=true||(sample['outputs'] as List).single['rgb']!=0xefdfcf)throw StateError('同梱互換ノード検査不一致');final blend=await runBundledBuiltin({'op':'builtin','workflow':{'a':{'class_type':'EmptyImage','inputs':{'width':2,'height':1,'batch_size':1,'color':0xff0000}},'b':{'class_type':'EmptyImage','inputs':{'width':2,'height':1,'batch_size':1,'color':0x0000ff}},'m':{'class_type':'AVSBlendSolidImages','inputs':{'a':['a',0],'b':['b',0],'weight':50}},'s':{'class_type':'SaveImage','inputs':{'images':['m',0],'filename_prefix':'probe'}}}});if(blend['executed']!=true||(blend['outputs'] as List).single['rgb']!=0x800080)throw StateError('同梱ブレンド検査不一致');await verifyBundledPixelGraph();return true;},readyMessage:'同梱CPython・グラフ・標準／単色・選択画像検査成功（拡散実生成は別検査）');}catch(_){/* common state reports failure */}
}
/// No arbitrary endpoint or system Python fallback. Validation ABI only.
Future<Json> compileInternalWorkflow(String workflow,String node,String prompt,{bool batch=false}) async {
  if(privateWorkflowSupported)return runPrivateWorkflow(jsonEncode({'workflow':workflow,'node':node,'prompt':prompt,if(batch)'batch':true}));
  final source=await rootBundle.loadString('assets/ai_runtime/workflow.py');
  final root=await applicationDataRoot();
  final request=jsonEncode({'workflow':workflow,'node':node,'prompt':prompt,if(batch)'batch':true});
  if(bundledWorkflowSupported){
    final extension=await rootBundle.loadString('assets/embedded_python/workflow_extension.py');
    return _runBundled('$source\n$extension',request);
  }
  final home=Directory('${root.path}/ai-runtime/python');
  if(!await home.exists())throw StateError('内蔵Python環境未導入（外部Pythonには接続しません）');
  final homePath=home.path;
  return Isolate.run(()=>_compile(homePath,source,request));
}
// Upstream source preparation uses only the bundled trusted parser, not downloaded code.
Future<Json> prepareBundledComfySource480(Directory root,String commit)async{
  final source=await rootBundle.loadString('assets/embedded_python/comfy_source480.py');
  return _runBundled(source,jsonEncode({'op':'comfy_source_prepare480','root':await root.resolveSymbolicLinks(),'commit':commit}));
}
Future<Json> runBundledComfyFrontend481(Directory root,Json request)async{
  final source=await rootBundle.loadString('assets/embedded_python/comfy_source480.py');
  final frontend=await rootBundle.loadString('assets/embedded_python/comfy_frontend481.py');
  return _runBundled('$source\n$frontend',jsonEncode({...request,'root':await root.resolveSymbolicLinks()}));
}
// Trusted mobile session test. The official Python source remains data-only.
Future<String> _mobileComfySource492()async{
 final source=await rootBundle.loadString('assets/embedded_python/comfy_source480.py');
 final frontend=await rootBundle.loadString('assets/embedded_python/comfy_frontend481.py');
 final mobile=await rootBundle.loadString('assets/embedded_python/comfy_mobile492.py');
 return '$source\n$frontend\n$mobile';
}
Future<Json> preflightBundledComfy492(Directory root,Json identity)async=>
 _runBundled(await _mobileComfySource492(),jsonEncode({...identity,'op':'mobile_preflight492','root':await root.resolveSymbolicLinks()}));

// Isolate the trusted Registry helpers from the upstream preparation globals:
// both modules define dependency_plan/dispatch. No downloaded code here.
String _registrySource513(String source)=>source.isEmpty?'':
 'import types as _avs_types513\n_avs_registry513=_avs_types513.ModuleType("avs_registry513")\n_avs_registry513.__dict__.update(globals())\nexec(compile(${jsonEncode(source)},"avs_registry513","exec"),_avs_registry513.__dict__)';
Future<Json> runBundledComfyDependencies493(Directory root,Json request)async{
 final source=await _mobileComfySource492();
 final deps=await rootBundle.loadString('assets/embedded_python/comfy_mobile493.py');
 final registry=request['registry513']==true?await rootBundle.loadString('assets/embedded_python/comfy_registry485.py'):'';
 return _runBundled('$source\n${_registrySource513(registry)}\n$deps',jsonEncode({...request,'root':await root.resolveSymbolicLinks()}));
}

Future<Json> runBundledComfyNative494(Directory root,Json request)async{
 final source=await _mobileComfySource492();
 final deps=await rootBundle.loadString('assets/embedded_python/comfy_mobile493.py');
 final native=await rootBundle.loadString('assets/embedded_python/comfy_native494.py');
 return _runBundled('$source\n$deps\n$native',jsonEncode({...request,'root':await root.resolveSymbolicLinks()}));
}

Future<Json> runBundledComfyClosure495(Directory root,Json request)async{
 final source=await _mobileComfySource492();
 final deps=await rootBundle.loadString('assets/embedded_python/comfy_mobile493.py');
 final native=await rootBundle.loadString('assets/embedded_python/comfy_native494.py');
 final closure=await rootBundle.loadString('assets/embedded_python/comfy_native495.py');
 final registry=request['registry513']==true?await rootBundle.loadString('assets/embedded_python/comfy_registry485.py'):'';
 return _runBundled('$source\n${_registrySource513(registry)}\n$deps\n$native\n$closure',jsonEncode({...request,'root':await root.resolveSymbolicLinks()}));
}

Future<String> _mobileProbeSource496()async{
 final source=await _mobileComfySource492();
 final deps=await rootBundle.loadString('assets/embedded_python/comfy_mobile493.py');
 final native=await rootBundle.loadString('assets/embedded_python/comfy_native494.py');
 final closure=await rootBundle.loadString('assets/embedded_python/comfy_native495.py');
 final probe=await rootBundle.loadString('assets/embedded_python/comfy_probe496.py');
 return '$source\n$deps\n$native\n$closure\n$probe';
}
Future<Json> planBundledComfyProbe496(Directory root,Json identity)async=>
 _runBundled(await _mobileProbeSource496(),jsonEncode({...identity,'op':'mobile_probe_plan496','root':await root.resolveSymbolicLinks()}));
Future<Json> runBundledComfyProbe496(Directory root,Json identity,Json approval,{bool apkTorch498=false})async{
 if(!embeddedWorkflowAndroid537||!bundledWorkflowAvailable)throw UnsupportedError('Android検査プロセスのみ対応');
 if(_bundledBusy)throw StateError('内蔵CPython処理中');_bundledBusy=true;
 try{
  final source=Uint8List.fromList(utf8.encode(await _mobileProbeSource496()));
  final request=Uint8List.fromList(utf8.encode(jsonEncode({...identity,'op':apkTorch498?'mobile_bundled_torch498':'mobile_probe_run497','root':await root.resolveSymbolicLinks(),'approval':approval,'disposable_process':true})));
  final bytes=await const MethodChannel('avs.comfy.probe496').invokeMethod<Uint8List>('run',{'source':source,'request':request});
  if(bytes==null)throw StateError('検査プロセス応答なし');
  final reply=jsonDecode(utf8.decode(bytes)) as Json;
  if(reply['ok']!=true)throw FormatException('${reply['error']}');
  return reply['recipe'] as Json;
 }finally{_bundledBusy=false;}
}

Future<Json> probeIosTorch506()async{
 if(!embeddedWorkflowIos537)throw UnsupportedError('iOS同梱PyTorchのみ対応');
 final source=await _mobileProbeSource496();
 final probe=await rootBundle.loadString('assets/embedded_python/comfy_ios_probe506.py');
 final identity=await rootBundle.loadString('assets/embedded_python/comfy_ios_identity521.py');
 return _runBundled('$source\n$identity\n$probe',jsonEncode({'op':'mobile_ios_torch506','approved':true}));
}

// Native HTTPS transport uses the OS trust store, not an external Python.
// All model filenames and publication decisions stay in the common parser.
Uri _modelUri509(String value){
 final uri=Uri.parse(value),host=uri.host.toLowerCase();
 const hosts={'huggingface.co','hf.co','github.com','raw.githubusercontent.com','civitai.com','www.civitai.com','download.pytorch.org','models.civitai.com','release-assets.githubusercontent.com','objects.githubusercontent.com'};
 const suffixes=['.huggingface.co','.hf.co','.xethub.hf.co','.civitai.com'];
 if(value.length>8192||value.codeUnits.any((c)=>c<33)||uri.scheme!='https'||uri.userInfo.isNotEmpty||uri.port!=443||uri.hasFragment||(!hosts.contains(host)&&!suffixes.any(host.endsWith)))throw FormatException('未対応モデル配布先: $host');
 return uri;
}
Future<void> _downloadModel509(HttpClient http,Json item,File target)async{
 var uri=_modelUri509(item['url'] as String);
 for(var redirects=0;redirects<=10;redirects++){
  final request=await http.getUrl(uri);request.followRedirects=false;request.headers.set(HttpHeaders.acceptEncodingHeader,'identity');
  final response=await request.close().timeout(const Duration(seconds:60));
  if([301,302,303,307,308].contains(response.statusCode)){
   final location=response.headers.value(HttpHeaders.locationHeader);await response.drain<void>().timeout(const Duration(seconds:60));
   if(location==null||redirects==10)throw StateError('モデルリダイレクト不正');
   uri=_modelUri509(uri.resolve(location).toString());continue;
  }
  final expected=item['size'] as int?,length=response.contentLength,type=response.headers.contentType?.mimeType??'';
  if(response.statusCode!=200||length==0||(expected!=null&&length>=0&&expected!=length)||type=='text/html'||(type=='application/json'&&!('${item['name']}'.toLowerCase().endsWith('.json'))))throw StateError('モデル取得応答不正: ${response.statusCode}');
  final file=await target.open(mode:FileMode.write);var count=0;
  try{
   await for(final bytes in response.timeout(const Duration(seconds:60))){count+=bytes.length;if((expected!=null&&count>expected)||(length>=0&&count>length))throw StateError('モデル容量不一致');await file.writeFrom(bytes);}
   if(count==0||(expected!=null&&count!=expected)||(length>=0&&count!=length))throw StateError('モデル容量不一致');
   await file.flush();
  }finally{await file.close();}
  return;
 }
 throw StateError('モデルリダイレクト上限');
}
Future<Json> _compileModel509(String home,String source,String request)=>Isolate.run(()=>_compile(home,source,request));
Future<Json> runMobileModelTransfer509(Json request,{void Function(String)? report})async{
 if(!(embeddedWorkflowAndroid537||embeddedWorkflowIos537)||!bundledWorkflowAvailable||_bundledBusy)throw StateError('モバイル内蔵CPythonが使用中または未導入');
 _bundledBusy=true;
 final http=HttpClient()..connectionTimeout=const Duration(seconds:20)..autoUncompress=false;http.findProxy=(_)=>'DIRECT';
 try{
  final base=Directory('${(await applicationDataRoot()).path}/ai-runtime');await base.create(recursive:true);
  final basePath=await base.resolveSymbolicLinks(),home=await prepareBundledWorkflowHome();
  final sources=await Future.wait(['comfy_models478.py','comfy_model_store509.py','comfy_model_transfer509.py'].map((n)=>rootBundle.loadString('assets/embedded_python/$n')));
  final source=sources.join('\n');
  Future<Json> call(Json req)=>_compileModel509(home,source,jsonEncode({...req,'base':basePath}));
  final plan=await call({...request,'op':'model_plan509'});
  if(request['op']=='comfy_models_plan')return plan;
  if(request['op']!='comfy_models_acquire'||request['approved']!=true)throw StateError('モデル取得の承認が必要です');
  final rows=(plan['models'] as List).map((v)=>Map<String,dynamic>.from(v as Map)).toList();
  final items=rows.map((v)=>Map<String,dynamic>.from(v)..remove('state')).toList();
  if(jsonEncode(items)!=jsonEncode(request['models']))throw StateError('モデル承認内容が変更されました');
  final results=<Json>[];
  for(var i=0;i<rows.length;i++){
   final row=rows[i],item=items[i];if(row['state']!='missing'){results.add(row);continue;}
   report?.call('モデル取得 ${i+1}/${rows.length}: ${item['name']}');
   final stage=await Directory('$basePath/comfy-models-v1').createTemp('.mobile-model509-');
   try{
    await _downloadModel509(http,item,File('${stage.path}/payload.part'));
    final result=await call({...request,'op':'model_commit509','item':item,'stage':await stage.resolveSymbolicLinks()});
    results.add(Map<String,dynamic>.from(result['model'] as Map));
   }finally{await stage.delete(recursive:true);}
  }
  return {'models':results,'executed':false};
 }finally{http.close(force:true);_bundledBusy=false;}
}

// Reuse the desktop Registry parser; HTTPS uses the mobile OS trust store.
// No downloaded code is executed in this acquisition path.
Future<Json> runMobileRegistry512(Directory root,Json request)async{
 if(!bundledWorkflowAvailable||!(embeddedWorkflowAndroid537||embeddedWorkflowIos537))throw UnsupportedError('モバイル内蔵CPythonが必要です');
 final source=await rootBundle.loadString('assets/embedded_python/comfy_source480.py');
 final registry=await rootBundle.loadString('assets/embedded_python/comfy_registry485.py');
 final models=request['op'].toString().startsWith('comfy_registry_manager_')?await rootBundle.loadString('assets/embedded_python/comfy_models478.py'):'';
 final modelHelpers=models.isEmpty?'':'$models\n_manager_model_path516=path_for';
 final bridge=await rootBundle.loadString('assets/embedded_python/comfy_registry_mobile512.py');
 final canonical=Directory(await root.resolveSymbolicLinks());
 final stage=await canonical.parent.createTemp('.registry512-');
 final name=stage.path.split(Platform.pathSeparator).last,responses=<String,dynamic>{};
 final http=HttpClient()..connectionTimeout=const Duration(seconds:30)..findProxy=((_)=>'DIRECT')..autoUncompress=false;
 try{
  for(var i=0;i<=512;i++){
   final step=await _runBundled('$modelHelpers\n$source\n$registry\n$bridge',jsonEncode({...request,'root':canonical.path,'transport_stage':name,'responses':responses}));
   if(step['state']=='done')return Map<String,dynamic>.from(step['result'] as Map);
   final url=step['url'],host=step['host'],limit=step['limit'];
   if(step['state']!='transport'||url is! String||host is! String||limit is! int||limit<=0||limit>512*1024*1024||responses.containsKey(url)||i==512)throw StateError('Registry通信計画不一致・上限');
   final uri=Uri.parse(url);
   if(url.length>8192||url.codeUnits.any((c)=>c<33)||uri.scheme!='https'||uri.host!=host||uri.port!=443||uri.userInfo.isNotEmpty||uri.hasFragment||!const {'api.comfy.org','cdn.comfy.org','api.github.com','codeload.github.com'}.contains(host))throw FormatException('Registry配布先不正');
   final filename='response-$i',file=File('${stage.path}/$filename');
   try{
    final req=await http.getUrl(uri);req.followRedirects=false;req.headers.set(HttpHeaders.acceptEncodingHeader,'identity');req.headers.set(HttpHeaders.userAgentHeader,'ArticleVideoStudio/0.1');
    final reply=await req.close().timeout(const Duration(seconds:60));
    final size=reply.contentLength;
    if(reply.statusCode!=200||size==0||size>limit){await reply.drain<void>().timeout(const Duration(seconds:10));throw StateError('HTTP ${reply.statusCode} / 容量不正');}
    final output=await file.open(mode:FileMode.write);var count=0;final clock=Stopwatch()..start();
    try{
     await for(final bytes in reply.timeout(const Duration(seconds:30))){count+=bytes.length;if(count>limit||(size>=0&&count>size)||clock.elapsed>const Duration(minutes:10))throw StateError('Registry通信容量・時間上限');await output.writeFrom(bytes);}
     if(count==0||(size>=0&&count!=size))throw StateError('Registry受信容量不一致');await output.flush();
    }finally{await output.close();}
    responses[url]={'file':filename,'size':count};
   }catch(e){if(await file.exists())await file.delete();responses[url]={'error':e.toString()};}
  }
  throw StateError('Registry通信回数上限');
 }finally{http.close(force:true);await stage.delete(recursive:true);}
}

Future<String> _mobileBackendSource507({bool registry513=false,bool closure514=false})async{
 final base=await _mobileComfySource492();
 final deps=await rootBundle.loadString('assets/embedded_python/comfy_mobile493.py');
 final backend=await rootBundle.loadString('assets/embedded_python/comfy_backend507.py');
 final gpu=await rootBundle.loadString('assets/embedded_python/comfy_gpu527.py');
 final managerCommands=await rootBundle.loadString('assets/embedded_python/comfy_manager_commands518.py');
 final store=await rootBundle.loadString('assets/embedded_python/comfy_model_store509.py');
 final registry=registry513?await rootBundle.loadString('assets/embedded_python/comfy_registry485.py'):'';
 final native=closure514?await rootBundle.loadString('assets/embedded_python/comfy_native494.py'):'';
 final closure=closure514?await rootBundle.loadString('assets/embedded_python/comfy_native495.py'):'';
 final iosIdentity=embeddedWorkflowIos537?await rootBundle.loadString('assets/embedded_python/comfy_ios_identity521.py'):'';
 final iosSession=embeddedWorkflowIos537?await rootBundle.loadString('assets/embedded_python/comfy_ios_session521.py'):'';
 return '$base\n${_registrySource513(registry)}\n$deps\n$native\n$closure\n$store\n$managerCommands\n$gpu\n$backend\n$iosIdentity\n$iosSession';
}
Future<Json> preflightMobileBackend507(Directory root,Json identity)async=>
 _runBundled(await _mobileBackendSource507(registry513:identity['registry513']==true,closure514:identity['closure_id514']!=null),jsonEncode({...identity,'op':'mobile_backend_preflight507','root':await root.resolveSymbolicLinks()}));

Future<Json> probeMobileBackend507(Directory root,Json identity)async{
 if(!embeddedWorkflowAndroid537||!bundledWorkflowAvailable)throw UnsupportedError('Android公式バックエンド試験のみ対応');
 if(_bundledBusy)throw StateError('内蔵CPython処理中');_bundledBusy=true;
 Directory? session;
 try{
  final parent=Directory('${(await applicationDataRoot()).path}/ai-runtime/comfy-mobile-backend507');
  await parent.create(recursive:true);session=await parent.createTemp('session-');
  final path=await session.resolveSymbolicLinks(),random=Random.secure();
  final nonce=List.generate(16,(_)=>random.nextInt(256).toRadixString(16).padLeft(2,'0')).join();
  final source=Uint8List.fromList(utf8.encode(await _mobileBackendSource507(registry513:identity['registry513']==true,closure514:identity['closure_id514']!=null)));
  final request=Uint8List.fromList(utf8.encode(jsonEncode({...identity,'op':'mobile_backend507','root':await root.resolveSymbolicLinks(),'session':path,'nonce':nonce,'approved':true,'disposable_process':true})));
  // The disposable service terminates itself after committing the result. Its
  // disconnect is expected, but alone is never accepted as a successful test.
  Object? failure;
  try{
   final bytes=await const MethodChannel('avs.comfy.probe496').invokeMethod<Uint8List>('run',{'source':source,'request':request});
   if(bytes!=null){final reply=jsonDecode(utf8.decode(bytes));failure=reply['error']??'公式バックエンドが検査前に終了';}
  }catch(e){failure=e;}
  final result=File('$path/result.json');
  if(await FileSystemEntity.type(result.path,followLinks:false)!=FileSystemEntityType.file||await result.length()>8192)throw StateError('公式バックエンド試験結果なし: $failure');
  final value=jsonDecode(await result.readAsString()) as Json;
  if(value['nonce']!=nonce||['commit','source_sha256','wheel_sha256','pure_id','registry_sha513','closure_id514','closure_receipt514'].any((k)=>value[k]!=identity[k])||value['runtime_ready']!=false||value['model_inference']!=false)throw StateError('公式バックエンド試験結果不一致');
  if(value['official_backend']!=true||value['http_verified']!=true||value['websocket_verified']!=true||value['nodes'] is! int||value['nodes']<=0)throw StateError('公式API試験失敗: ${value['error']}');
  return value;
 }finally{try{if(session!=null&&await session.exists())await session.delete(recursive:true);}finally{_bundledBusy=false;}}
}

// One bound Android process per editor session. No system Python or external server.
class MobileComfySession508 {
 static const _channel=MethodChannel('avs.comfy.probe496');
 final _completion=Completer<void>();
 Future<void> get done=>_completion.future;
 bool _started=false,_closed=false,_sent=false;
 bool get running=>_sent&&!_completion.isCompleted&&!_closed;
 String? failure;
 Future<Uri> start(Directory root,Json identity)async{
  if(_started)throw StateError('セッション再利用不可');
  _started=true;
  if(_closed||!(embeddedWorkflowAndroid537||embeddedWorkflowIos537)||!bundledWorkflowAvailable||_bundledBusy){_completion.complete();throw StateError('同梱実行環境が使用できません（iOSはアプリ再起動が必要な場合があります）');}
  _bundledBusy=true;
  unawaited(inferenceMemory.runExclusiveSetup<void>('公式ComfyUI モバイルセッション',()=>_worker(root,identity)).catchError((Object e){failure=e.toString();}).whenComplete((){_bundledBusy=false;if(!_completion.isCompleted)_completion.complete();}));
  try{
   final clock=Stopwatch()..start();
   while(running||(!_sent&&!_completion.isCompleted&&!_closed)){
    if(clock.elapsed>const Duration(seconds:120))throw StateError('公式バックエンド起動タイムアウト');
    final result=_result;
    if(result!=null&&await result.exists()){
     if(await FileSystemEntity.type(result.path,followLinks:false)!=FileSystemEntityType.file||await result.length()>8192)throw StateError('起動応答不正');
     final value=jsonDecode(await result.readAsString()) as Json;
     if(value['nonce']!=_nonce||['commit','source_sha256','wheel_sha256','pure_id','registry_sha513','closure_id514','closure_receipt514','manager515','ios_session521'].any((k)=>value[k]!=identity[k])||value['runtime_ready']!=false||value['model_inference']!=false)throw StateError('起動応答不一致');
     if(identity['manager515']!=true){final nodes=value['native_nodes536'];if(nodes is! List||!const ['AVSNativeWhisper532','AVSNativeDiffusion533','AVSNativeLlm534'].every((n)=>nodes.contains(n)))throw StateError('AVS標準GPUノード登録未確認: ${value['error']}');}
     final port=value['port'];
     if(value['official_backend']!=true||value['gpu_device527']!=(identity['gpu_device527']??'cpu')||value['http_verified']!=true||value['websocket_verified']!=true||value['persistent']!=true||value['shared_models509']!=(identity['manager515']!=true)||(value['manager_shared_models527']==true)!=(identity['manager_shared_models527']==true)||(identity['manager515']==true&&value['manager_verified515']!=true)||port is! int||port<1||port>65535)throw StateError('公式API起動失敗: ${value['error']}');
     if(!running)throw StateError('公式バックエンドが終了しました');
     if(embeddedWorkflowAndroid537)await _channel.invokeMethod<void>('sessionReady');
     if(!running)throw StateError('公式バックエンドが終了しました');
     return _readyUri=Uri(scheme:'http',host:'127.0.0.1',port:port,path:'/',queryParameters:{'avs_session':_nonce!});
    }
    await Future<void>.delayed(const Duration(milliseconds:150));
   }
   throw StateError(failure??'公式バックエンド停止');
  }catch(_){await close();rethrow;}
 }
 Directory? get outputRoot510=>_result==null?null:Directory('${_result!.parent.path}/data/output');
 File? _result;
 Uri? _readyUri;
 String? _nonce;
 Future<void> _worker(Directory root,Json identity)async{
  try{
   final parent=Directory('${(await applicationDataRoot()).path}/ai-runtime/comfy-mobile-backend507');
   await parent.create(recursive:true);final session=await parent.createTemp('session-');
   final path=await session.resolveSymbolicLinks(),random=Random.secure();
   final nonce=List.generate(16,(_)=>random.nextInt(256).toRadixString(16).padLeft(2,'0')).join();
   _nonce=nonce;_result=File('$path/result.json');
   final source=Uint8List.fromList(utf8.encode(await _mobileBackendSource507(registry513:identity['registry513']==true,closure514:identity['closure_id514']!=null)));
   final nativeSources=<String,String>{};
   if(identity['manager515']!=true){for(final entry in const {'bridge':'comfy_mobile_gpu536.py','whisper_helpers':'comfy_whisper532.py','diffusion_helpers':'comfy_diffusion533.py'}.entries){nativeSources[entry.key]=await rootBundle.loadString('assets/embedded_python/${entry.value}');}}
   final request=Uint8List.fromList(utf8.encode(jsonEncode({...identity,if(nativeSources.isNotEmpty)'native_sources536':nativeSources,'op':'mobile_backend_session508','registry_approved513':identity['registry513']==true,'manager_approved515':identity['manager515']==true,'root':await root.resolveSymbolicLinks(),'session':path,'nonce':nonce,'approved':true,'disposable_process':embeddedWorkflowAndroid537})));
   if(_closed)return;
   if(embeddedWorkflowIos537){
    final home=await prepareBundledWorkflowHome();
    if(_closed)return;
    final src=utf8.decode(source),req=utf8.decode(request);
    iosSessionConsumed521=true;_sent=true;
    final result=await Isolate.run(()=>_compile(home,src,req,session521:true));
    if(result['stopped']!=true||result['worker_stopped']!=true||result['requires_restart']!=true)throw StateError('iOS停止結果未確認・アプリ再起動が必要');
    failure='iOS停止済み・再起動が必要';return;
   }
   _sent=true;
   final bytes=await _channel.invokeMethod<Uint8List>('runSession',{'source':source,'request':request});
   if(bytes!=null){final reply=jsonDecode(utf8.decode(bytes));failure=(reply['error']??'公式バックエンド終了').toString();}
  }catch(e){failure=e.toString();}
 }
 // iOS retains the same official interpreter and worker. The control API
 // acknowledges a park only after executor reset on the inference thread.
 Future<String> togglePark522(String? operation)async{
  final uri=_readyUri,nonce=_nonce;
  if(!embeddedWorkflowIos537||uri==null||nonce==null||!running)throw StateError('iOS実行セッションがありません');
  final http=HttpClient()..connectionTimeout=const Duration(seconds:3);http.findProxy=(_)=>'DIRECT';
  Future<Json> call([String? op])async{
   final endpoint=uri.replace(path:'/avs/session522',queryParameters:const {});
   return (()async{
    final request=op==null?await http.getUrl(endpoint):await http.postUrl(endpoint);
    request.followRedirects=false;request.headers.set('X-AVS-Session',nonce);
    if(op!=null){final body=utf8.encode(op);request.contentLength=body.length;request.add(body);}
    final response=await request.close();
    final bytes=<int>[];await for(final chunk in response){bytes.addAll(chunk);if(bytes.length>8192)throw StateError('休止応答が大きすぎます');}
    if(response.statusCode!=200)throw StateError('休止制御 HTTP ${response.statusCode}');
    final value=jsonDecode(utf8.decode(bytes)) as Json;
    if(value['interpreter_retained']!=true||!['active','parking','parked','resuming','failed'].contains(value['state']))throw StateError('休止応答不一致');
    return value;
   })().timeout(const Duration(seconds:5));
  }
  try{
   var state=await call();
   if(operation=='park'&&state['state']=='active')state=await call('park');
   else if(operation=='resume'&&state['state']=='parked')state=await call('resume');
   while(running){
    if(state['state']=='failed')throw StateError('モデル解放失敗・停止が必要: ${state['error']}');
    if(state['state']=='active'||state['state']=='parked')return state['state'] as String;
    await Future<void>.delayed(const Duration(milliseconds:250));state=await call();
   }
   throw StateError('セッション停止');
  }finally{http.close(force:true);}
 }
 Future<void> _saveBeforeStop511()async{
  final uri=_readyUri;if(uri==null||_nonce==null||_completion.isCompleted)return;
  final http=HttpClient()..connectionTimeout=const Duration(seconds:2);http.findProxy=(_)=>'DIRECT';
  try{
   await (()async{
    final req=await http.getUrl(uri.replace(path:'/avs/outputs510',queryParameters:const {}));
    req.followRedirects=false;req.headers.set('X-AVS-Session',_nonce!);
    final response=await req.close();await response.drain<void>();
   })().timeout(const Duration(seconds:2));
  }catch(_){/* best effort; periodic snapshots survive abrupt termination */}
  finally{http.close(force:true);}
 }
 Future<void> close()async{
  if(!_closed){_closed=true;if(_sent&&!_completion.isCompleted){await _saveBeforeStop511();try{if(embeddedWorkflowIos537){final result=_result,nonce=_nonce;if(result!=null&&nonce!=null)await File('${result.parent.path}/stop521').writeAsString(nonce,flush:true);}else{await _channel.invokeMethod<void>('stopSession');}}catch(e){failure=e.toString();}}}
  if(_started)await done;
  // Preserve session data/output, including partially completed jobs. No
  // recursive removal while native code might still be exiting.
 }
}

Future<Json> probeBundledComfyTransport492()async{
 final source=await _mobileComfySource492();
 final root=Directory('${(await applicationDataRoot()).path}/ai-runtime/comfy-mobile-probe-v1');
 await root.create(recursive:true);
 final session=await root.createTemp('session-');
 final random=Random.secure();
 final nonce=List.generate(16,(_)=>random.nextInt(256).toRadixString(16).padLeft(2,'0')).join();
 final http=HttpClient()..connectionTimeout=const Duration(seconds:3);http.findProxy=(_)=>'DIRECT';
 try{
  final path=await session.resolveSymbolicLinks();
  var workerFinished=false;
  Future<Json> exchange()async{
   final ready=File('$path/ready.json');
   final clock=Stopwatch()..start();
   while(!await ready.exists()){
    if(workerFinished||clock.elapsed>const Duration(seconds:25))throw StateError('同梱CPythonの内部通信開始を確認できません');
    await Future<void>.delayed(const Duration(milliseconds:100));
   }
   if(await ready.length()>1024)throw StateError('内部通信の応答情報不正');
   final value=jsonDecode(await ready.readAsString()),port=value['port'];
   if(value['nonce']!=nonce||port is! int||port<1||port>65535)throw StateError('内部通信先不一致');
   final req=await http.getUrl(Uri(scheme:'http',host:'127.0.0.1',port:port,path:'/avs-mobile-probe/$nonce'));req.followRedirects=false;
   final response=await req.close().timeout(const Duration(seconds:5));
   if(response.statusCode!=200)throw StateError('内部通信 HTTP ${response.statusCode}');
   final data=<int>[];
   await for(final chunk in response.timeout(const Duration(seconds:5))){if(data.length+chunk.length>1024)throw StateError('内部通信応答容量超過');data.addAll(chunk);}
   final body=jsonDecode(utf8.decode(data));
   if(body is! Map||body['nonce']!=nonce||body['kind']!='avs-mobile-transport492'||body['backend']!=false)throw StateError('内部通信応答不一致');
   return {'http_verified':true};
  }
  // Do not release the shared mobile Python lease or remove files until the native
  // call returns. A timeout must never permit overlapping interpreter calls.
  final worker=_runBundled(source,jsonEncode({'op':'mobile_transport492','session':path,'nonce':nonce})).whenComplete((){workerFinished=true;});
  final results=await Future.wait<Json>([worker,exchange()]);
  final result=results.first;
  if(result['nonce']!=nonce||result['transport_ok']!=true||result['listener_closed']!=true||result['executed']!=false||result['runtime_ready']!=false)throw StateError('同梱CPython終了検査不一致');
  return {...result,...results.last};
 }finally{http.close(force:true);await session.delete(recursive:true);}
}
Future<Json> runBundledBuiltin(Json request)async{
  if(!['builtin','pixel_graph'].contains(request['op']))throw UnsupportedError('同梱CPythonは標準互換ノードのみ対応');
  final source=await rootBundle.loadString('assets/embedded_python/mobile_builtin.py');
  Future<Json> run()=>_runBundled(source,jsonEncode(request));
  if(request['op']=='pixel_graph')return inferenceMemory.run(const MemoryNeed('内蔵Python RGB画像処理',512*memoryMiB),run);
  return run();
}
Future<void> verifyBundledPixelGraph()async{
  final result=await runBundledBuiltin({'op':'pixel_graph','workflow':{'a':{'class_type':'AVSLoadImage','inputs':<String,dynamic>{}},'b':{'class_type':'ImageInvert','inputs':{'image':['a',0]}},'s':{'class_type':'SaveImage','inputs':{'images':['b',0],'filename_prefix':'probe'}}},'images':{'a':{'width':2,'height':1,'rgb_hex':'0000ffff8000'}}});
  if(result['executed']!=true)throw StateError('選択画像グラフ検査失敗');
  final output=(result['outputs'] as List).single;
  final rgb=await MeshTexture.fromEncoded(base64Decode(output['png'] as String),dimensionLimit:256);
  if(rgb.width!=2||rgb.height!=1||rgb.rgbHex!='ffff00007fff')throw StateError('選択画像の画素検査不一致');
  final large=await runBundledBuiltin({'op':'pixel_graph','workflow':{'a':{'class_type':'AVSLoadImage','inputs':<String,dynamic>{}},'b':{'class_type':'ImageInvert','inputs':{'image':['a',0]}},'s':{'class_type':'SaveImage','inputs':{'images':['b',0],'filename_prefix':'probe'}}},'images':{'a':{'width':1024,'height':1024,'rgb_hex':List.filled(1024*512,'0000ffff8000').join()}}});
  if(large['executed']!=true)throw StateError('高解像度画像グラフ検査失敗');
  final hd=await MeshTexture.fromEncoded(base64Decode((large['outputs'] as List).single['png'] as String),dimensionLimit:1024);
  if(hd.width!=1024||hd.height!=1024||hd.rgbHex!=List.filled(1024*512,'ffff00007fff').join())throw StateError('高解像度画像の画素検査不一致');
}
// Foundation JP-Extra frontend: trusted bundled source only. No user Python.
Future<Json> runBundledAivisFrontend(Json request)async{
  final legacy=await rootBundle.loadString('assets/embedded_python/avs_japanese_frontend343.py');
  final adapter=await rootBundle.loadString('assets/embedded_python/mobile_aivis_frontend.py');
  final metadata=await rootBundle.loadString('assets/embedded_python/aivmx_metadata278.py');
  return _runBundled('$legacy\n$metadata\n$adapter',jsonEncode(request));
}
Future<Json> runBundledAivisScore(Json request)async{
  final source=await rootBundle.loadString('assets/embedded_python/aivis_score296.py');
  return _runBundled(source,jsonEncode(request));
}
Future<Json> runBundledMobileWheels(Json request)async{
  final source=await rootBundle.loadString('assets/embedded_python/dependency_setup.py');
  final adapter=await rootBundle.loadString('assets/embedded_python/mobile_wheels285.py');
  if(request['op']=='fixed_execute'){
    if(!bundledFixedWheelExecutionSupported)throw UnsupportedError('固定wheel実行未対応');
    return inferenceMemory.run(const MemoryNeed('固定純Python実行検査',512*memoryMiB),()=>_runBundled('$source\n$adapter',jsonEncode(request)));
  }
  return _runBundled('$source\n$adapter',jsonEncode(request));
}
Future<Json> runBundledTetoPreparation(Json request)async{
  final source=await rootBundle.loadString('assets/embedded_python/mobile_teto281.py');
  return _runBundled(source,jsonEncode(request));
}
Future<Json> _runBundled(String source,String request)async{
  if(!bundledWorkflowAvailable)throw StateError('$bundledWorkflowDescription の実行ライブラリ不足');
  if(_bundledBusy)throw StateError('内蔵CPython処理中');_bundledBusy=true;
  try{
    final home=await prepareBundledWorkflowHome();
    return await Isolate.run(()=>_compile(home,source,request));
  }finally{_bundledBusy=false;}
}
Json _compile(String home,String source,String request,{bool session521=false}){
  final lib=openEmbeddedPythonBridge();
  final abi=lib.lookupFunction<Uint32 Function(),int Function()>('avs_python_validation_abi');
  if(abi()!=1)throw StateError('内蔵Python ABI不一致');
  final run=lib.lookupFunction<Pointer<Utf8> Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>),Pointer<Utf8> Function(Pointer<Utf8>,Pointer<Utf8>,Pointer<Utf8>)>(session521?'avs_python_run_session521':'avs_python_compile_graph');
  final free=lib.lookupFunction<Void Function(Pointer<Utf8>),void Function(Pointer<Utf8>)>('avs_python_free');
  final a=home.toNativeUtf8(),b=source.toNativeUtf8(),c=request.toNativeUtf8();Pointer<Utf8> out=nullptr;
  try{out=run(a,b,c);if(out==nullptr)throw StateError('内蔵Python初期化または検証失敗');final reply=jsonDecode(out.toDartString()) as Json;if(reply['ok']!=true)throw FormatException('${reply['error']}');return reply['recipe'] as Json;}
  finally{if(out!=nullptr)free(out);malloc.free(a);malloc.free(b);malloc.free(c);}
}

/// The actual legacy graph validation fixture; does not execute inference.
Future<void> verifyEmbeddedWorkflowEnvironment()async{
  final recipe=await compileInternalWorkflow(r'''{"1":{"class_type":"CheckpointLoaderSimple","inputs":{"ckpt_name":"test.safetensors"}},"2":{"class_type":"CLIPTextEncode","inputs":{"text":"landscape","clip":["1",1]}},"3":{"class_type":"CLIPTextEncode","inputs":{"text":"blur","clip":["1",1]}},"4":{"class_type":"EmptyLatentImage","inputs":{"width":512,"height":384,"batch_size":1}},"5":{"class_type":"KSampler","inputs":{"model":["1",0],"positive":["2",0],"negative":["3",0],"latent_image":["4",0],"seed":123,"steps":12,"cfg":6.5,"sampler_name":"euler_ancestral","scheduler":"karras","denoise":1}},"6":{"class_type":"VAEDecode","inputs":{"samples":["5",0],"vae":["1",2]}},"7":{"class_type":"SaveImage","inputs":{"images":["6",0],"filename_prefix":"ignored"}}}''','', '');
  if(recipe['width']!=512||recipe['sampler']!='euler_a'||(bundledWorkflowSupported&&recipe['dependencyPlan'] is! Map))throw StateError('内蔵Python検証結果不一致');
}
