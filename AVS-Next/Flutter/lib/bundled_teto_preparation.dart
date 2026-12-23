import 'avs_language822.dart';
import 'environment_transfer_recovery.dart';
// Foundation StudioMobileTeto342: official data acquisition + prosody score.
// Preparation alone does not register a speaker; formal host probe is separate.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'bundled_voice.dart';
import 'embedded_ai_runtime.dart';
import 'environment_tasks.dart';
import 'platform/native_library.dart' as platform;

const mobileTetoBankEnvironment='teto.mobile.bank',mobileTetoScoreEnvironment='teto.mobile.score';
const _url='https://kasaneteto.jp/assets/download/utau/TETO-OUset240323.zip';
const _terms='https://kasaneteto.jp/guideline/voice.html';
const _limit=1024*1024*1024;
bool get mobileTetoPreparationAvailable=>platform.environmentLlamaRid==null&&bundledWorkflowAvailable&&bundledVoiceAvailable;
Future<Directory> _root()async=>Directory('${(await platform.applicationDataRoot()).path}/ai-runtime/openutau/mobile281');
Future<String> _hash(File f)async=>(await sha256.bind(f.openRead()).first).toString();
Future<Map<String,dynamic>> _inspect(File f,BundledVoiceCancel cancel)async{
  cancel.check();final result=await runBundledTetoPreparation({'op':'bank','path':f.path});cancel.check();return result;
}
// StudioSetupRecovery445: retry only transient network failures, never integrity errors.
Future<void> _download(File file,BundledVoiceCancel cancel,void Function(String) report)=>
 retrySetupTransfer(()=>_downloadOnce(file,cancel,report),check:cancel.check,report:report);
Future<void> _downloadOnce(File file,BundledVoiceCancel cancel,void Function(String) report)async{
  cancel.check();final client=HttpClient()..connectionTimeout=const Duration(seconds:30)..autoUncompress=false;cancel.client=client;
  try{
    final req=await client.getUrl(Uri.parse(_url)).timeout(const Duration(seconds:30));req.followRedirects=false;req.headers.set('Accept-Encoding','identity');
    final r=await req.close().timeout(const Duration(seconds:30));final length=r.contentLength;
    if(r.statusCode!=200)throw SetupHttpError('公式音源取得失敗',r.statusCode);
    if(length==0||length>_limit)throw StateError('公式音源容量不正');
    final out=await file.open(mode:FileMode.write);var count=0,last=-1;final deadline=DateTime.now().add(const Duration(minutes:20));
    try{await for(final bytes in r.timeout(const Duration(seconds:30))){cancel.check();if(DateTime.now().isAfter(deadline))throw StateError('音源取得時間上限');count+=bytes.length;if(count>_limit||(length>=0&&count>length))throw StateError('音源容量上限');await out.writeFrom(bytes);final step=length>0?count*100~/length:count~/(1024*1024);if(step!=last){last=step;report(length>0?'公式音源取得 $step%':'公式音源取得 $step MiB');}}await out.flush();}finally{await out.close();}
    if(count==0||(length>=0&&count!=length))throw const HttpException('音源転送長不一致');
  }finally{cancel.client=null;client.close(force:true);}
}
Future<Map<String,dynamic>> _tree(File archive,Directory dir,BundledVoiceCancel cancel,{required bool verify})async{
  cancel.check();final r=await runBundledTetoPreparation({'op':verify?'verify_tree':'extract','path':archive.path,'destination':dir.path});cancel.check();return r;
}
// Existing 00.281 archives stay in place; only a verified derived tree is replaced.
Future<void> _prepareTree(File archive,Directory owner,BundledVoiceCancel cancel,void Function(String) report)async{
  final tree=Directory('${owner.path}/expanded282');final type=await FileSystemEntity.type(tree.path,followLinks:false);
  if(type==FileSystemEntityType.directory){
    try{report('展開済み音源のSHA-256再検査');await _tree(archive,tree,cancel,verify:true);return;}
    on FormatException {cancel.check();report('展開済み音源の破損を検出・再構築');}
  }else if(type!=FileSystemEntityType.notFound){throw StateError('展開先が通常のディレクトリではありません');}
  final staging=await owner.createTemp('.expanded-');Directory? backup;var activated=false;
  try{
    report('公式音源を安全に展開・再照合中');await _tree(archive,staging,cancel,verify:false);await _tree(archive,staging,cancel,verify:true);cancel.check();
    if(type==FileSystemEntityType.directory){final recovery=await owner.createTemp('expanded-recovery-');backup=await tree.rename('${recovery.path}/previous');}
    try{cancel.check();await staging.rename(tree.path);activated=true;}catch(_){if(backup!=null)await backup.rename(tree.path);rethrow;}
  }finally{if(!activated&&await staging.exists())await staging.delete(recursive:true);}
}
// Existing cache must match its receipt before reuse. An invalid receipt or
// corrupt/missing archive may be replaced only after a fresh verified download.
Future<Map<String,dynamic>> _verifiedBankReceipt(Directory active)async{
  if(await FileSystemEntity.type(active.path,followLinks:false)!=FileSystemEntityType.directory)throw StateError('音源保存先不正');
  final file=File('${active.path}/bank.zip'),receipt=File('${active.path}/data.json');
  for(final entry in [file,receipt]){
    final type=await FileSystemEntity.type(entry.path,followLinks:false);
    if(type==FileSystemEntityType.notFound)throw const FormatException('音源データ欠落');
    if(type!=FileSystemEntityType.file)throw StateError('音源データ保存先不正');
  }
  if(await file.length()>_limit||await receipt.length()>8192)throw const FormatException('既存音源データ容量不正');
  final rec=jsonDecode(await receipt.readAsString());
  if(rec is! Map||rec['source']!=_url||rec['sha256']!=await _hash(file))throw const FormatException('既存音源SHA-256照合失敗');
  return Map<String,dynamic>.from(rec);
}
Future<bool> setupMobileTetoBank(BuildContext context,{bool forHost=false})async{
  if(!mobileTetoPreparationAvailable)return false;
  try{return await environmentTasks.run<bool>(mobileTetoBankEnvironment,(report)async{
    final yes=await showDialog<bool>(context:context,barrierDismissible:false,builder:(c)=>AlertDialog(title: Text(avsMessage822(context,'gui.98bc8cab23c39885')),content:SelectableText(avsFormat822(context,'format.e26b75b885897e52',{'v1': (_terms).toString(), 'v2': (forHost?avsMessage822(context,'gui.d4de192302b46cff'):avsMessage822(context,'gui.5b4b4165b2380631')).toString()})),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(c,true),child: Text(avsMessage822(context,'gui.c6bcdd8e03ad15f7')))]));
    if(yes!=true||!context.mounted)return null;
    final cancel=BundledVoiceCancel();environmentTasks.setCancellation(mobileTetoBankEnvironment,cancel.stop);Directory? pending;
    try{
      final root=await _root();await root.create(recursive:true);final active=Directory('${root.path}/official');
      final activeType=await FileSystemEntity.type(active.path,followLinks:false);
      if(activeType!=FileSystemEntityType.notFound){
        if(activeType!=FileSystemEntityType.directory)throw StateError('音源保存先不正');
        final file=File('${active.path}/bank.zip');var valid=false;
        try{await _verifiedBankReceipt(active);cancel.check();report('既存音源の再検査');await _inspect(file,cancel);valid=true;}
        on FormatException {cancel.check();report('既存ZIPまたは照合情報の破損・公式音源を再取得');}
        if(valid){await _prepareTree(file,active,cancel,report);cancel.check();return true;}
      }
      final stage=await root.createTemp('.stage-');pending=stage;final file=File('${stage.path}/bank.zip');await _download(file,cancel,report);
      report('ZIP・音声参照・CRCを検査中');final data=await _inspect(file,cancel);final hash=await _hash(file);cancel.check();await _prepareTree(file,stage,cancel,report);
      await File('${stage.path}/data.json').writeAsString(jsonEncode({'source':_url,'terms':_terms,'sha256':hash,'validation':data,'rendererVerified':false,'expandedSchema':282}),flush:true);cancel.check();
      Directory? backup;
      if(await FileSystemEntity.type(active.path,followLinks:false)!=activeType)throw StateError('音源保存先が変更されました');
      if(activeType==FileSystemEntityType.directory){final recovery=await root.createTemp('official-recovery-');cancel.check();backup=await active.rename('${recovery.path}/previous');}
      try{cancel.check();await stage.rename(active.path);pending=null;}catch(_){if(backup!=null)await backup.rename(active.path);rethrow;}
      return true;
    }catch(_){if(cancel.cancelled)return null;rethrow;}finally{if(pending!=null&&await pending.exists())await pending.delete(recursive:true);environmentTasks.setCancellation(mobileTetoBankEnvironment,null);}
  },readyMessage:'公式音源展開・ハッシュ照合成功（合成検査は別工程）')==true;}catch(_){return false;}
}
Future<Map<String,dynamic>> prepareMobileTetoScore(String text,BundledVoiceCancel cancel,{double speed=1,double pitch=0,double intonation=1,double volume=1})async{
  cancel.check();final query=await executeBundledVoice('query',style:3,text:text,cancel:cancel);
  final plan=await runBundledTetoPreparation({'op':'score','phrases':jsonDecode(utf8.decode(query)),'speed':speed,'pitch':pitch,'intonation':intonation,'volume':volume});cancel.check();return plan;
}
Future<bool> setupMobileTetoScore(BuildContext context)async{
  if(!mobileTetoPreparationAvailable)return false;
  if(!await bundledVoicePresent()){if(!context.mounted||!await setupBundledVoice(context))return false;}
  if(!context.mounted)return false;
  try{return await environmentTasks.run<bool>(mobileTetoScoreEnvironment,(report)async{
    final cancel=BundledVoiceCancel();environmentTasks.setCancellation(mobileTetoScoreEnvironment,cancel.stop);
    try{report('Open JTalkから歌唱ノートへの変換を検査中');final plan=await prepareMobileTetoScore('こんにちは。',cancel);final notes=plan['segments'];if(notes is! List||notes.isEmpty||!notes.any((n)=>n is Map&&n['lyric']!='R'))throw StateError('歌唱ノート検査失敗');return true;}catch(_){if(cancel.cancelled)return null;rethrow;}finally{environmentTasks.setCancellation(mobileTetoScoreEnvironment,null);}
  },readyMessage:'日本語韻律→歌唱ノート検査成功（音声生成未接続）')==true;}catch(_){return false;}
}
// One normal action chains the two independently verified prerequisites.
Future<bool> setupMobileTetoPreparation(BuildContext context)async{
  if(!await setupMobileTetoBank(context)||!context.mounted)return false;
  return setupMobileTetoScore(context);
}

const mobileTetoExportEnvironment='teto.mobile.score.export';
/// Export a real editable score, not audio or an OpenUtau installation receipt.
Future<void> exportMobileTetoScore(BuildContext context,{Future<void> Function(Uint8List)? publish,String? publishLabel})async{
  if(!mobileTetoPreparationAvailable)return;
  final active=Directory('${(await _root()).path}/official');
  final archive=File('${active.path}/bank.zip'),receipt=File('${active.path}/data.json'),tree=Directory('${active.path}/expanded282');
  if(!await archive.exists()||!await receipt.exists()||!await tree.exists()||!await bundledVoicePresent()){
    if(!context.mounted)return;
    if(!await setupMobileTetoPreparation(context)){
      if(context.mounted){final error=[environmentTasks.state(mobileTetoBankEnvironment),environmentTasks.state(mobileTetoScoreEnvironment)].where((v)=>v?.phase==EnvironmentPhase.failed).firstOrNull;if(error!=null)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(avsFormat822(context,'format.7c819c7715930b11',{'v1': (error.message).toString()}))));}
      return;
    }
  }
  if(!context.mounted)return;
  var text='こんにちは。';double speed=1,pitch=0,intonation=1,volume=1;
  final input=await showDialog<String>(context:context,builder:(c)=>StatefulBuilder(builder:(c,update)=>AlertDialog(title: Text(avsMessage822(context,'gui.1ad188336d78c52c')),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[ Text(avsMessage822(context,'gui.568cdce6b2364b6a')),TextFormField(initialValue:text,maxLength:120,maxLines:3,onChanged:(v)=>text=v),Text(avsFormat822(context,'format.b696ac569b5fb6d5',{'v1': (speed.toStringAsFixed(2)).toString()})),Slider(value:speed,min:.5,max:2,divisions:30,onChanged:(v)=>update(()=>speed=v)),Text(avsFormat822(context,'format.766837b0131b3d27',{'v1': (pitch.toStringAsFixed(2)).toString()})),Slider(value:pitch,min:-.15,max:.15,divisions:30,onChanged:(v)=>update(()=>pitch=v)),Text(avsFormat822(context,'format.1704d436e303c7e8',{'v1': (intonation.toStringAsFixed(2)).toString()})),Slider(value:intonation,min:0,max:2,divisions:40,onChanged:(v)=>update(()=>intonation=v)),Text(avsFormat822(context,'format.09d15bf63ff65b77',{'v1': (volume.toStringAsFixed(2)).toString()})),Slider(value:volume,min:0,max:2,divisions:40,onChanged:(v)=>update(()=>volume=v))])),actions:[TextButton(onPressed:()=>Navigator.pop(c),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(c,text.trim()),child: Text(avsMessage822(context,'gui.83446e98b1e02b47')))])));
  if(input==null||input.isEmpty||input.length>120||!context.mounted)return;
  try{
    final result=await environmentTasks.run<Map<String,dynamic>>(mobileTetoExportEnvironment,(report)async{
      final cancel=BundledVoiceCancel();environmentTasks.setCancellation(mobileTetoExportEnvironment,cancel.stop);Directory? pending;var committed=false;
      try{
        final rec=await _verifiedBankReceipt(active);cancel.check();
        report('日本語韻律・歌唱ノート生成中');final plan=await prepareMobileTetoScore(input,cancel,speed:speed,pitch:pitch,intonation:intonation,volume:volume);
        report('展開済み音源再照合・alias候補・譜面変換中');final r=await runBundledTetoPreparation({'op':'alias_preflight','path':archive.path,'destination':tree.path,'plan':plan});cancel.check();
        if(r['renderer_verified']!=false||r['alias_candidates'] is! List||r['score'] is! Map||r['lyrics'] is! List||r['legacy_plan'] is! List)throw StateError('譜面検査結果不正');
        final midi=base64Decode(r['midi'] as String);final ust=r['ust'] as String;
        if(midi.length<26||ascii.decode(midi.take(4).toList())!='MThd'||!ust.endsWith('[#TRACKEND]\n'))throw StateError('譜面形式不正');
        final root=Directory('${(await platform.applicationDataRoot()).path}/exports');await root.create(recursive:true);final dir=await root.createTemp('teto-score-');pending=dir;
        await File('${dir.path}/score.mid').writeAsBytes(midi,flush:true);
        await File('${dir.path}/score.ust').writeAsString(ust,flush:true);
        await File('${dir.path}/score.json').writeAsString(jsonEncode(r['score']),flush:true);
        await File('${dir.path}/lyrics.json').writeAsString(jsonEncode(r['lyrics']),flush:true);
        await File('${dir.path}/plan.json').writeAsString(jsonEncode(r['legacy_plan']),flush:true);
        await File('${dir.path}/preflight.json').writeAsString(jsonEncode({'alias_candidates':r['alias_candidates'],'renderer_verified':false,'source_sha256':rec['sha256'],'volume':r['volume'],'prosody':{'speed':speed,'pitch':pitch,'intonation':intonation}}),flush:true);
        cancel.check();committed=true;return {'path':dir.path,'candidates':r['alias_candidates'],'midi':midi};
      }catch(_){if(cancel.cancelled)return null;rethrow;}finally{if(!committed&&pending!=null&&await pending.exists())await pending.delete(recursive:true);environmentTasks.setCancellation(mobileTetoExportEnvironment,null);}
    },readyMessage:'MIDI・UST・歌詞譜面保存成功（歌唱未接続）');
    if(result==null||!context.mounted)return;
    final rows=(result['candidates'] as List).cast<Map>();
    final insert=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title: Text(avsMessage822(context,'gui.4f1af2bbdfc1568b')),content:SizedBox(width:480,child:SingleChildScrollView(child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[SelectableText('${result['path']}\nscore.mid / score.ust / score.json / lyrics.json / plan.json / preflight.json'),const SizedBox(height:12),if(publishLabel!=null)Text(avsFormat822(context,'format.80fe33731d450c5e',{'v1': (publishLabel).toString()})), Text(avsMessage822(context,'gui.344d628b824642f9')),for(final row in rows)Text('${row['lyric']}: ${(row['candidates'] as List).isEmpty?avsMessage822(context,'gui.ae0e0eee71394e75'):(row['candidates'] as List).join(' / ')}')]))),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child: Text(avsMessage822(context,'gui.603bc62f3f34e958'))),if(publish!=null)FilledButton(onPressed:()=>Navigator.pop(c,true),child: Text(avsMessage822(context,'gui.67a225dadf7f5a76')))]));
    if(insert==true&&publish!=null&&context.mounted){
      try{await publish(result['midi'] as Uint8List);if(context.mounted)ScaffoldMessenger.of(context).showSnackBar( SnackBar(content:Text(avsMessage822(context,'gui.050a14e357f94ab8'))));}
      catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(avsFormat822(context,'format.aaf7ab15fd9f8760',{'v1': (e).toString()}))));}
    }
  }catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(avsFormat822(context,'format.c00f086c90feef78',{'v1': (e).toString()}))));}
}

// The official data receipt is revalidated before copying into the actual Core
// singer root. The previous cache stays untouched. No external code is extracted.
Future<String> stageMobileTetoForHost(Directory host,BundledVoiceCancel cancel)async{
 final active=Directory('${(await _root()).path}/official');final rec=await _verifiedBankReceipt(active);cancel.check();
 final archive=File('${active.path}/bank.zip');final digest=rec['sha256'] as String;
 final result=await runBundledTetoPreparation({'op':'stage_host_bank','path':await archive.resolveSymbolicLinks(),'sha256':digest,'destination':host.path});cancel.check();
 if(result['sha256']!=digest)throw StateError('音源照合不一致');return digest;
}

// Only admitted official-bank data can bind a mobile speech receipt.
Future<String> mobileTetoBankDigest()async=>(await _verifiedBankReceipt(Directory('${(await _root()).path}/official')))['sha256'] as String;
