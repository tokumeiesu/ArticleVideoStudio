import 'dart:async';
import 'package:flutter/material.dart';
import 'core.dart';
import 'dock_services.dart';
import 'jizura_mv833.dart';
import 'jizura_lyrics839.dart';
import 'jizura_original836.dart';
import 'jizura_preview829.dart';

Json jizuraConfig835(JizuraDraft829 d)=>{'rows':d.manual.cues,'theme':d.mv.theme.name,
 'technique':d.mv.technique.name,'variant':d.mv.variant,'density':d.mv.density,'motion':d.mv.motion,
 'counts':{for(final e in d.mv.cutCounts.entries)e.key.toString():e.value},
 'anchor839':d.manual.anchor839,'lang839':d.manual.language839,'timing839':d.manual.timingConfig839(),'overrides839':d.mv.overrides839,
 'recommend837':d.mv.recommend837,'style837':d.mv.style837,'look837':d.mv.look837,
 'raw836':d.manual.input.text,'timed836':d.manual.timed836,'asset':d.mv.asset,'clip':d.mv.clip,'anchor':d.manual.rows.firstOrNull?.start??d.mv.anchor};

/// Rebind the editor after load/undo or explicit selection. The saved timeline
/// is already authoritative, so restoring widgets never writes a second edit.
void restoreMv835(JizuraDraft829 d,Json? node){
 final mv=d.mv;mv.restoring835=true;
 try{
  mv.reset();mv.folder835=node?['id'] as String?;
  final raw=node?['legacy']?['jizura835'];
  if(raw is! Map){d.manual.reset();return;}
  mv.theme=JizuraTheme833.values.where((v)=>v.name==raw['theme']).firstOrNull??JizuraTheme833.paper;
  mv.technique=JizuraTechnique833.values.where((v)=>v.name==raw['technique']).firstOrNull??JizuraTechnique833.auto;
  mv.recommend837=raw['recommend837'] as String? ?? '';
  mv.style837=raw['style837'] as String? ?? '';
  final look=raw['look837'];if(look is Map)mv.look837=Map<String,dynamic>.from(look);
  mv.density=(raw['density'] as int? ??0).clamp(0,3);
  mv.variant=(raw['variant'] as int? ??0).clamp(0,100000);
  mv.motion=(raw['motion'] as num? ??1).clamp(0.0,1.0).toDouble();
  mv.asset=raw['asset'] as String?;mv.clip=raw['clip'] as String?;
  final original=raw['anchor'] as int? ??0;
  final shift=(node?['start'] as int? ??original)-original;
  mv.anchor=original+shift;
  final counts=raw['counts'];
  if(counts is Map)for(final e in counts.entries){final start=int.tryParse(e.key.toString());final count=e.value;if(start!=null&&count is int&&count>=1&&count<=3)mv.cutCounts[start+shift]=count;}
  final rows=(raw['rows'] as List? ?? []).cast<Map>();
  d.manual.replace([for(final r in rows)(start:(r['start'] as int)+shift,duration:r['duration'] as int,text:r['text'] as String)]);
  final rawText=raw['raw836'];if(rawText is String){d.manual.input.text=rawText;}
  d.manual.timed836=raw['timed836']!=false;d.manual.anchor839=(raw['anchor839'] as int? ?? d.manual.anchor839)+shift;
  d.manual.parsed839=parseJizura839(d.manual.input.text);
  d.manual.language839=raw['lang839'] as String? ?? 'auto';
  if(raw['timing839'] is Map){
   final values=raw['timing839'] as Map;
   d.manual.offset839=(values['offset'] as num?)?.toDouble()??.4;
   d.manual.bpm839=(values['bpm'] as num?)?.toDouble()??0;
   d.manual.lineScale839=(values['lineScale'] as num?)?.toDouble()??1;
   d.manual.snap839=values['snap']!=false;
  }
  if(raw['overrides839'] is Map)mv.overrides839=Map<String,dynamic>.from(raw['overrides839'] as Map);
  final plan=raw['upstream836'];
  if(plan is Map&&plan['cuts'] is List)mv.cuts839=(plan['cuts'] as List).whereType<Map>().map(Map<String,dynamic>.from).toList();

 }catch(_){d.manual.reset();}
 finally{mv.restoring835=false;d.setEnabled(false);mv.touch();}
}

typedef LiveSync835=Future<String?> Function(BuildContext,List<JizuraCut833>,{
 required String? folder,required Json config,required bool Function() alive,required String? soundAsset});
class JizuraLive835 extends StatefulWidget{
 const JizuraLive835({super.key,required this.child,this.sync=syncMvFiles835});
 final LiveSync835 sync;
 final Widget child;
 @override State<JizuraLive835> createState()=>_JizuraLive835State();
}
class _JizuraLive835State extends State<JizuraLive835>{
 Timer? _timer;
 JizuraDraft829? _d;
 int _edit=-1,_motion=-1;
 bool _pending=false,_running=false;
 @override void didChangeDependencies(){
  super.didChangeDependencies();
  final service=DockServices.of(context),d=service.jizuraDraft829;
  if(!identical(_d,d)){
   _d?.manual.removeListener(_changed);_d?.mv.removeListener(_changed);
   _d=d;
   _edit=d?.manual.generation??-1;_motion=d?.mv.version??-1;
   d?.manual.addListener(_changed);d?.mv.addListener(_changed);
  }
  if(_pending&&!service.playing&&service.writable)_schedule();
 }
 void _changed(){
  final d=_d;
  if(d==null||!d.mv.enabled)return;
  if(d.manual.generation==_edit&&d.mv.version==_motion)return;
  _edit=d.manual.generation;_motion=d.mv.version;
  if(d.mv.restoring835||!d.enabled&&d.mv.suppressSync835){_pending=false;_timer?.cancel();return;}
  _pending=true;
  _timer?.cancel();_schedule();
 }
 void _schedule(){
  if(!_pending||_running||_timer?.isActive==true)return;
  _timer=Timer(const Duration(milliseconds:320),_apply);
 }
 Future<void> _apply()async{
  final d=_d;if(!mounted||d==null||!_pending||_running)return;
  final s=DockServices.of(context);
  if(!s.writable||s.transport.running||s.transport.monitoring)return;
  if(!d.manual.valid){_pending=false;return;}
  final edit=d.manual.generation,motionVersion=d.mv.version,revision=s.snapshot['revision'];
  final folder=d.mv.folder835;
  if(folder!=null&&!s.items('nodes').any((n)=>n['id']==folder)){
   _pending=false;return; // Deleted/undone folders are not silently recreated.
  }
  var cuts=planJizura833(d.manual.cues,s.transport.rate,d.mv);
  if(cuts.isEmpty&&folder==null){_pending=false;return;}
  _pending=false;_running=true;d.mv.report835('タイムラインへ反映中…');
  try{
   final config=jizuraConfig835(d);
   Json? appliedOverrides;String? plannerStatus;Json? lookToSave;String? selectedStyle;final roll=d.mv.roll837;
   if(widget.sync==syncMvFiles835&&d.manual.cues.isNotEmpty&&(roll!=null||(d.mv.technique==JizuraTechnique833.auto&&d.mv.density==0&&d.mv.cutCounts.isEmpty))){
    final rate=s.transport.rate;
    try{
     final raw=d.manual.input.text;
     final plan=await JizuraOriginal836.plan({
      'lyrics':raw.isNotEmpty?raw:d.manual.rows.map((r)=>r.text).join('\n'),
      'seed':sourceSeed835+d.mv.variant, 'theme':d.mv.style837.isEmpty?d.mv.theme.name:d.mv.style837,
      'look':d.mv.look837,'direct':d.mv.style837.isNotEmpty,
      'lang':d.manual.language839,'timing839':d.manual.timingConfig839(),'overrides839':d.mv.overrides839,
      'roll':roll,'recommend':d.mv.recommend837,
      'originalFrames':false,
      if(d.manual.timed836)...{
       'starts':[for(final r in d.manual.rows)r.start/rate],
       'lastDur':d.manual.rows.last.duration/rate,
      }else 'offset':d.manual.anchor839/rate,
     },
      alive:()=>mounted&&identical(d,_d)&&d.manual.generation==edit&&d.mv.version==motionVersion&&
        DockServices.of(context).snapshot['revision']==revision&&!DockServices.of(context).transport.running,
      progress:(i,n){if(mounted)d.mv.report835('本家の動画を生成中 $i / $n');});
     if(!mounted||!identical(d,_d))return;
     if(d.manual.generation!=edit||d.mv.version!=motionVersion){_pending=true;return;}
     final result=originalCuts836(plan,rate,d.mv);
     if(result.isNotEmpty){
      cuts=result;
      d.mv.cuts839=(plan['cuts'] as List).whereType<Map>().map(Map<String,dynamic>.from).toList();
      d.manual.detected839=plan['lang839'] as String? ?? '';
      if(plan['overrides839'] is Map){
        appliedOverrides=Map<String,dynamic>.from(plan['overrides839'] as Map);
        config['overrides839']=appliedOverrides;
      }
      final savedPlan={...plan}..remove('_frames')..remove('look')..remove('_movie')..remove('overrides839');
      config['upstream836']=savedPlan;config['anchor']=cuts.first.start;
      if(plan['look'] is Map){lookToSave=Map<String,dynamic>.from(plan['look']);config['look837']=lookToSave;}
      if(plan['style'] is String&&(roll!=null||d.mv.style837.isNotEmpty)){
       selectedStyle=plan['style'] as String;config['style837']=selectedStyle;
      }
      plannerStatus='本家のカット計画をタイムラインのキーフレームに反映';
      if((plan['fontFaces840'] as List?)?.length!=2){plannerStatus='$plannerStatus・一部の共通書体を取得または読み込みできません';}
     }
    }catch(_){plannerStatus='本家の計画を利用できないためAVSの描画を使用';}
   }
   if(!mounted||!identical(d,_d))return;
   final current=DockServices.of(context);
   if(current.snapshot['revision']!=revision||current.transport.running||current.transport.monitoring||!current.writable){_pending=true;return;}
   final source=s.items('assets').where((a)=>a['id']==d.mv.asset&&a['kind']=='audio').firstOrNull;
   final id=await widget.sync(context,cuts,folder:folder,config:config,
    soundAsset:d.mv.clip==null?(source?['id'] as String?):null,
    alive:()=>d.manual.generation==edit&&d.mv.version==motionVersion&&identical(d,_d));
   if(!mounted)return;
   d.mv.folder835=id;
   if(d.manual.generation==edit&&d.mv.version==motionVersion){
    if(appliedOverrides!=null)d.mv.overrides839=appliedOverrides;
    if(lookToSave!=null)d.mv.look837=lookToSave;
    if(selectedStyle!=null)d.mv.style837=selectedStyle;
    if(roll!=null&&lookToSave!=null)d.mv.roll837=null;
   }
   if(d.manual.generation==edit&&d.mv.version==motionVersion){d.setEnabled(false);d.mv.report835(plannerStatus??'タイムラインと同期済み');}
  }catch(e){
   if(!mounted)return;
   final now=DockServices.of(context);
   if(d.manual.generation!=edit||d.mv.version!=motionVersion){
    if(!d.mv.suppressSync835)_pending=true;
   }else if(now.snapshot['revision']!=revision||now.transport.running||now.transport.monitoring||!now.writable){_pending=true;}
   else{d.mv.report835('タイムラインに反映できません: $e');}
  }finally{
   _running=false;if(mounted&&_pending)_schedule();
  }
 }
 @override void dispose(){_timer?.cancel();_d?.manual.removeListener(_changed);_d?.mv.removeListener(_changed);super.dispose();}
 @override Widget build(BuildContext context)=>widget.child;
}

