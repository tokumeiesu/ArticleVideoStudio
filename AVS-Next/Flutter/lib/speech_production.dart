import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'audio_jobs.dart';
import 'core.dart';
import 'production_jobs.dart';
import 'environment_voice_execution.dart';
import 'environment_aivis_execution.dart';
import 'bundled_aivis_frontend.dart';
import 'environment_teto_execution.dart';
import 'generation_analysis.dart' show GeneratedAudio470;
import 'speech_sample757.dart';
import 'voicevox_turn795.dart';

const speechJob='speech.dialogue';
const speechProviders=['VOICEVOX','AivisSpeech','重音テト（話し声風）'];
class SpeechVoice {
  const SpeechVoice(this.provider,this.id,this.name,{this.native592=false});
  final bool native592;
  final String provider,name;
  final int id;
  String get key=>'$provider:$id';
}
class SpeechTurn {
  const SpeechTurn(this.id,this.speaker,this.text,{this.speed,this.volume});
  final int id,speaker;
  final String text;
  final double? speed,volume;
}
Uri speechEndpoint(String raw){
  final uri=Uri.tryParse(raw.trim());
  if(uri==null||uri.scheme!='http'||uri.host!='127.0.0.1'||!uri.hasPort||uri.port<1||uri.port>65535||uri.userInfo.isNotEmpty||uri.hasQuery||uri.hasFragment||!(uri.path.isEmpty||uri.path=='/'))throw const FormatException('接続先は http://127.0.0.1:ポート のみ');
  return uri.replace(path:'/');
}
List<SpeechVoice> parseSpeechVoices(String provider,Object? raw){
  if(!speechProviders.contains(provider)||raw is! List||raw.length>4096)throw const FormatException('話者一覧形式不正');
  final out=<SpeechVoice>[],seen=<int>{};
  for(final speaker in raw){
    if(speaker is! Map||speaker['name'] is! String||speaker['styles'] is! List)throw const FormatException('話者形式不正');
    for(final style in speaker['styles'] as List){
      if(style is! Map||style['id'] is! int||style['id']<0||style['id']>0xffffffff||style['name'] is! String)throw const FormatException('スタイル形式不正');
      if(style['type']!=null&&style['type']!='talk')continue;
      final id=style['id'] as int;
      if(!seen.add(id)||out.length>=4096)throw const FormatException('話者ID重複・上限');
      final name='${speaker['name']} / ${style['name']}';
      if(name.runes.length>256)throw const FormatException('話者名上限');
      out.add(SpeechVoice(provider,id,name));
    }
  }
  if(out.isEmpty)throw const FormatException('利用可能な話者がありません');
  return out;
}
/// App-owned speech clients; the legacy endpoint argument is never used to
/// contact an external engine. Aivis owns a private loopback session per job.
abstract interface class SpeechDiagnosticsClient757 {
  Future<List<SpeechVoice>> voices(String provider,Uri endpoint);
  Future<Uint8List> synthesize(Uri endpoint,SpeechVoice voice,String text,double speed,double volume);
  Future<void> close();
  void cancel();
}
class LocalSpeechClient implements SpeechDiagnosticsClient757 {
  LocalSpeechClient({this.internal=false});
  final bool internal;
  final InstalledVoicevox _voicevox=InstalledVoicevox();
  InstalledAivis _aivis=InstalledAivis();
  bool _desktopAivisUsed=false;
  // Aivis holds an exclusive model admission across consecutive utterances.
  // Release it before another provider loads its own model.
  Future<void> _switchSpeechProvider(String provider)async{
    if(provider=='AivisSpeech'&&!bundledAivisAcousticAvailable){_desktopAivisUsed=true;return;}
    if(_desktopAivisUsed){await _aivis.close();check();_aivis=InstalledAivis();_desktopAivisUsed=false;}
  }
  final BundledAivisClient _mobileAivis=BundledAivisClient();
  final InstalledTeto _teto=InstalledTeto();
  bool _cancelled=false;
  void check(){if(_cancelled)throw const ProductionCancelled();}
  void cancel(){_cancelled=true;_voicevox.cancel();_aivis.cancel();_mobileAivis.cancel();_teto.cancel();}
  Future<void>? _closeFuture567;
  Future<void> close()=>_closeFuture567??=_close567();
  Future<void> _close567()async{_voicevox.cancel();_teto.cancel();_mobileAivis.cancel();await _aivis.close();}
  Future<List<SpeechVoice>> voices(String provider,Uri endpoint)async{
    check();if(!internal)throw UnsupportedError('外部音声サーバー接続は廃止');
    await _switchSpeechProvider(provider);check();
    if(provider=='VOICEVOX')return parseSpeechVoices(provider,jsonDecode(utf8.decode(await _voicevox.execute('voices'))));
    if(provider=='AivisSpeech')return parseSpeechVoices(provider,jsonDecode(utf8.decode(await (bundledAivisAcousticAvailable?_mobileAivis.execute('voices'):_aivis.execute('voices')))));
    if(provider==speechProviders[2])return parseSpeechVoices(provider,jsonDecode(utf8.decode(await _teto.execute('voices'))));
    throw UnsupportedError('内蔵音声エンジン未接続');
  }
  Future<Uint8List> synthesize(Uri endpoint,SpeechVoice voice,String text,double speed,double volume)async{
    check();if(!internal)throw UnsupportedError('外部音声サーバー接続は廃止');
    await _switchSpeechProvider(voice.provider);check();
    if(voice.provider=='VOICEVOX')return synthesizeVoicevoxTurn795(text,(segment)=>_voicevox.execute('synthesize',style:voice.id,text:segment,speed:speed,volume:volume),check);
    if(voice.provider=='AivisSpeech')return bundledAivisAcousticAvailable?_mobileAivis.execute('synthesize',style:voice.id,text:text,speed:speed,volume:volume):_aivis.execute('synthesize',style:voice.id,text:text,speed:speed,volume:volume);
    if(voice.provider==speechProviders[2])return _teto.execute('synthesize',style:voice.id,text:text,speed:speed,volume:volume);
    throw UnsupportedError('内蔵音声エンジン未接続');
  }
}
/// Owned by the workspace shell, not by an individual dock or preset.
class SpeechProduction extends ChangeNotifier {
  SpeechProduction({SpeechDiagnosticsClient757 Function()? createDiagnosticsClient}):
    _createDiagnosticsClient=createDiagnosticsClient??_localDiagnosticsClient757;
  static SpeechDiagnosticsClient757 _localDiagnosticsClient757()=>LocalSpeechClient(internal:true);
  final SpeechDiagnosticsClient757 Function() _createDiagnosticsClient;
  final _checked757=<String,GeneratedAudio470>{};
  final _checkStatus757=<String,String>{};
  final _checking757=<String>{},_cancelled757=<String>{};
  final _endpoints={'VOICEVOX':'http://127.0.0.1:50021','AivisSpeech':'http://127.0.0.1:10101',speechProviders[2]:'http://127.0.0.1:1'};
  final _catalog=<String,List<SpeechVoice>>{};
  final _status=<String,String>{};
  final _cast=<SpeechVoice?>[null];
  final _turns=<SpeechTurn>[];
  final _probing=<String>{};
  final _probes=<String,SpeechDiagnosticsClient757>{};
  double _speed=1,_volume=1;
  int _gap=200,_nextTurn=0;
  bool _closed=false,_generating=false,_resetPending=false;
  bool get generating=>_generating;
  String endpoint(String provider)=>_endpoints[provider]!;
  String status(String provider)=>_status[provider]??'未確認';
  bool probing(String provider)=>_probing.contains(provider);
  List<SpeechVoice> get voices=>[for(final list in _catalog.values)...list];
  List<SpeechVoice?> get cast=>List.unmodifiable(_cast);
  List<SpeechTurn> get turns=>List.unmodifiable(_turns);
  double get speed=>_speed;double get volume=>_volume;int get gap=>_gap;
  void _notify(){if(!_closed)notifyListeners();}
  void _editable(){if(_closed||_generating)throw StateError('音声制作中');}
  void setEndpoint(String provider,String raw){_editable();if(!speechProviders.contains(provider)||probing(provider))throw StateError('接続確認中');final next=speechEndpoint(raw).toString();if(next==_endpoints[provider])return;_endpoints[provider]=next;_checked757.remove(provider);_checkStatus757.remove(provider);_catalog.remove(provider);_status.remove(provider);for(var i=0;i<_cast.length;i++){if(_cast[i]?.provider==provider)_cast[i]=null;}_notify();}
  Future<void> probe(String provider)async{
    if(_closed||_generating||probing(provider))return;
    _checked757.remove(provider);_checkStatus757.remove(provider);
    final client=_createDiagnosticsClient();_probes[provider]=client;_probing.add(provider);_status[provider]='接続確認中';_notify();
    try{final list=await client.voices(provider,speechEndpoint(endpoint(provider)));await client.close();if(_closed)return;_catalog[provider]=list;for(var i=0;i<_cast.length;i++){final v=_cast[i];if(v?.provider==provider){_cast[i]=list.where((x)=>x.id==v!.id).firstOrNull;}}_status[provider]='接続済み・${list.length}スタイル（合成未確認）';}
    catch(e){if(_closed)return;_catalog.remove(provider);for(var i=0;i<_cast.length;i++){if(_cast[i]?.provider==provider)_cast[i]=null;}_status[provider]='未接続: $e';}
    finally{try{await client.close();}finally{_probes.remove(provider);_probing.remove(provider);_notify();}}
  }

  GeneratedAudio470? checkedAudio757(String provider)=>_checked757[provider];
  String audioCheckStatus757(String provider)=>_checkStatus757[provider]??'合成未確認';
  bool audioChecking757(String provider)=>_checking757.contains(provider);
  bool canCheckAudio757(String provider)=>!_closed&&!_generating&&_probing.isEmpty&&(_catalog[provider]?.isNotEmpty??false);
  void cancelAudioCheck757(String provider){
    if(_checking757.contains(provider)){_cancelled757.add(provider);_probes[provider]?.cancel();}
  }
  Future<void> checkAudio757(String provider)async{
    if(!canCheckAudio757(provider))return;
    final voice=_catalog[provider]!.first,client=_createDiagnosticsClient(),uri=speechEndpoint(endpoint(provider));
    _checked757.remove(provider);_checkStatus757[provider]='試し生成中…';
    _checking757.add(provider);_probing.add(provider);_probes[provider]=client;_notify();
    try{
      final bytes=await client.synthesize(uri,voice,'アーティクルビデオスタジオの、音声テストです。',1,1);
      await client.close();
      // close() disposes the owned worker and internally cancels its objects.
      // Read an explicit user cancel token separately before publishing.
      if(_closed)return;
      if(_cancelled757.contains(provider))throw const ProductionCancelled();
      final sample=checkedSpeechSample757(bytes,provider);
      _checked757[provider]=sample;
      _checkStatus757[provider]='音声生成を確認済み';
    }catch(e){
      if(!_closed)_checkStatus757[provider]=(_cancelled757.contains(provider)||e is ProductionCancelled)?'試し生成を中止':'合成できませんでした: $e';
    }finally{
      try{await client.close();}finally{
        _cancelled757.remove(provider);_checking757.remove(provider);_probing.remove(provider);_probes.remove(provider);_notify();
      }
    }
  }

  void setCount(int count){_editable();if(count<1||count>6)throw RangeError.range(count,1,6);if(_turns.any((t)=>t.speaker>=count))throw StateError('対象話者の発話を先に削除してください');while(_cast.length<count){_cast.add(null);}while(_cast.length>count){_cast.removeLast();}_notify();}
  void setVoice(int slot,String? key){_editable();_cast[slot]=voices.where((v)=>v.key==key).firstOrNull;_notify();}
  bool addTurn(int speaker,{String text=''}){_editable();if(_turns.length>=100||speaker<0||speaker>=_cast.length||text.length>4000||text.contains('\u0000'))return false;_turns.add(SpeechTurn(++_nextTurn,speaker,text));_notify();return true;}
  void editTurn(int index,String text){_editable();final old=_turns[index];_turns[index]=SpeechTurn(old.id,old.speaker,text,speed:old.speed,volume:old.volume);_notify();}
  void setTurnAudio(int id,double speed,double volume){_editable();final i=_turns.indexWhere((t)=>t.id==id);if(i<0)return;final old=_turns[i];_turns[i]=SpeechTurn(old.id,old.speaker,old.text,speed:speed.clamp(.5,2).toDouble(),volume:volume.clamp(0,2).toDouble());_notify();}
  void reorderTurn(int id,int target){_editable();final i=_turns.indexWhere((t)=>t.id==id);if(i<0||target<0||target>=_turns.length||i==target)return;final turn=_turns.removeAt(i);_turns.insert(target,turn);_notify();}
  void deleteTurn(int index){_editable();_turns.removeAt(index);_notify();}
  void moveTurn(int index,int delta){_editable();final to=index+delta;if(to<0||to>=_turns.length)return;final turn=_turns.removeAt(index);_turns.insert(to,turn);_notify();}
  /// Replace only after a fully validated, explicitly approved AI draft.
  void replaceTurns(List<(int,String)> lines){_editable();if(lines.isEmpty||lines.length>100||lines.any((t)=>t.$1<0||t.$1>=_cast.length||_cast[t.$1]==null||t.$2.trim().isEmpty)||lines.fold<int>(0,(n,t)=>n+t.$2.runes.length)>12000)throw const FormatException('台本の話者・文字数が範囲外');_turns..clear()..addAll([for(final t in lines)SpeechTurn(++_nextTurn,t.$1,t.$2.trim())]);_notify();}
  void setSpeed(double v){_editable();_speed=v.clamp(.5,2).toDouble();_notify();}
  void setVolume(double v){_editable();_volume=v.clamp(0,2).toDouble();_notify();}
  void setGap(int v){_editable();_gap=v.clamp(0,5000).toInt();_notify();}
  bool get ready=>!_closed&&!_generating&&_probing.isEmpty&&_turns.isNotEmpty&&_turns.length<=100&&_turns.every((t)=>t.text.trim().isNotEmpty&&_cast[t.speaker]!=null&&(_cast[t.speaker]!.provider!=speechProviders[2]||utf8.encode(t.text.trim()).length<=1024))&&_turns.fold<int>(0,(n,t)=>n+t.text.runes.length)<=12000;
  void resetDraft(){if(_generating){_resetPending=true;return;}_turns.clear();_cast..clear()..add(null);_notify();}
  Future<void> generate(ProductionJobs jobs,Future<Directory> Function() dataRoot,void Function(List<Json>,int) publish)async{
    if(!ready)throw StateError('話者と発話（最大100件・12000文字）を確認してください');
    await _generate901(jobs,dataRoot,publish,List<SpeechTurn>.of(_turns));
  }
  Future<void> generateSingle901(ProductionJobs jobs,Future<Directory> Function() dataRoot,
      void Function(List<Json>,int) publish,String input,int slot,SpeechVoice approved)async{
    final text=input.trim();
    if(_closed||_generating||_probing.isNotEmpty||slot<0||slot>=_cast.length||
       _cast[slot]?.key!=approved.key||_cast[slot]?.name!=approved.name||_cast[slot]?.native592!=approved.native592){
      throw StateError('確認時の話者または音声設定が変わりました');
    }
    if(text.isEmpty||text.runes.length>2000||text.contains('\u0000')||
        (approved.provider==speechProviders[2]&&utf8.encode(text).length>1024)){
      throw const FormatException('選んだ話者で読める長さの原稿を入力してください');
    }
    await _generate901(jobs,dataRoot,publish,[SpeechTurn(0,slot,text)],name901:'AI 読み上げ');
  }
  Future<void> _generate901(ProductionJobs jobs,Future<Directory> Function() dataRoot,
      void Function(List<Json>,int) publish,List<SpeechTurn> turns,{String? name901})async{
    final cast=List<SpeechVoice?>.of(_cast),endpoints=Map<String,String>.of(_endpoints);
    final speed=_speed,volume=_volume,gap=_gap;
    final client=LocalSpeechClient(internal:true);_generating=true;_notify();
    try{await jobs.run<void>(speechJob,(report)async{
      Directory? stage;var committed=false;
      try{
        final used={for(final t in turns)cast[t.speaker]!.provider};
        for(final provider in used){final list=await client.voices(provider,speechEndpoint(endpoints[provider]!));if(turns.any((t){final v=cast[t.speaker]!;return v.provider==provider&&!list.any((x)=>x.id==v.id);}))throw StateError('$provider の話者が変わりました');}
        client.check();final root=Directory('${(await dataRoot()).path}/assets');await root.create(recursive:true);stage=await root.createTemp('speech-');
        final clips=<Json>[];var totalBytes=0;
        for(var i=0;i<turns.length;i++){
          final turn=turns[i],voice=cast[turn.speaker]!;final body=await client.synthesize(speechEndpoint(endpoints[voice.provider]!),voice,turn.text.trim(),turn.speed??speed,turn.volume??volume);
          totalBytes+=body.length;if(totalBytes>128*1024*1024)throw const FormatException('合計音声容量上限');client.check();
          final wav=File('${stage.path}/$i.wav'),opus=File('${stage.path}/$i.opus');await wav.writeAsBytes(body,flush:true);
          await runAudioJob({'op':'convert_opus','source':wav.path,'path':opus.path});client.check();await wav.delete();
          clips.add({'name':name901??'${String.fromCharCode(65+turn.speaker)} 発話 ${i+1}','path':opus.path,'provider':voice.provider,'style_id':voice.id,'text':turn.text.trim()});
          report.report((i+1)*95~/turns.length);
        }
        await client.close();client.check();if(_closed)throw const ProductionCancelled();publish(clips,gap);committed=true;
      }finally{if(!committed&&stage!=null&&await stage.exists())await stage.delete(recursive:true);}
    },onCancel:client.cancel);}finally{try{await client.close();}finally{_generating=false;if(_resetPending){_resetPending=false;resetDraft();}else{_notify();}}}
  }
  /// Reuse the same engine ownership as dialogue production without modifying the user's draft.
  Future<T> withDeckSpeech567<T>(ProductionJobs jobs,Future<T> Function(LocalSpeechClient,ProductionReporter) work,void Function(void Function()?) registerCancel)async{
    _editable();if(_probing.isNotEmpty)throw StateError('話者の検査中です');
    final client=LocalSpeechClient(internal:true);_generating=true;_notify();registerCancel(client.cancel);
    try{return await jobs.run<T>(speechJob,(report)=>work(client,report),onCancel:client.cancel);}
    finally{registerCancel(null);try{await client.close();}finally{_generating=false;if(_resetPending){_resetPending=false;resetDraft();}else{_notify();}}}
  }
  @override void dispose(){_closed=true;for(final client in _probes.values){client.cancel();}super.dispose();}
}
