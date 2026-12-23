import 'avs_language822.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_selector/file_selector.dart';
import 'environment_tasks.dart';
import 'platform/native_library.dart' as platform;

// Port of StudioManagedPythonR141a.ProbeCode / ParseProbe and the approved
// RuntimeInstallV12514 package-manager pattern. This is the desktop worker
// bootstrap only, not the embedded AI Python ABI.
const desktopPythonProbe="import sys,struct,json,platform,venv,ensurepip; print(json.dumps(dict(implementation=sys.implementation.name,version=list(sys.version_info[:3]),bits=struct.calcsize('P')*8,machine=platform.machine(),isolated=bool(sys.flags.isolated),no_site=bool(sys.flags.no_site),ignore_environment=bool(sys.flags.ignore_environment),no_user_site=bool(sys.flags.no_user_site))))";
String parseDesktopPythonProbe(String raw){
  if(raw.length>32768)throw const FormatException('Python診断出力上限');
  final m=jsonDecode(raw) as Map;final v=m['version'];
  if(m['implementation']!='cpython'||m['bits']!=64||v is! List||v.length!=3||v.any((x)=>x is! int)||v[0]!=3||(v[1] as int)<10||(v[1] as int)>13||m['isolated']!=true||m['no_site']!=true||m['ignore_environment']!=true||m['no_user_site']!=true||!['amd64','x86_64','x64','arm64','aarch64'].contains('${m['machine']}'.toLowerCase()))throw const FormatException('非対応CPython ABI（64bit・3.10～3.13）');
  return v.join('.');
}
Future<String> _run(String exe,List<String> args,Duration timeout,{bool strictOutput=true})async{
  final p=await Process.start(exe,args,runInShell:false,workingDirectory:Directory.systemTemp.path);
  final out=<int>[],err=<int>[];var overflow=false;
  final drains=Future.wait([p.stdout.forEach((b){if(out.length+b.length>32768)overflow=true;out.addAll(b.take(32768-out.length));}),p.stderr.forEach((b){err.addAll(b);if(err.length>8192)err.removeRange(0,err.length-8192);})]);
  try{final code=await p.exitCode.timeout(timeout);await drains.timeout(const Duration(seconds:5));if(code!=0||(strictOutput&&overflow))throw StateError('環境準備終了 $code: ${utf8.decode(err,allowMalformed:true)}');return utf8.decode(out,allowMalformed:true);}
  finally{p.kill();}
}
Future<String> desktopCudaInventory545(String exe,String script)async=>_run(exe,['-I','-S','-B',script,'--cuda-inventory545'],const Duration(seconds:15));
Future<String> desktopGraphicsInventory546(String exe,String script,String root,String rid,String backend)async=>_run(exe,['-I','-S','-B',script,'--graphics-inventory546',root,rid,backend],const Duration(seconds:20));
Future<String> verifyDesktopPython(String exe)async=>parseDesktopPythonProbe(await _run(exe,['-I','-S','-B','-c',desktopPythonProbe],const Duration(seconds:20)));
Future<bool> _approve(BuildContext context,String title,String text)async=>await showDialog<bool>(context:context,barrierDismissible:false,builder:(ctx)=>AlertDialog(title:Text(title),content:SingleChildScrollView(child:SelectableText(text)),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.7c68ef8963cad3db')))]))??false;

/// Caller owns the common setup gate. Never nest EnvironmentTasks.run.
Future<String?> resolveDesktopPython(BuildContext context,void Function(String) report)async{
  if(!platform.dawLegacyWorkerSupported)throw UnsupportedError('このOSのデスクトップワーカーは未対応');
  Future<List<String>> candidates()async=>[for(final p in platform.environmentPythonCandidates())if(await File(p).exists())p];
  Future<String?> probe(List<String> paths)async{for(final p in paths){try{final version=await verifyDesktopPython(p);report('CPython $version 検証成功');return p;}catch(_){/* only explicitly approved candidates */}}return null;}
  final known=await candidates();if(!context.mounted)return null;
  if(known.isNotEmpty){if(!await _approve(context,'既存Pythonの検証','AVS専用環境に再利用します。既存パッケージは変更しません。\n${known.join("\n")}'))return null;final found=await probe(known);if(found!=null)return found;}
  if(!context.mounted)return null;
  final plan=platform.environmentPythonInstallCommand();
  if(plan!=null){
    if(!await _approve(context,'Python本体の導入','OSのパッケージ管理でPythonとvenv用依存関係を導入します。OSの権限確認が必要な場合があります。\n${plan.join(" ")}'))return null;
    if(!context.mounted)return null;report('Python本体を導入中');
    await _run(plan.first,plan.sublist(1),const Duration(minutes:20),strictOutput:false);
    report('Python ABI・venv・ensurepipを検査中');final found=await probe(await candidates());if(found!=null)return found;
    throw StateError('導入後に対応Pythonを確認できません。OSのパッケージ状態または再起動後に再検証してください。');
  }
  // Manual fallback only when a package manager is unavailable.
  final file=await openFile();if(file==null||!context.mounted)return null;
  if(!await _approve(context,'Python実行ファイルを検証',file.path))return null;
  await verifyDesktopPython(file.path);return file.path;
}
Future<bool> setupDesktopPython(BuildContext context)async{
  try{return await environmentTasks.run<String>(pythonEnvironment,(report)=>resolveDesktopPython(context,report))!=null;}
  catch(e){return false; /* common state retains actual failure */}
}
