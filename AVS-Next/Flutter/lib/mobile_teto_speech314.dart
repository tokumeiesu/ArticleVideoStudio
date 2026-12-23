import 'avs_language822.dart';
// Foundation StudioMobileTeto342.Score / Render / Join, using existing native
// ABI311 and the exact shared Python mora converter. Never a fallback TTS.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'bundled_voice.dart';
import 'bundled_teto_preparation.dart';
import 'embedded_ai_runtime.dart';
import 'environment_tasks.dart';
import 'mobile_openutau312.dart';

const mobileTetoSpeechEnvironment='teto.speech';
const _receipt='speech314.json';
const _maxPcm=64*1024*1024-44;
const _preferred=['JapaneseVCVPhonemizer','JapaneseCVVCPhonemizer','JapanesePresampPhonemizer','JapaneseCVPhonemizer','DefaultPhonemizer'];
bool get mobileTetoSpeechAvailable=>mobileOpenUtauAvailable&&bundledVoiceAvailable;

Future<Map<String,dynamic>> _readReceipt()async{
 if(!mobileTetoSpeechAvailable||!await bundledVoicePresent())throw StateError('内蔵音声環境未準備');
 final root=await mobileOpenUtauRoot(),file=File('${root.path}/$_receipt');
 if(await FileSystemEntity.type(file.path,followLinks:false)!=FileSystemEntityType.file||await file.length()>8192)throw StateError('重音テト実音声検査が必要');
 final r=jsonDecode(await file.readAsString());
 if(r is! Map<String,dynamic>||r.length!=4||r['schema']!=314||r['bank']!=await mobileTetoBankDigest()||r['singer'] is! String||r['phonemizer'] is! String||!_preferred.any((n)=>(r['phonemizer'] as String).endsWith('.$n')))throw StateError('重音テト検査記録不一致');
 return r;
}
Future<bool> mobileTetoSpeechPresent()async{try{await _readReceipt();return true;}catch(_){return false;}}

// Join only checked, non-silent stereo PCM. Preserve the original 44.1 kHz
// renderer rate (Foundation used 48 kHz); gain applied once, after synthesis.
// The old C# Math.Round uses midpoint-to-even.
int _gain(int sample,double gain){final x=sample*gain,a=x.abs(),lo=a.floor(),f=a-lo;final rounded=f==0.5?(lo.isEven?lo:lo+1):a.round();return (x<0?-rounded:rounded).clamp(-32768,32767).toInt();}
class MobileTetoWaveJoin {
 MobileTetoWaveJoin(this.volume){if(!volume.isFinite||volume<0||volume>2)throw ArgumentError('音量範囲');}
 final double volume;final _pcm=BytesBuilder(copy:false);int _count=0;bool _done=false;
 void add(Uint8List wav){
  if(_done||_count>=32)throw StateError('音声区間上限');verifyMobileOpenUtauWave(wav);
  final b=ByteData.sublistView(wav);var at=12;
  while(at+8<=wav.length){final n=b.getUint32(at+4,Endian.little),start=at+8;
   if(ascii.decode(wav.sublist(at,at+4))=='data'){
    if(_pcm.length+n>_maxPcm)throw const FormatException('音声容量上限');
    final pcm=Uint8List(n),d=ByteData.sublistView(pcm);
    for(var i=0;i<n;i+=2){d.setInt16(i,_gain(b.getInt16(start+i,Endian.little),volume),Endian.little);}
    _pcm.add(pcm);_count++;return;
   }at=start+n+n%2;
  }throw const FormatException('PCMデータなし');
 }
 Uint8List finish(){
  if(_done||_count==0)throw StateError('音声未生成');_done=true;
  final pcm=_pcm.takeBytes(),wav=Uint8List(44+pcm.length),b=ByteData.sublistView(wav);
  void tag(int at,String s)=>wav.setAll(at,ascii.encode(s));
  tag(0,'RIFF');b.setUint32(4,wav.length-8,Endian.little);tag(8,'WAVE');tag(12,'fmt ');b.setUint32(16,16,Endian.little);b.setUint16(20,1,Endian.little);b.setUint16(22,2,Endian.little);b.setUint32(24,44100,Endian.little);b.setUint32(28,176400,Endian.little);b.setUint16(32,4,Endian.little);b.setUint16(34,16,Endian.little);tag(36,'data');b.setUint32(40,pcm.length,Endian.little);wav.setAll(44,pcm);return wav;
 }
}

class MobileTetoSpeechClient {
 final _cancel=BundledVoiceCancel();final _session=MobileOpenUtauSession();bool _busy=false;
 void check()=>_cancel.check();
 void cancel(){_cancel.stop();_session.cancel();}
 Future<List<List<Map<String,dynamic>>>> plans(String text,double speed,void Function(String) report)async{
  if(!speed.isFinite||speed<.5||speed>2)throw ArgumentError('話速範囲');check();
  final r=await runBundledTetoPreparation({'op':'speech_chunks','text':text});check();final chunks=(r['chunks'] as List).cast<String>();
  final out=<List<Map<String,dynamic>>>[];
  for(final chunk in chunks){check();report('日本語韻律解析 ${out.length+1}/${chunks.length}');final p=await prepareMobileTetoScore(chunk,_cancel,speed:speed);check();final r=await runBundledTetoPreparation({'op':'speech_plan','plan':p});check();out.add((r['plan'] as List).map((x)=>Map<String,dynamic>.from(x as Map)).toList());}
  return out;
 }
 // No overlapping VOICEVOX and WORLDLINE model reservations: analyze all
 // bounded chunks first, then enter the existing native session once.
 Future<Uint8List> synthesize(String text,double speed,double volume)async{
  check();if(_busy)throw StateError('重音テト処理中');_busy=true;
  try{final receipt=await _readReceipt(),join=MobileTetoWaveJoin(volume);final list=await plans(text,speed,(_){});
   return await _session.run((root,registry,digest)async{
    if(digest!=receipt['bank']||!(registry['singers'] as List).any((x)=>x['id']==receipt['singer'])||!(registry['phonemizers'] as List).contains(receipt['phonemizer']))throw StateError('重音テト音源または発音方式変更・再検査が必要');
    for(final plan in list){check();join.add(await _session.render(root,plan,receipt['singer'] as String,receipt['phonemizer'] as String));check();}
    return join.finish();
   },(_){});
  }finally{_busy=false;}
 }
 Future<Uint8List> voices()async{check();await _readReceipt();check();return Uint8List.fromList(utf8.encode(jsonEncode([{'name':'重音テト','styles':[{'id':0,'name':'話し声風','type':'talk'}]}])));}
 Future<bool> probe(void Function(String) report)async{
  final list=await plans('こんにちは。',1,report);
  return _session.run((root,registry,digest)async{
   final singers=(registry['singers'] as List).cast<Map>();final phon=(registry['phonemizers'] as List).cast<String>();
   Object? last;
   for(final singer in singers){for(final name in _preferred){for(final p in phon.where((x)=>x.endsWith('.$name'))){
    check();report('重音テト話し声風実合成検査: ${singer['name']}');
    try{final join=MobileTetoWaveJoin(1);for(final plan in list){check();join.add(await _session.render(root,plan,singer['id'] as String,p));}join.finish();check();}
    catch(e){check();last=e;continue;}
    // Storage errors are not phonemizer failures. Do not repeat synthesis
    // after a valid result or publish an interrupted readiness receipt.
    final target=File('${root.path}/$_receipt');final type=await FileSystemEntity.type(target.path,followLinks:false);if(type!=FileSystemEntityType.notFound&&type!=FileSystemEntityType.file)throw StateError('検査記録保存先不正');
    final tmp=await root.createTemp('speech314-');var published=false;
    try{final f=File('${tmp.path}/receipt.json');await f.writeAsString(jsonEncode({'schema':314,'bank':digest,'singer':singer['id'],'phonemizer':p}),flush:true);check();await f.rename(target.path);published=true;check();return true;}
    catch(_){if(published&&await FileSystemEntity.type(target.path,followLinks:false)==FileSystemEntityType.file)await target.delete();rethrow;}
    finally{await tmp.delete(recursive:true);}
   }}}
   throw StateError('重音テト話し声風実合成検査失敗: $last');
  },report);
 }
}
Future<bool> setupMobileTetoSpeech(BuildContext context)async{
 if(!mobileTetoSpeechAvailable)return false;
 try{
  if(!await bundledVoicePresent()){if(!context.mounted||!await setupBundledVoice(context))return false;}
  if(!context.mounted||!await setupMobileTetoBank(context,forHost:true)||!context.mounted)return false;
  return await environmentTasks.run<bool>(mobileTetoSpeechEnvironment,(report)async{
   final ok=await showDialog<bool>(context:context,barrierDismissible:false,builder:(c)=>AlertDialog(title: Text(avsMessage822(context,'gui.335124477e3dcf03')),content: Text(avsMessage822(context,'gui.6445dba308feea76')),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(c,true),child: Text(avsMessage822(context,'gui.a2ec9c59d324d072')))]));
   if(ok!=true||!context.mounted)return null;
   final client=MobileTetoSpeechClient();environmentTasks.setCancellation(mobileTetoSpeechEnvironment,client.cancel);
   try{return await client.probe(report);}finally{environmentTasks.setCancellation(mobileTetoSpeechEnvironment,null);}
  },readyMessage:'正式WORLDLINE話し声風PCM検査成功')==true;
 }catch(_){return false;}
}
