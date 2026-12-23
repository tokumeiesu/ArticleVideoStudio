import 'avs_language822.dart';
import 'environment_transfer_recovery.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'embedded_ai_runtime.dart';
import 'environment_tasks.dart';
import 'environment_embedded_python.dart';
import 'platform/native_library.dart' as platform;

// Foundation StudioLockedWheelE11c: metadata -> approved lock -> fixed bytes
// -> dependency closure verification. Native TLS trust, never import wheels.
class _WheelTransfer {
 bool cancelled=false;HttpClient? client;
 void Function(String) report=(_){ };
 void stop(){cancelled=true;client?.close(force:true);}
 void check(){if(cancelled)throw StateError('wheel取得中断');}
 Future<Uint8List> fetch(Uri uri,int limit,{int? exact})=>
  retrySetupTransfer(()=>_fetchOnce(uri,limit,exact:exact),check:check,report:report);
 Future<Uint8List> _fetchOnce(Uri uri,int limit,{int? exact})async{
  check();if(uri.scheme!='https'||uri.port!=443||uri.userInfo.isNotEmpty||uri.hasQuery||uri.hasFragment||!((uri.host=='pypi.org'&&uri.path.startsWith('/pypi/'))||(uri.host=='files.pythonhosted.org'&&uri.path.startsWith('/packages/'))))throw StateError('wheel配布先不正');
  final http=HttpClient()..connectionTimeout=const Duration(seconds:20)..autoUncompress=false;client=http;
  final deadline=DateTime.now().add(const Duration(seconds:90));
  try{final req=await http.getUrl(uri).timeout(const Duration(seconds:20));req.followRedirects=false;req.headers.set('Accept-Encoding','identity');final response=await req.close().timeout(const Duration(seconds:20));
   if(response.statusCode!=200)throw SetupHttpError('wheel',response.statusCode);
   if(response.contentLength>limit||(exact!=null&&response.contentLength>=0&&response.contentLength!=exact))throw StateError('wheel 容量不一致');
   final buffer=BytesBuilder(copy:false);await for(final bytes in response.timeout(const Duration(seconds:20))){check();if(DateTime.now().isAfter(deadline)||buffer.length+bytes.length>limit)throw StateError('wheel取得上限');buffer.add(bytes);}
   check();if((response.contentLength>=0&&buffer.length!=response.contentLength)||(exact!=null&&buffer.length!=exact))throw const SetupIncompleteTransfer('wheel取得容量不一致');return buffer.takeBytes();
  }finally{client=null;http.close(force:true);}
 }
}
Future<String> _metadata(_WheelTransfer transfer,String name,String? version)async{
 if(!RegExp(r'^[a-z0-9][a-z0-9-]{0,79}$').hasMatch(name)||(version!=null&&!RegExp(r'^[A-Za-z0-9][A-Za-z0-9.!+_-]{0,63}$').hasMatch(version)))throw StateError('パッケージ識別子不正');
 return utf8.decode(await transfer.fetch(Uri.https('pypi.org','/pypi/$name/${version==null?"":"$version/"}json'),4*1024*1024));
}
Future<bool> setupBundledWheels(BuildContext context,{String? defaultRequirements})async{
 if(!bundledWorkflowAvailable)return false;
 try{return await environmentTasks.run<bool>(wheelEnvironment,(report)async{
  final transfer=_WheelTransfer()..report=report;environmentTasks.setCancellation(wheelEnvironment,transfer.stop);
  try{
   final app=await platform.applicationDataRoot();await app.create(recursive:true);final home=await app.resolveSymbolicLinks();final root='$home/ai-runtime/mobile-wheel-cache285';
   Future<Map<String,dynamic>> invoke(Map<String,dynamic> request)async{transfer.check();final result=await runBundledMobileWheels({...request,'root':root});transfer.check();return result;}
   String previous='';try{final current=await invoke({'op':'verify'});previous=wheelApprovalDetails(current['lock'] as Map);}catch(_){transfer.check();}
   if(!context.mounted)return null;
   if(previous.isNotEmpty){if(defaultRequirements!=null)return true;final reuse=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.f6e5c94323610899')),content:SingleChildScrollView(child:SelectableText(avsFormat822(context,'format.9c2cffde316d7ce5',{'v1': (previous).toString()}))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.b36baaf21be94bc7'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.7fe7c79171ab26e8')))]));transfer.check();if(reuse==true)return true;if(reuse==null||!context.mounted)return null;}
   String input='';
   final requirements=defaultRequirements??await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.c172b02350912981')),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[ Text(avsMessage822(context,'gui.364be5fba7898db3')),if(previous.isNotEmpty)Text(avsFormat822(context,'format.30643140e201990c',{'v1': (previous).toString()})),TextField(maxLength:64000,minLines:2,maxLines:5,onChanged:(v)=>input=v,decoration:const InputDecoration(hintText:'packaging==25.0'))])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,input.trim()),child: Text(avsMessage822(context,'gui.3b4ffe02b5e65646')))]));
   if(requirements==null||requirements.isEmpty)return null;
   final catalog=<String,dynamic>{},releases=<String,dynamic>{};Map<String,dynamic>? lock;
   for(var i=0;i<=64;i++){
    final result=await invoke({'op':'resolve','requirements':requirements,'catalog':catalog,'releases':releases});
    if(result['state']=='draft'){lock=Map<String,dynamic>.from(result['lock'] as Map);break;}
    if(result['state']!='metadata'||i==64)throw StateError('依存探索上限');final name=result['name'] as String,version=result['version'] as String?;
    report('PyPI依存探索: $name ${version??""}');final raw=await _metadata(transfer,name,version);final info=await invoke({'op':'metadata','raw':raw,'name':name,'version':version});
    if(version==null){if(catalog.containsKey(name))throw StateError('依存探索重複');catalog[name]=info['versions'];}else{final key='$name==$version';if(releases.containsKey(key))throw StateError('依存探索重複');releases[key]=info['release'];}
    if(utf8.encode(jsonEncode([catalog,releases])).length>4*1024*1024)throw StateError('依存情報容量上限');
   }
   final fixed=lock;if(fixed==null||!context.mounted)return null;
   final approved=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.6ea12ce13c4658b7')),content:SingleChildScrollView(child:SelectableText(avsFormat822(context,'format.beaed3525c651578',{'v1': (wheelApprovalDetails(fixed)).toString()}))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.98c5ce89799b6aa0')))]));
   if(approved!=true)return null;transfer.check();
   for(final p in fixed['packages'] as List){final name=p['name'] as String,version=p['version'] as String;report('wheel検査・取得: $name $version');final common={'lock':fixed,'name':name};if((await invoke({'op':'cached',...common}))['cached']==true)continue;
    final raw=await _metadata(transfer,name,version);final descriptor=await invoke({'op':'file',...common,'raw':raw});final size=descriptor['size'] as int;if(size<1||size>600000)throw StateError('wheel容量上限');final bytes=await transfer.fetch(Uri.parse(descriptor['url'] as String),600000,exact:size);await invoke({'op':'stage',...common,'data':base64Encode(bytes)});
   }
   report('依存関係・wheelキャッシュ全体を再検査中');final result=await invoke({'op':'commit','lock':fixed});if(result['validated']!=true||result['cached']!=true||result['executed']!=false)throw StateError('wheel検証不一致');return true;
  }finally{transfer.stop();environmentTasks.setCancellation(wheelEnvironment,null);}
 },readyMessage:'固定wheel・依存関係検証成功（コード未実行）')==true;}catch(_){return false;}
}

const mobileWheelPlanEnvironment='ai.workflow.wheel.mobile.plan';
Future<void> verifyBundledWheelPlan(BuildContext context)async{
 if(!bundledWorkflowAvailable)return;
 final app=await platform.applicationDataRoot();await app.create(recursive:true);final home=await app.resolveSymbolicLinks();final root='$home/ai-runtime/mobile-wheel-cache285';
 Future<Map<String,dynamic>> invoke(Map<String,dynamic> r)=>runBundledMobileWheels({...r,'root':root});
 try{await invoke({'op':'verify'});}catch(_){if(!context.mounted||!await setupBundledWheels(context))return;}
 if(!context.mounted)return;
 try{await environmentTasks.run<bool>(mobileWheelPlanEnvironment,(report)async{
  var cancelled=false;environmentTasks.setCancellation(mobileWheelPlanEnvironment,(){cancelled=true;});
  try{
   report('固定wheel・インポート候補の照合中');final plan=await invoke({'op':'modules'});if(cancelled||!context.mounted)return null;
   final rows=(plan['modules'] as List).cast<Map>();if(rows.isEmpty)throw StateError('検査可能な純Pythonモジュールなし');
   final selected=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.009eab0be711034e')),content:SizedBox(width:400,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[ Text(avsMessage822(context,'gui.452a5bff15dd9949')),for(final r in rows)ListTile(title:Text('${r["module"]}'),subtitle:Text('${r["package"]}'),onTap:()=>Navigator.pop(ctx,r['module'] as String))]))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e')))]));
   if(selected==null||cancelled)return null;
   report('同梱CPythonで構文・出所検査中');final result=await invoke({'op':'import_plan','module':selected});if(cancelled)return null;
   if(result['syntax_verified']!=true||result['execution_verified']!=false||result['executed']!=false||result['module']!=selected||jsonEncode(result['lock'])!=jsonEncode(plan['lock']))throw StateError('モジュール・固定wheel検査不一致');
   return true;
  }finally{environmentTasks.setCancellation(mobileWheelPlanEnvironment,null);}
 },readyMessage:'モジュール出所・構文検査成功（インポート・実行なし）');}catch(_){/* common state reports failure */}
}

const mobileFixedWheelEnvironment='ai.workflow.wheel.mobile.fixed310';
bool get bundledFixedWheelExecutionAvailable=>bundledWorkflowAvailable&&platform.bundledFixedWheelExecutionSupported;
Future<void> verifyBundledFixedWheel(BuildContext context,{String? fixedModule})async{
 if(!bundledFixedWheelExecutionAvailable)return;
 try{await environmentTasks.run<bool>(mobileFixedWheelEnvironment,(report)async{
  final transfer=_WheelTransfer()..report=report;environmentTasks.setCancellation(mobileFixedWheelEnvironment,transfer.stop);
  try{
   final module=fixedModule??await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.73f809973412086e')),content:Column(mainAxisSize:MainAxisSize.min,children:[ Text(avsMessage822(context,'gui.7b0a9b058e4e1921')),ListTile(title:const Text('six 1.17.0'),subtitle: Text(avsMessage822(context,'gui.c9e113fb85c229ec')),onTap:()=>Navigator.pop(ctx,'six')),ListTile(title:const Text('idna 3.17'),subtitle: Text(avsMessage822(context,'gui.aab7d122136e7b17')),onTap:()=>Navigator.pop(ctx,'idna'))]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e')))]));
   if(module==null||!context.mounted)return null;
   final app=await platform.applicationDataRoot();await app.create(recursive:true);final home=await app.resolveSymbolicLinks();final root='$home/ai-runtime/fixed-probes310/$module/mobile-wheel-cache285';
   Future<Map<String,dynamic>> invoke(Map<String,dynamic> request)async{transfer.check();final result=await runBundledMobileWheels({...request,'module':module,'root':root});transfer.check();return result;}
   final plan=await invoke({'op':'fixed_plan'});final lock=Map<String,dynamic>.from(plan['lock'] as Map);final item=(lock['packages'] as List).single as Map;
   if(plan['module']!=module||item['name']!=module||plan['executed']!=false)throw StateError('固定wheel計画不一致');
   if(!context.mounted||!await approveWheelCode(context,lock,'Android限定・固定wheelの実インポートと関数検査。${plan["cached"]==true?"検証済みキャッシュを使用します。":"PyPIから固定版を取得します。"}'))return null;
   final approved={'lock':lock,'approved':true};
   if(plan['cached']!=true){report('固定wheel取得・照合中');final raw=await _metadata(transfer,module,item['version'] as String);final descriptor=await invoke({'op':'fixed_file',...approved,'raw':raw});final size=descriptor['size'] as int;if(size<1||size>600000)throw StateError('wheel容量上限');final bytes=await transfer.fetch(Uri.parse(descriptor['url'] as String),600000,exact:size);final staged=await invoke({'op':'fixed_stage',...approved,'data':base64Encode(bytes)});if(staged['cached']!=true)throw StateError('固定wheel保存失敗');}
   report('同梱CPythonで固定wheelインポート・関数検査中');final result=await invoke({'op':'fixed_execute',...approved});
   if(result['executed']!=true||result['execution_verified']!=true||result['module']!=module||jsonEncode(result['lock'])!=jsonEncode(lock)||result['probe']!=(module=='six'?'six UTF-8 roundtrip':'IDNA encode/decode roundtrip'))throw StateError('固定wheel実行結果不一致');
   return true;
  }finally{transfer.stop();environmentTasks.setCancellation(mobileFixedWheelEnvironment,null);}
 },readyMessage:'固定純Python wheelの実インポート・関数検査成功');}catch(_){/* common state reports failure */}
}
