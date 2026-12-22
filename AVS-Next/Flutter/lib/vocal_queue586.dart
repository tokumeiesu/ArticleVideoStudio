import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/widgets.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'core.dart';
import 'dock_services.dart';
import 'daw_runtime.dart';
import 'production_jobs.dart';
import 'generation_analysis.dart' show GeneratedAudio470;
import 'vocal_live599.dart';
import 'vocal_expression600.dart';

String? vocalBindingKey603(VocalTarget586 t){final b=t.asset['legacy']?['midi_plugin_render_v1'];return b is Map?jsonEncode([t.id,t.asset['id'],t.asset['path'],b]):null;}
Future<String?> vocalBindingError603(Json asset)async{
 final b=asset['legacy']?['midi_plugin_render_v1'];if(b is! Map)return null;
 try{
  Future<bool> matches(Object? path,Object? hash,int max)async{if(path is! String||hash is! String)return false;final f=File(path);if(!await f.exists())return false;final n=await f.length();return n>0&&n<=max&&(await sha256.bind(f.openRead()).first).toString()==hash;}
  if(!await matches(b['path'],b['audio_sha256'],64*1024*1024))return '生成済み歌唱音声が欠落または破損';
  if(!await matches(asset['path'],b['source_sha256'],16*1024*1024))return '元のMIDIが変更または欠落';
  return null;
 }catch(e){return '歌唱音声の検証に失敗: $e';}
}
const vocalJob586='歌唱楽器の準備・生成';
typedef VocalTarget586=({String id,String provider,Json asset,Json score});
List<VocalTarget586> vocalTargets586(DockServices s){
 final assets={for(final a in s.items('assets'))a['id']:a};
 final out=<VocalTarget586>[];
 for(final n in s.items('nodes')){final a=assets[n['asset']],m=a?['legacy'];if(a==null||a['kind']!='midi'||m is! Map||m['midi_score'] is! Map||!['OpenUtau','VOICEVOX','AivisSpeech'].contains(m['midi_voice_provider']))continue;final id=n['id'] as String;if(!s.transfers.editable(id))continue;out.add((id:id,provider:m['midi_voice_provider'] as String,asset:a,score:Map<String,dynamic>.from(m['midi_score'] as Map)));}return out;
}
typedef VocalKey586=({String id,String provider,Object? asset,Object? path,String model});
VocalKey586 vocalKey586(VocalTarget586 t)=>(id:t.id,provider:t.provider,asset:t.asset['id'],path:t.asset['path'],model:jsonEncode(vocalModelData600(t.asset)));
// Timeline intervals are absolute in the common Core, including folder children.
// Automatic jobs are ordered by playhead distance; tie order is deterministic.
int vocalDistance596(int tick,int start,int duration)=>tick<start?start-tick:tick>=start+duration?tick-(start+duration)+1:0;
/// One coordinator for the entire workspace, not one timer per piano roll.
class VocalQueue586 extends StatefulWidget{
 const VocalQueue586({super.key,required this.child});final Widget child;
 static VocalQueue586State? of(BuildContext c)=>c.findAncestorStateOfType<VocalQueue586State>();
 @override State<VocalQueue586> createState()=>VocalQueue586State();
}
class VocalQueue586State extends State<VocalQueue586>{
 final _attempted=<VocalKey586>{},_deferred605=<VocalKey586>{};bool _preflight605=false;
 final notices594=ValueNotifier<Map<VocalKey586,String>>({});
 final preview598=ValueNotifier<({VocalKey586 key,GeneratedAudio470 audio})?>(null);
 VocalKey586? _active598;
 VocalLive599? _live599;
 void _retire599(){_live599?.retire();_live599=null;}

 void _preview598(VocalKey586 key,GeneratedAudio470 audio){if(mounted&&_running&&_active598==key&&vocalTargets586(_services).any((t)=>vocalKey586(t)==key))preview598.value=(key:key,audio:audio);}
 void _clearPreview598(){if(preview598.value!=null)preview598.value=null;}
 void _notice594(VocalKey586 key,String message){if(!mounted)return;final next=Map<VocalKey586,String>.of(notices594.value)..removeWhere((k,_)=>k.id==key.id);if(message.isNotEmpty)next[key]=message;notices594.value=next;}
 Timer? _timer;VocalKey586? _scheduled;Object? _epoch;bool _running=false;ProductionJobs? _jobs;
 final _verified603=<String>{};bool _checking603=false;int _repairEpoch603=-1;
 Future<void> _verify603(VocalTarget586 target,String binding,Object? epoch)async{
  try{
   final failure=await vocalBindingError603(target.asset);
   if(!mounted||_epoch!=epoch)return;final s=_services;
   if(!s.writable||s.transport.running||s.transport.monitoring||s.jobs.hasActive)return;
   final latest=vocalTargets586(s).where((t)=>vocalBindingKey603(t)==binding).firstOrNull;if(latest==null)return;
   _verified603.add(binding);
   if(failure!=null){
    final key=vocalKey586(latest);_attempted.remove(key);
    _notice594(key,'$failure。自動再生成します');
    s.execute({'op':'set_midi_plugin_render','id':latest.id,'expected_revision':s.snapshot['revision']});
   }
  }catch(e){if(mounted)_notice594(vocalKey586(target),'歌唱音声の復旧: $e');}
  finally{_checking603=false;if(mounted)_observe(_services);}
 }

 DockServices get _services=>context.getInheritedWidgetOfExactType<DockServices>()!;
 @override void didChangeDependencies(){super.didChangeDependencies();final s=DockServices.of(context);if(!identical(_jobs,s.jobs)){_jobs?.removeListener(_jobsChanged);_jobs=s.jobs;_jobs!.addListener(_jobsChanged);}_observe(s);}
 void _jobsChanged(){if(mounted)_observe(_services);}
 @override void didUpdateWidget(covariant VocalQueue586 old){super.didUpdateWidget(old);_observe(DockServices.of(context));}
 void _clearTimer(){_timer?.cancel();_timer=null;_scheduled=null;}
 void _observe(DockServices s){
  final epoch=s.raster?.controls.projectEpoch;
  if(_epoch!=epoch){_epoch=epoch;_attempted.clear();_deferred605.clear();_verified603.clear();_clearTimer();_clearPreview598();_retire599();}
  if(_repairEpoch603!=s.transport.vocalRepairEpoch603){_repairEpoch603=s.transport.vocalRepairEpoch603;_verified603.clear();}
  if(preview598.value!=null&&(s.transport.running||s.transport.monitoring||!vocalTargets586(s).any((t)=>vocalKey586(t)==preview598.value?.key)))_clearPreview598();
  if(_live599!=null&&(!vocalTargets586(s).any((t)=>vocalKey586(t)==_active598)||s.jobs.get(vocalJob586)?.status==ProductionStatus.cancelling))_retire599();
  if(_running){
   final active=_active598;
   if(active!=null&&!vocalTargets586(s).any((t)=>vocalKey586(t)==active)){
    // Superseded immutable MIDI/model: request real worker cancellation only
    // after the build frame. Never cancel a newer job or an unrelated job.
    scheduleMicrotask((){if(mounted&&_running&&_active598==active&&!vocalTargets586(_services).any((t)=>vocalKey586(t)==active))_services.jobs.cancel(vocalJob586);});
   }
   _clearTimer();return;
  }
  if(!s.transport.running)_deferred605.clear();
  if(_preflight605||_checking603||!s.writable||s.transport.monitoring||s.jobs.hasActive){_clearTimer();return;}
  final targets=vocalTargets586(s),keys=targets.map(vocalKey586).toSet();_attempted.removeWhere((k)=>!keys.contains(k));
  final pending=targets.where((t)=>t.asset['legacy']?['midi_plugin_render_v1']==null&&!_attempted.contains(vocalKey586(t))&&(!s.transport.running||!_deferred605.contains(vocalKey586(t)))).toList();
  final tick=s.transport.tick,nodes={for(final n in s.items('nodes'))n['id']:n};
  int distance(VocalTarget586 t){final n=nodes[t.id];return n==null?0x7fffffff:vocalDistance596(tick,n['start'] as int,n['duration'] as int);}
  pending.sort((a,b){final d=distance(a).compareTo(distance(b));return d==0?a.id.compareTo(b.id):d;});
  final target=pending.firstOrNull;
  if(target==null){
   _clearTimer();if(s.transport.running)return;final bindings=targets.map(vocalBindingKey603).whereType<String>().toSet();_verified603.removeWhere((k)=>!bindings.contains(k));
   for(final t in targets){final binding=vocalBindingKey603(t);if(binding==null||_verified603.contains(binding))continue;_checking603=true;final epoch=_epoch;scheduleMicrotask(()=>unawaited(_verify603(t,binding,epoch)));break;}
   return;
  }final key=vocalKey586(target);
  if(_scheduled==key)return;_clearTimer();_scheduled=key;
  _timer=Timer(Duration.zero,()=>unawaited(_run(key)));
 }
 Future<void> _run(VocalKey586 key)async{
  _clearTimer();if(!mounted||_running)return;final s=_services;
  if(!s.writable||s.transport.monitoring||s.jobs.hasActive)return;
  final target=vocalTargets586(s).where((t)=>vocalKey586(t)==key).firstOrNull;if(target==null){_observe(s);return;}
  if(target.asset['legacy']?['midi_plugin_render_v1']!=null||_attempted.contains(key)){_observe(s);return;}
  var preflightReady605=false;
  if(s.transport.running){
   _preflight605=true;bool ready=false;
   try{ready=await vocalReady605(target.provider,target.asset);}finally{_preflight605=false;}
   if(!mounted)return;preflightReady605=ready;final latest=_services;
   if(!ready&&latest.transport.running){_deferred605.add(key);_observe(latest);return;}
   if(!latest.writable||latest.transport.monitoring||latest.jobs.hasActive||!vocalTargets586(latest).any((t)=>vocalKey586(t)==key)){_observe(latest);return;}
  }
  _attempted.add(key);_running=true;_active598=key;_clearPreview598();_notice594(key,'歌唱生成を開始しています…');
  final live=VocalLive599(key.id,key.asset,key.path,key.provider,key.model);_live599=live;s.transport.vocalLive599=live;
  try{await renderVocalInstrument585(context,target.provider,target.id,target.asset,target.score,preflightReady605:preflightReady605,onNotice:(message)=>_notice594(key,message),onPreview598:(audio)=>_preview598(key,audio),onSegment599:(offset,audio){if(mounted&&identical(_live599,live)&&_active598==key)live.publish(offset,audio);});}
  finally{live.retire();if(identical(_live599,live))_live599=null;if(identical(s.transport.vocalLive599,live))s.transport.vocalLive599=null;_running=false;_active598=null;if(mounted){_clearPreview598();_observe(_services);}}
 }
 @override void dispose(){_jobs?.removeListener(_jobsChanged);_clearTimer();_retire599();notices594.dispose();preview598.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>widget.child;
}
