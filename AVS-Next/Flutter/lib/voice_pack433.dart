import 'avs_language822.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'environment_tasks.dart';
import 'voice_pack_pins433.dart';
import 'inference_memory.dart';
import 'bundled_voice.dart' show installBundledPack433;
import 'environment_voice_execution.dart';
import 'environment_speech.dart';
import 'environment_python.dart';
import 'platform/native_library.dart' as platform;
const voicePacks433=<int,String>{
 0:"四国めたん / ずんだもん / 春日部つむぎ / 雨晴はう",
 1:"冥鳴ひまり",
 2:"九州そら",
 3:"波音リツ / 中国うさぎ",
 4:"玄野武宏 / 剣崎雌雄",
 5:"四国めたん・ずんだもん・九州そら（ささやき等）",
 6:"No.7",
 7:"後鬼",
 8:"WhiteCUL",
 9:"白上虎太郎",
 10:"玄野武宏（追加スタイル） / ちび式じい",
 11:"櫻歌ミコ / ナースロボ＿タイプＴ",
 12:"†聖騎士 紅桜† / 雀松朱司 / 麒ヶ島宗麟",
 13:"春歌ナナ / 猫使アル / 猫使ビィ",
 14:"栗田まろん / あいえるたん / 満別花丸 / 琴詠ニア",
 15:"青山龍星 / もち子さん / 小夜/SAYO / ずんだもん（追加スタイル）",
 16:"後鬼（追加スタイル）",
 17:"Voidoll",
 18:"ぞん子 / 中部つるぎ",
 19:"離途 / 黒沢冴白",
 20:"ユーレイちゃん",
 21:"東北ずん子 / 東北きりたん / 東北イタコ / 猫使（追加スタイル）",
 22:"あんこもん",
 23:"あんこもん（ささやき）",
 24:"夜語トバリ / 暁記ミタマ / 里石ユカ",
};
Future<bool> installVoicePack433(BuildContext context,int number)async{
 if(!voicePacks433.containsKey(number)||(platform.environmentLlamaRid==null&&!bundledVoiceAvailable))return false;
 if(!context.mounted)return false;
 final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:Text(voicePacks433[number]!),content: Text(avsMessage822(context,'gui.f1b0caa4be0b5674')),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(c,true),child: Text(avsMessage822(context,'gui.98c5ce89799b6aa0')))]));
 if(ok!=true||!context.mounted)return false;
 if(!await voicevoxInstallPresent()){if(!context.mounted||!await setupSpeechRuntime(context,voicevoxEnvironment))return false;}
 if(!context.mounted)return false;
 if(bundledVoiceAvailable)return installBundledPack433(number);
 try{return await inferenceMemory.runExclusiveSetup('VOICEVOX音源検査',()=>environmentTasks.run<bool>('voicevox.pack.$number',(report)async{
  final root=await voicevoxRuntimeRoot(),path=jsonDecode(await File('${root.path}/python-path.json').readAsString()) as String;await verifyDesktopPython(path);
  final job=await Directory.systemTemp.createTemp('avs-voice-pack-');Process? proc;
  try{for(final n in ['llama_install.py','runtime_install.py','voice_worker.py','voice_run.py','inference_budget.py','voice_pack433.py']){await File('${job.path}/$n').writeAsString(await rootBundle.loadString('assets/environment/$n'),flush:true);}
   final p=await Process.start(path,['-I','-X','utf8','-S','-B','-u','${job.path}/voice_run.py',root.path,job.path,'pack:$number'],workingDirectory:job.path,runInShell:false);proc=p;environmentTasks.setCancellation('voicevox.pack.$number',()=>p.kill());
   final errors=<String>[];final drains=Future.wait([p.stdout.transform(const Utf8Decoder(allowMalformed:true)).transform(const LineSplitter()).forEach(report),p.stderr.transform(const Utf8Decoder(allowMalformed:true)).transform(const LineSplitter()).forEach((s){errors.add(s);if(errors.length>20)errors.removeAt(0);})]);
   final code=await p.exitCode.timeout(const Duration(minutes:60));await drains;if(code!=0)throw StateError(errors.join('\n'));return true;
  }finally{proc?.kill();await job.delete(recursive:true);}
 }))==true;}catch(_){return false;}
}
bool desktopVoiceReceipt437(String raw,String pin,int size,int modifiedMs){
 final parts=raw.split(':');final ns=parts.length==3?int.tryParse(parts[2]):null;
 return size>0&&parts.length==3&&parts[0]==pin&&int.tryParse(parts[1])==size&&ns!=null&&ns>=0&&ns~/1000000==modifiedMs;
}
/// Display-only receipt recovery. Full file digest and inference admission
/// remain with the runtime; no weights are loaded to populate the catalog.
Future<Set<int>> voicePackReceipts437()async{
 final found=<int>{};
 try{
  final mobile=bundledVoiceAvailable;
  final root=mobile?Directory('${(await platform.applicationDataRoot()).path}/ai-runtime/voicevox/bundled275'):await voicevoxRuntimeRoot();
  Future<bool> regular(String path)async=>await FileSystemEntity.type(path,followLinks:false)==FileSystemEntityType.file;
  if(await FileSystemEntity.type(root.path,followLinks:false)!=FileSystemEntityType.directory)return found;
  for(final e in voicePackPins433.entries){
   try{
    final n=e.key,pin=e.value;
    if(n==0){
     if(mobile){final receipt=File('${root.path}/ready.txt'),file=File('${root.path}/$pin.vvm');if(await regular(receipt.path)&&await receipt.length()==64&&await receipt.readAsString()==pin&&await regular(file.path)&&await file.length()>0)found.add(n);}
     else{final base='${root.path}/0.16.4',manifest=File('$base/voicevox/manifest.json'),receipt=File('$base/.avs-receipt.json'),file=File('$base/voicevox/0.vvm');if(await regular(manifest.path)&&await manifest.length()<1024*1024&&await regular(receipt.path)&&await regular(file.path)&&await file.length()>0){final m=jsonDecode(await manifest.readAsString());if(m is Map&&m['models'] is List&&(m['models'] as List).whereType<Map>().any((v)=>v['file']=='0.vvm'&&v['sha256']==pin))found.add(n);}}
     continue;
    }
    final file=File(mobile?'${root.path}/$pin.vvm':'${root.path}/packs433/$n.vvm'),receipt=File(mobile?'${root.path}/$pin.ready433':'${root.path}/packs433/$n.ready');
    if(!await regular(file.path)||!await regular(receipt.path)||await receipt.length()>1024*1024)continue;
    final stat=await file.stat();if(stat.size<=0)continue;
    if(mobile){final m=jsonDecode(await receipt.readAsString());if(m is Map&&m['sha']==pin&&m['size']==stat.size&&m['modified']==stat.modified.microsecondsSinceEpoch&&m['rows'] is List&&(m['rows'] as List).isNotEmpty)found.add(n);}
    else if(desktopVoiceReceipt437(await receipt.readAsString(),pin,stat.size,stat.modified.millisecondsSinceEpoch))found.add(n);
   }catch(_){/* Missing or damaged individual receipt: do not claim installed. */}
  }
 }catch(_){/* Runtime absent or unsupported. */}
 return found;
}
class VoicePackCatalog433 extends StatefulWidget{
 const VoicePackCatalog433({super.key,required this.query,required this.enabled,required this.onInstalled});final String query;final bool enabled;final Future<void> Function() onInstalled;
 @override State<VoicePackCatalog433> createState()=>_VoicePackCatalog433State();
}
class _VoicePackCatalog433State extends State<VoicePackCatalog433>{
 late Future<Set<int>> receipts;
 @override void initState(){super.initState();receipts=voicePackReceipts437();}
 void refresh(){if(mounted)setState(()=>receipts=voicePackReceipts437());}
 @override Widget build(BuildContext context)=>ListenableBuilder(listenable:environmentTasks,builder:(context,_)=>FutureBuilder<Set<int>>(future:receipts,builder:(context,snapshot){final recorded=snapshot.data??const <int>{};return ExpansionTile(title:Text(avsFormat822(context,'format.9226054e4b56cc43',{'v1': (recorded.length).toString()})),children:[TextButton.icon(onPressed:refresh,icon:const Icon(Icons.refresh),label: Text(avsMessage822(context,'gui.fd25f7cab206fdf0'))),if(snapshot.connectionState==ConnectionState.waiting)const LinearProgressIndicator(),for(final e in voicePacks433.entries.where((e)=>e.value.toLowerCase().contains(widget.query.toLowerCase())))_row(context,e.key,e.value,recorded.contains(e.key))]);}));
 Widget _row(BuildContext context,int n,String name,bool recorded){final state=environmentTasks.state('voicevox.pack.$n'),match=RegExp(r'(\d+(?:\.\d+)?)%').firstMatch(state?.message??''),progress=match==null?null:(double.parse(match[1]!)/100).clamp(0.0,1.0).toDouble();final active=state?.active==true;
 return Card(clipBehavior:Clip.antiAlias,child:Stack(children:[if(active&&progress!=null)Positioned.fill(child:FractionallySizedBox(alignment:Alignment.centerLeft,widthFactor:progress,child:ColoredBox(color:Theme.of(context).colorScheme.primaryContainer))),ListTile(title:Text(name),subtitle:Text(active||state?.phase==EnvironmentPhase.failed?state!.message:recorded?avsMessage822(context,'gui.d228bd7c7ff2051f'):avsFormat822(context,'format.f1cf8f7b13691a52',{'v1': (n).toString()})),trailing:active?Text(progress==null?avsMessage822(context,'gui.f466feeeaf33010d'):'${(progress*100).round()}%'):Icon(recorded?Icons.check:Icons.download_outlined),onTap:widget.enabled&&environmentTasks.active==null&&(platform.environmentLlamaRid!=null||bundledVoiceAvailable)?()async{if(await installVoicePack433(context,n)){refresh();await widget.onInstalled();}}:null)]));}
}
