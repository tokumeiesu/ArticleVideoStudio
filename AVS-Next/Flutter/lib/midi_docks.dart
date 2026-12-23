import 'avs_language822.dart';
import 'material_context_menu.dart' show contextChoice,contextItem;
import 'workspace_shortcuts.dart';
import 'package:flutter/services.dart';
import 'package:flutter/gestures.dart' show DragStartBehavior, PointerDeviceKind;
import 'dart:io';
import 'dart:async';
import 'dart:typed_data';
import 'package:flutter_soloud/flutter_soloud.dart';
import 'dart:collection';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'core.dart';
import 'wide_dock_toolbar.dart';
import 'dock_services.dart';
import 'dock_transfer.dart' show InstrumentDrag;
import 'daw_tempo.dart';
import 'daw_instruments.dart';
import 'daw_runtime.dart';
import 'vocal_queue586.dart';
import 'vocal_wave587.dart';
import 'vocal_expression600.dart';
import 'generated_audio_preview470.dart';
import 'generation_analysis.dart' show GeneratedAudio470;
import 'daw_soundfont_setup.dart';
import 'bundled_teto_preparation.dart';
import 'environment_tasks.dart';
import 'audio_jobs.dart';
import 'timeline_folder_rows.dart';
import 'platform/native_library.dart' show applicationDataRoot,dawLegacyWorkerSupported;

Widget buildPianoRoll(String placement)=>const PianoRollDock();
Widget buildInstrumentBrowser(String placement)=>const InstrumentBrowserDock();

const midiInstruments=[InstrumentDrag('内蔵ピアノ',program:0),InstrumentDrag('エレクトリックピアノ',program:4),InstrumentDrag('内蔵オルガン',program:19),InstrumentDrag('内蔵ギター',program:24),InstrumentDrag('ベース',program:32),InstrumentDrag('ドラム',drum:true),InstrumentDrag('重音テト（OpenUtau）',voice:'OpenUtau'),InstrumentDrag('VOICEVOX 読み上げ歌唱',voice:'VOICEVOX'),InstrumentDrag('AivisSpeech 読み上げ歌唱',voice:'AivisSpeech')];
class MidiTarget {
  const MidiTarget(this.node,this.asset,this.score,{this.pool=false});
  final bool pool;
  final Json node,asset,score;
  static MidiTarget? selected(DockServices s){
    final ids=s.snapshot['selection'];if(ids is! List)return null;
    if(ids.isEmpty){for(final a in s.items('assets').where((a)=>a['id']==s.selectedAssetId&&a['kind']=='midi')){final m=a['legacy'];if(m is Map&&m['midi_score'] is Map)return MidiTarget({'id':a['id'],'name':a['name']},a,Map<String,dynamic>.from(m['midi_score'] as Map),pool:true);}return null;}
    if(ids.length!=1)return null;
    for(final n in s.items('nodes').where((n)=>n['id']==ids.single)){
      for(final a in s.items('assets').where((a)=>a['id']==n['asset']&&a['kind']=='midi')){
        final m=a['legacy'];if(m is Map&&m['midi_score'] is Map)return MidiTarget(n,a,Map<String,dynamic>.from(m['midi_score'] as Map));
      }
    }return null;
  }
  int get ppq=>score['ppq'] as int;
  int get end=>score['end'] as int;
  List<Json> get notes=>(score['notes'] as List).cast<Json>();
  bool editable(DockServices s)=>s.writable&&!s.playing&&(pool?s.items('nodes').where((n)=>n['asset']==asset['id']).every((n)=>s.transfers.editable(n['id'] as String)):s.transfers.editable(node['id'] as String));
}
/// SMF local clock (not the project's PPQ480 tempo map).
class MidiClock {
  MidiClock(this.ppq,this.tempos);
  factory MidiClock.fromScore(Json score)=>MidiClock(score['ppq'] as int,(score['tempos'] as List).cast<Json>());
  final int ppq;final List<Json> tempos;
  double seconds(double tick){var at=0,us=500000;var sum=0.0;for(final p in tempos){final t=p['tick'] as int;if(t>tick)break;sum+=(t-at)*us/1000000/ppq;at=t;us=p['us'] as int;}return sum+(math.max(0.0,tick)-at)*us/1000000/ppq;}
  double tickAt(double seconds){var at=0,us=500000;var remain=math.max(0.0,seconds);for(final p in tempos){final t=p['tick'] as int;final dt=(t-at)*us/1000000/ppq;if(remain<dt)return at+remain*1000000*ppq/us;remain-=dt;at=t;us=p['us'] as int;}return at+remain*1000000*ppq/us;}
}
int midiGrid583(int ppq,int division)=>math.max(1,(ppq*4/division).round());
int midiSnap(int tick,int ppq,{int division=16}){final grid=midiGrid583(ppq,division);return ((tick/grid).round()*grid).clamp(0,99999999).toInt();}
double midiSourceTick(MidiTarget t,int position,int rate,{bool repeat=false,int? effectiveStart,int? effectiveEnd}){final n=t.node,start=n['start'] as int,duration=n['duration'] as int;if(position<(effectiveStart??start)||position>=(effectiveEnd??start+duration))return -1;final elapsed=position-start;return MidiClock.fromScore(t.score).tickAt(((n['source_in'] as int)+(repeat?elapsed%duration:elapsed))/rate);}
// Legacy Plan/UST uses fixed 120 BPM while preserving actual source time.
String buildUst(Json score,int track,int channel){
 final notes=(score['notes'] as List).cast<Json>().where((n)=>n['track']==track&&n['channel']==channel).toList()..sort((a,b)=>(a['start'] as int).compareTo(b['start'] as int));
 if(notes.isEmpty||notes.length>128)throw const FormatException('選択トラック・CHは1〜128音符にしてください');
 final clock=MidiClock.fromScore(score),out=StringBuffer('[#VERSION]\nUST Version1.2\nCharset=UTF-8\n[#SETTING]\nTempo=120\nTracks=1\nMode2=True\n');var count=0,end=0,previous=0;
 int tick120(int tick){final sec=clock.seconds(tick.toDouble());if(!sec.isFinite||sec<0||sec>30)throw const FormatException('歌声は開始位置から30秒以内です');return (sec*960).round();}
 void add(int length,int pitch,String lyric,int intensity){if(length<1||length>7680||count>=128)throw const FormatException('1区間8秒以内、休符を含め128区間以内');out.write('[#${(count++).toString().padLeft(4,'0')}]\nLength=$length\nLyric=$lyric\nNoteNum=$pitch\nIntensity=$intensity\n');}
 for(final n in notes){final start=n['start'] as int,length=n['length'] as int,pitch=n['pitch'] as int,v=n['velocity'] as int,lyric=n['lyric'] as String;if(start<previous||length<1||pitch<24||pitch>96||v<1||v>127||lyric.isEmpty||lyric.trim()!=lyric||lyric.length>32||lyric.toLowerCase()=='r'||lyric.runes.any((c)=>c<32||(c>=127&&c<=159)))throw const FormatException('単旋律・音程・歌詞（正確なalias）を確認してください');final a=tick120(start),b=tick120(start+length);if(a<end||b<=a)throw const FormatException('音符の時間分解能が不足しています');while(a>end){final gap=math.min(7680,a-end);add(gap,60,'R',0);end+=gap;}add(b-a,pitch,lyric,(v*100/127).round().clamp(1,100).toInt());end=b;previous=start+length;}
 out.write('[#TRACKEND]\n');return out.toString();
}
Future<void> exportUst(BuildContext context,MidiTarget t,int track,int channel,{ValueChanged<String>? onNotice})async{try{final ust=buildUst(t.score,track,channel);final root=Directory('${(await applicationDataRoot()).path}/exports');await root.create(recursive:true);final dir=await root.createTemp('ust-');final file=File('${dir.path}/score.ust');try{await file.writeAsString(ust,flush:true);}catch(_){await dir.delete(recursive:true);rethrow;}if(context.mounted)onNotice?.call('UST: ${file.path}');}catch(e){if(context.mounted)onNotice?.call('UST: $e');}}


/// SMF lyric events attach to track + start, not a channel or note id.
/// Reject ambiguous new edits before creating a staged MIDI file.
String? midiConflict590(List<Json> notes,{required bool singing}){
  final positions=<(int,int),(int,bool)>{};
  final voices=<(int,int),List<Json>>{};
  for(final n in notes){
    final key=(n['track'] as int,n['start'] as int),prev=positions[key]??(0,false);
    positions[key]=(prev.$1+1,prev.$2||(n['lyric'] as String).isNotEmpty);
    if(singing)voices.putIfAbsent((n['track'] as int,n['channel'] as int),()=>[]).add(n);
  }
  if(positions.values.any((v)=>v.$1>1&&v.$2))return '同じ開始位置の音符に歌詞を割り当てることはできません';
  for(final group in voices.values){
    group.sort((a,b)=>(a['start'] as int).compareTo(b['start'] as int));
    for(var i=1;i<group.length;i++){final previous=group[i-1];if((previous['start'] as int)+(previous['length'] as int)>(group[i]['start'] as int))return '歌唱音符は重ならない位置に配置してください';}
  }
  return null;
}

Future<void> commitMidi(BuildContext context,DockServices s,MidiTarget t,List<Json> notes,{List<int>? program,ValueChanged<String>? onError})async{
  final epoch=s.raster?.controls.projectEpoch;if(!t.editable(s))return;
  Directory? dir;var registered=false;
  try{final root=Directory('${(await applicationDataRoot()).path}/assets');await root.create(recursive:true);dir=await root.createTemp('midi-edit-');
    if(!context.mounted)return;final latest=DockServices.of(context),target=MidiTarget.selected(latest);
    // Other singers can publish while this immutable MIDI edit is being staged.
    // Only accept the latest revision if the actual editing target is unchanged.
    if(target==null||!identical(s.focus,latest.focus)||latest.raster?.controls.projectEpoch!=epoch||target.pool!=t.pool||target.node['id']!=t.node['id']||target.asset['id']!=t.asset['id']||target.asset['path']!=t.asset['path']||target.asset['legacy']?['midi_voice_provider']!=t.asset['legacy']?['midi_voice_provider']||!target.editable(latest))throw StateError('譜面の編集対象が変わりました');
    latest.execute({'op':t.pool?'edit_midi_asset':'edit_midi_placement','id':t.node['id'],'path':'${dir.path}/score.mid','notes':notes,if(program!=null)'program':program,'expected_revision':latest.snapshot['revision']});registered=true;
  }catch(e){if(context.mounted)onError?.call('MIDI: $e');}
  finally{if(!registered&&dir!=null&&await dir.exists())await dir.delete(recursive:true);}
}

/// Key audition is transient PCM, never an asset or an edit command.
class MidiKeyAudition {
  final engine=SoLoud.instance; Future<void> queue=Future.value(); AudioSource? source; SoundHandle? handle; Timer? timer; bool closed=false;
  Future<void> clear()async{timer?.cancel();final h=handle,s=source;handle=null;source=null;if(!engine.isInitialized)return;if(h!=null&&engine.getIsValidVoiceHandle(h))await engine.stop(h);if(s!=null)await engine.disposeSource(s);}
  void play(int pitch,{int program=0,int channel=0,Json? settings,required bool Function() allowed,required void Function(Object) report}){queue=queue.then((_)async{await clear();if(closed||!allowed())return;if(!engine.isInitialized)await engine.init(sampleRate:48000,channels:Channels.stereo,bufferSize:1024);if(closed||!allowed())return;
    final useCore=channel==9||settings!=null;final List<dynamic>? pcm=useCore?(await runAudioJob({'op':'audition_daw_note','settings':settings??{},'pitch':pitch,'channel':channel,'program':program}))['pcm'] as List<dynamic>:null;if(closed||!allowed())return;final frames=pcm?.length??12000;final bytes=ByteData(frames*8);final hz=440*math.pow(2,(pitch-69)/12);for(var i=0;i<frames;i++){final t=i/48000,phase=2*math.pi*hz*t,env=math.min(1.0,math.min(i/240,(frames-1-i)/2400));final v=pcm!=null?(pcm[i] as num).toDouble():.18*env*(math.sin(phase)+.18*math.sin(phase*2))*(program>=16&&program<=23?1:math.exp(-t*3));bytes.setFloat32(i*8,v,Endian.little);bytes.setFloat32(i*8+4,v,Endian.little);}
    final s=engine.setBufferStream(bufferingType:BufferingType.released,sampleRate:48000,channels:Channels.stereo,format:BufferType.f32le,bufferingTimeNeeds:.05,maxBufferSizeBytes:frames*8);source=s;engine.addAudioDataStream(s,bytes.buffer.asUint8List());engine.setDataIsEnded(s);handle=engine.play(s);timer=Timer(const Duration(milliseconds:400),()=>stop());
  }).catchError((Object e){report(e);});}
  void stop(){queue=queue.then((_)=>clear()).catchError((Object _){});}
  void dispose(){closed=true;stop();}
}
class PianoRollChrome extends ChangeNotifier {
  final key=GlobalKey<_PianoRollDockState>();
  bool _pending=false,_closed=false;
  void refresh(){if(_closed||_pending)return;_pending=true;WidgetsBinding.instance.addPostFrameCallback((_){_pending=false;if(!_closed)notifyListeners();});}
  Widget header()=>ListenableBuilder(listenable:this,builder:(context,_)=>key.currentState?.toolbar(DockServices.of(context))??const SizedBox.shrink());
  @override void dispose(){_closed=true;super.dispose();}
}
const pianoRollMaxPitch821=127;
const pianoRollRows821=128;
const pianoRollRowHeight821=22.0;
const pianoRollKeyWidth821=53.0;
const pianoRollRulerHeight821=28.0;
const _pianoRollNames821=['C','C♯','D','D♯','E','F','F♯','G','G♯','A','A♯','B'];
bool pianoRollBlackKey821(int pitch)=>const {1,3,6,8,10}.contains(pitch%12);
String pianoRollPitchName821(int pitch)=>_pianoRollNames821[pitch%12]+(pitch~/12-1).toString();
double pianoRollPitchY821(int pitch)=>(pianoRollMaxPitch821-pitch)*pianoRollRowHeight821;
int? pianoRollPitchAt821(double y)=>y>=0&&y<pianoRollRows821*pianoRollRowHeight821?pianoRollMaxPitch821-(y/pianoRollRowHeight821).floor():null;
Color pianoRollKeyColor821(int pitch)=>pianoRollBlackKey821(pitch)?const Color(0xff252932):const Color(0xfff5f3ee);
Color pianoRollGridColor821(int pitch,ColorScheme colors)=>pianoRollBlackKey821(pitch)?Color.alphaBlend(Colors.black.withValues(alpha:.19),colors.surfaceContainerLow):colors.surfaceContainerLow;

class PianoRollDock extends StatefulWidget {
 const PianoRollDock({super.key,this.chrome,this.onAudition,this.commitNotes});final PianoRollChrome? chrome;
 final ValueChanged<int>? onAudition;
 final Future<void> Function(List<Json>)? commitNotes;
 @override State<PianoRollDock> createState()=>_PianoRollDockState();
}
class _PianoRollDockState extends State<PianoRollDock>{
 String notice590='';
 String? placement,assetVersion,scorePath;int track=0,channel=0,leftBeat=0,beats=16;final selected=<int>{};int division=16;bool rangeMode=false,showPitch588=true,editPitch600=false;Rect? marquee;Offset? rangeStart;int? lyricId;bool writing=false;final rollFocus=FocusNode();
 static const topPitch=pianoRollMaxPitch821;
 final pitchScroll=ScrollController(initialScrollOffset:pianoRollPitchY821(84),keepScrollOffset:false);
 final audition=MidiKeyAudition();
 @override void initState(){super.initState();pitchScroll.addListener(_scrolled821);widget.chrome?.refresh();}
 void _scrolled821(){if(mounted)super.setState((){});}
 void shiftPitch821(int semitones){if(pitchScroll.hasClients){final p=pitchScroll.position;pitchScroll.jumpTo((p.pixels-semitones*rowH).clamp(0.0,p.maxScrollExtent).toDouble());}}
 void revealPitch821(int pitch){WidgetsBinding.instance.addPostFrameCallback((_) {if(mounted&&pitchScroll.hasClients){final p=pitchScroll.position;final y=pianoRollPitchY821(pitch)-p.viewportDimension*.38;pitchScroll.jumpTo(y.clamp(0.0,p.maxScrollExtent).toDouble());}});}
 @override void setState(VoidCallback fn){super.setState(fn);widget.chrome?.refresh();}
 @override void dispose(){audition.dispose();pitchScroll.dispose();rollFocus.dispose();super.dispose();}
 void sound(int pitch,int program){final s=DockServices.of(context);if(s.playing)return;if(widget.onAudition!=null){widget.onAudition!(pitch);return;}final target=MidiTarget.selected(s);audition.play(pitch,program:program,channel:target==null?0:channel,settings:target==null?null:dawSettings(target.asset),allowed:()=>mounted&&!s.transport.running,report:(e){if(mounted)setState(()=>notice590='鍵盤試奏: $e');});}
 Widget keyboard(int program)=>Positioned(left:0,top:0,width:keyW,height:rows*rowH,child:GestureDetector(
  key:const ValueKey('piano-roll-keys'),behavior:HitTestBehavior.opaque,onTapUp:(d){final pitch=pianoRollPitchAt821(d.localPosition.dy);if(pitch!=null)sound(pitch,program);},child:const SizedBox.expand()));
 Widget pitchViewport821({required Widget body,required int base,required int span,required int ppq,required double now,required ColorScheme colors,ValueChanged<double>? seek})=>Column(children:[
  SizedBox(key:const ValueKey('piano-roll-ruler'),height:pianoRollRulerHeight821,child:Stack(children:[
   Positioned.fill(child:CustomPaint(painter:_RollPainter(notes:const [],base:base,span:span,ppq:ppq,top:topPitch,now:now,selected:const {},colors:colors,ruler:true))),
   if(seek!=null)Positioned(left:keyW,top:0,bottom:0,right:0,child:LayoutBuilder(builder:(_,b)=>GestureDetector(behavior:HitTestBehavior.opaque,onTapDown:(d)=>seek(base+d.localPosition.dx/math.max(1.0,b.maxWidth)*span)))),
  ])),
  Expanded(child:Scrollbar(controller:pitchScroll,child:SingleChildScrollView(key:const ValueKey('piano-roll-pitches'),controller:pitchScroll,primary:false,child:body))),
 ]);
 Widget toolbar(DockServices s){
   final target=MidiTarget.selected(s);final t=target!=null&&placement==target.node['id']&&assetVersion==target.asset['id']?target:null;final ppq=t?.ppq??480;
   final notes=t!=null?t.notes.where((n)=>n['track']==track&&n['channel']==channel).toList():<Json>[];
   
   final enabled=t!=null&&t.editable(s)&&!writing;
   final expressionEnabled=t!=null&&canExpression600(t);
   return WideDockToolbar(controls:[
     SizedBox(width:112,child:Text(t!=null?t.node['name'].toString():avsMessage822(context,'gui.bd55cf26f9b6438c'),maxLines:1,overflow:TextOverflow.ellipsis)),
     DockZoomSlider(value:68-beats.toDouble(),min:4,max:64,label:'$beats 拍',onChanged:(v)=>setState(()=>beats=(68-v).round().clamp(4,64).toInt())),
     IconButton(tooltip:avsMessage822(context,'gui.a60da5b3754622a4'),onPressed:leftBeat>0?()=>setState(()=>leftBeat=math.max(0,leftBeat-beats)):null,icon:const Icon(Icons.chevron_left)),
     SizedBox(width:84,child:Text(avsFormat822(context,'format.8b09376ac0a3340c',{'v1': (leftBeat + 1).toString(), 'v2': (leftBeat + beats).toString()}),maxLines:1,overflow:TextOverflow.ellipsis)),
     IconButton(tooltip:avsMessage822(context,'gui.f24443045c526880'),onPressed:(leftBeat+beats*2)*ppq<100000000?()=>setState(()=>leftBeat+=beats):null,icon:const Icon(Icons.chevron_right)),
     if(t!=null)...[
       IconButton(tooltip:avsMessage822(context,'gui.8a59132b4c85e0c9'),onPressed:s.writable?()=>s.transport.toggle():null,icon:Icon(s.playing?Icons.pause:Icons.play_arrow)),
       if(!t.pool&&t.asset['legacy']?['midi_voice_provider'] is String)SizedBox(width:48,height:40,child:_vocalAudition598(s,t)),
       IconButton(tooltip:avsMessage822(context,'gui.78f204c996ad3f3d'),onPressed:t.pool?null:()=>setState(()=>leftBeat=math.max(0,(midiSourceTick(t,s.transport.tick,s.transport.rate)/ppq).floor())),icon:const Icon(Icons.my_location)),
       DropdownButton<int>(value:track.clamp(0,(t.score['tracks'] as int)-1).toInt(),items:[for(var i=0;i<(t.score['tracks'] as int);i++)DropdownMenuItem(value:i,child:Text('Tr ${i+1}'))],onChanged:(v){if(v!=null)setState((){track=v;selected.clear();lyricId=null;});}),
       DropdownButton<int>(value:channel,items:[for(var i=0;i<16;i++)DropdownMenuItem(value:i,child:Text('CH ${i+1}'))],onChanged:(v){if(v!=null)setState((){channel=v;selected.clear();lyricId=null;});}),
       SizedBox(width:120,child:DropdownButton<int>(isExpanded:true,value:division,items:[for(final d in [4,8,16,32])DropdownMenuItem(value:d,child:Text(avsFormat822(context,'format.e2eeea93a755e9a9',{'v1': (d).toString()})))],onChanged:(v){if(v!=null)setState(()=>division=v);})),
       IconButton(tooltip:avsMessage822(context,'gui.2a0ea9aaa2146ab7'),isSelected:rangeMode,onPressed:enabled?()=>setState((){rangeMode=!rangeMode;editPitch600=false;}):null,icon:const Icon(Icons.select_all)),
       if(expressionEnabled)...[IconButton(tooltip:avsMessage822(context,'gui.bcb6873382e22563'),isSelected:editPitch600,onPressed:enabled?()=>setState((){editPitch600=!editPitch600;rangeMode=false;lyricId=null;}):null,icon:const Icon(Icons.edit_outlined)),IconButton(tooltip:avsMessage822(context,'gui.9563bbad57886ae0'),onPressed:enabled&&selected.length==1?()=>vibrato600(t):null,icon:const Icon(Icons.waves)),IconButton(tooltip:avsMessage822(context,'gui.96e64bf57d3a7a44'),onPressed:enabled&&selected.length==1?()=>commitExpression600(t,selected.single,null):null,icon:const Icon(Icons.restart_alt))],
       if(t.asset['legacy']?['midi_voice_provider']!=null)IconButton(tooltip:avsMessage822(context,'gui.1998c1d11a69d355'),isSelected:showPitch588,onPressed:()=>setState(()=>showPitch588=!showPitch588),icon:const Icon(Icons.show_chart)),
       if(['OpenUtau','VOICEVOX','AivisSpeech'].contains(t.asset['legacy']?['midi_voice_provider'])&&!t.pool)IconButton(tooltip:avsMessage822(context,'gui.54f3c47bf8d7b63b'),onPressed:enabled?()=>configureClipVocal592(context,t.node['id'] as String,t.asset):null,icon:const Icon(Icons.settings_voice)),
       IconButton(tooltip:avsMessage822(context,'gui.b64580d825777afc'),onPressed:notes.isEmpty?null:()=>exportUst(context,t,track,channel,onNotice:(v){if(mounted)setState(()=>notice590=v);}),icon:const Icon(Icons.save_alt)),
       IconButton(tooltip:avsMessage822(context,'gui.b33ab4463757154c'),onPressed:enabled&&selected.isNotEmpty?()=>save(s,t,t.notes.where((n)=>!selected.contains(n['id'])).toList()):null,icon:const Icon(Icons.delete_outline)),
     ],
     IconButton(tooltip:avsMessage822(context,'gui.da041ad30199854c'),onPressed:()=>shiftPitch821(12),icon:const Icon(Icons.keyboard_arrow_up)),
     IconButton(tooltip:avsMessage822(context,'gui.63b8d202a51e1d29'),onPressed:()=>shiftPitch821(-12),icon:const Icon(Icons.keyboard_arrow_down)),
     IconButton(tooltip:avsMessage822(context,'gui.d65ae71e5db6a2a6'),onPressed:s.openDock==null?null:()=>s.openDock!('楽器・音源ブラウザー'),icon:const Icon(Icons.library_music_outlined)),
   ]);
 }
 Widget _vocalAudition598(DockServices s,MidiTarget t){
  final queue=VocalQueue586.of(context),provider=t.asset['legacy']?['midi_voice_provider'];
  if(queue==null||provider is! String)return  IconButton(onPressed:null,icon:Icon(Icons.headphones),tooltip:avsMessage822(context,'gui.52d12f4868f0b404'));
  final key=vocalKey586((id:t.node['id'] as String,provider:provider,asset:t.asset,score:t.score));
  return ValueListenableBuilder<({VocalKey586 key,GeneratedAudio470 audio})?>(valueListenable:queue.preview598,builder:(_,value,__){
   if(value==null||value.key!=key)return  IconButton(onPressed:null,icon:Icon(Icons.headphones),tooltip:avsMessage822(context,'gui.52d12f4868f0b404'));
   return GeneratedAudioPreview470(key:ValueKey(key),audio:value.audio,enabled:!s.transport.running&&!s.transport.monitoring&&!s.playing,compact598:true);
  });
 }
 Widget idleRoll(DockServices s,ColorScheme c)=>Column(children:[if(widget.chrome==null)toolbar(s),Expanded(child:LayoutBuilder(builder:(_,b){
  final now=TempoMap.fromProject(s.project).tickAt(s.transport.tick/s.transport.rate);
  return pitchViewport821(base:leftBeat*480,span:480*beats,ppq:480,now:now,colors:c,
   body:SizedBox(width:b.maxWidth,height:rows*rowH,child:Stack(children:[
    Positioned.fill(child:CustomPaint(painter:_RollPainter(notes:const [],base:leftBeat*480,span:480*beats,ppq:480,top:topPitch,now:now,selected:const {},colors:c))),keyboard(0),
   ])));
 }))]);
 static const double rowH=pianoRollRowHeight821,keyW=pianoRollKeyWidth821;static const int rows=pianoRollRows821;
 Future<void> save(DockServices s,MidiTarget t,List<Json> notes)async{if(writing)return;
  final conflict=midiConflict590(notes,singing:t.asset['legacy']?['midi_voice_provider']!=null);
  if(conflict!=null){setState(()=>notice590=conflict);return;}
  setState((){writing=true;notice590='';});try{if(widget.commitNotes!=null){await widget.commitNotes!(notes);return;}await commitMidi(context,s,t,notes,onError:(v){if(mounted)setState(()=>notice590=v);});}finally{if(mounted)setState((){writing=false;selected.clear();lyricId=null;});}}
 bool canExpression600(MidiTarget t)=>!t.pool&&t.asset['legacy']?['midi_voice_provider']=='OpenUtau'&&dawLegacyWorkerSupported;
 void commitExpression600(MidiTarget t,int noteId,Json? value,{Object? revision}){
  if(!mounted)return;final s=DockServices.of(context),latest=MidiTarget.selected(s);
  if(latest==null||!canExpression600(latest)||!latest.editable(s)||writing||latest.node['id']!=t.node['id']||latest.asset['path']!=t.asset['path']||vocalModelKey600(latest.asset)!=vocalModelKey600(t.asset)||(revision!=null&&s.snapshot['revision']!=revision))return;
  try{s.execute({'op':'set_midi_expression600','id':latest.node['id'],'note_id':noteId,'expression':value,'expected_revision':s.snapshot['revision']});setState(()=>notice590='');}catch(e){setState(()=>notice590='ピッチ編集: $e');}
 }
 Future<void> vibrato600(MidiTarget t)async{
  if(selected.length!=1)return;final id=selected.single,n=t.notes.where((n)=>n['id']==id).firstOrNull;if(n==null)return;
  final revision=DockServices.of(context).snapshot['revision'],prior=expressionFor600(t.asset,n)??defaultExpression600();
  var depth=(prior['depthCents'] as int).toDouble(),period=(prior['periodMs'] as int).toDouble(),tail=(prior['lengthPercent'] as int).toDouble();
  final result=await showDialog<Json>(context:context,builder:(c)=>StatefulBuilder(builder:(c,update)=>AlertDialog(title: Text(avsMessage822(context,'gui.22b1857958712ef5')),content:Column(mainAxisSize:MainAxisSize.min,children:[Text(avsFormat822(context,'format.3970954278497c57',{'v1': (depth.round()).toString()})),Slider(value:depth,min:0,max:100,divisions:100,onChanged:(v)=>update(()=>depth=v)),Text(avsFormat822(context,'format.4bf8c638465c0586',{'v1': (period.round()).toString()})),Slider(value:period,min:80,max:500,divisions:84,onChanged:(v)=>update(()=>period=v)),Text(avsFormat822(context,'format.6cf0f2660cbc1adf',{'v1': (tail.round()).toString()})),Slider(value:tail,min:0,max:100,divisions:100,onChanged:(v)=>update(()=>tail=v))]),actions:[TextButton(onPressed:()=>Navigator.pop(c),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(c,{...prior,'depthCents':depth.round(),'periodMs':period.round(),'lengthPercent':tail.round()}),child: Text(avsMessage822(context,'gui.27c55bf4ef6632d4')))])));
  if(result!=null)commitExpression600(t,id,result,revision:revision);
 }
 bool get additive=>HardwareKeyboard.instance.isControlPressed||HardwareKeyboard.instance.isMetaPressed||HardwareKeyboard.instance.isShiftPressed;
 void selectNote(int id,{bool drag=false}){rollFocus.requestFocus();setState((){lyricId=null;notice590='';if(drag&&selected.contains(id))return;if(!drag&&additive){if(!selected.add(id))selected.remove(id);}else{selected..clear()..add(id);}});}
 bool vocal(MidiTarget t,Json n)=>t.asset['legacy']?['midi_voice_provider']!=null||(n['lyric'] as String).isNotEmpty;
 void saveLyric(MidiTarget t,int id,String value){if(!mounted)return;final s=DockServices.of(context),latest=MidiTarget.selected(s);if(lyricId!=id||writing||latest==null||latest.node['id']!=t.node['id']||latest.asset['path']!=t.asset['path']||!latest.editable(s))return;setState(()=>lyricId=null);if(value.runes.length>128||value.runes.any((c)=>c<32||(c>=127&&c<=159))){setState(()=>notice590='歌詞の長さ・文字を確認してください');return;}if(latest.notes.any((n)=>n['id']==id&&n['lyric']!=value))unawaited(save(s,latest,[for(final n in latest.notes)if(n['id']==id){...n,'lyric':value} else n]));}
 Widget _status594(DockServices s,MidiTarget t,ColorScheme c){
  final queue=VocalQueue586.of(context),provider=t.asset['legacy']?['midi_voice_provider'];
  Widget status(String vocalNotice){final text=notice590.isNotEmpty?notice590:writing?'譜面保存中…':s.jobs.get(vocalJob586)?.active==true?'歌唱音源を準備・生成中…':vocalNotice.isNotEmpty?vocalNotice:provider!=null&&t.asset['legacy']?['midi_plugin_render_v1']==null?'歌唱音源の自動生成待機':'選択 ${selected.length} 音符';return SizedBox(height:18,child:Tooltip(message:text,child:Text(text,maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(fontSize:11,color:notice590.isEmpty?null:c.error))));}
  if(queue==null||provider is! String||t.pool)return status('');
  final key=vocalKey586((id:t.node['id'] as String,provider:provider,asset:t.asset,score:t.score));
  return ValueListenableBuilder<Map<VocalKey586,String>>(valueListenable:queue.notices594,builder:(_,values,__)=>status(values[key]??''));
 }
 @override Widget build(BuildContext context){final s=DockServices.of(context),t=MidiTarget.selected(s),c=Theme.of(context).colorScheme;
   if(t==null){if(placement!=null)widget.chrome?.refresh();placement=null;assetVersion=null;selected.clear();lyricId=null;return DragTarget<InstrumentDrag>(onWillAcceptWithDetails:(_)=>s.writable&&!s.playing&&s.createInstrument!=null,onAcceptWithDetails:(d)=>s.createInstrument?.call(d.data),builder:(_,__,___)=>idleRoll(s,c));}
   if(placement!=t.node['id']){editPitch600=false;notice590='';widget.chrome?.refresh();placement=t.node['id'] as String;track=0;channel=(t.asset['legacy']?['midi_default_channel'] as int?)??0;leftBeat=0;selected.clear();lyricId=null;final n=t.notes.firstOrNull;if(n!=null){track=n['track'] as int;channel=n['channel'] as int;revealPitch821(n['pitch'] as int);}}
   if(assetVersion!=t.asset['id']||scorePath!=t.asset['path']){widget.chrome?.refresh();assetVersion=t.asset['id'] as String;scorePath=t.asset['path'] as String;selected.clear();lyricId=null;}
   track=track.clamp(0,(t.score['tracks'] as int)-1).toInt();final ppq=t.ppq,span=ppq*beats,base=leftBeat*ppq;
   final enabled=t.editable(s)&&!writing;final notes=t.notes.where((n)=>n['track']==track&&n['channel']==channel).toList();
   final loop=s.items('lanes').any((l)=>l['id']==t.node['lane']&&l['loop_enabled']==true);final now=t.pool?-1.0:midiSourceTick(t,s.transport.tick,s.transport.rate,repeat:loop,effectiveStart:timelineEffectiveStart(s.items('nodes'),t.node),effectiveEnd:s.transport.audioPlacementEnd(t.node));final clock=MidiClock.fromScore(t.score);final singing=t.asset['legacy']?['midi_voice_provider']!=null;
   void seekLocal(double tick){if(t.pool)return;final n=t.node;final projectTick=(n['start'] as int)-(n['source_in'] as int)+(clock.seconds(tick)*s.transport.rate).round();final start=math.max(0,timelineEffectiveStart(s.items('nodes'),n)),end=math.min((n['start'] as int)+(n['duration'] as int),s.transport.audioPlacementEnd(n));if(s.writable&&start<=projectTick&&projectTick<end)s.transport.seek(projectTick);}
   void addAt(int time,int pitch){
     if(!enabled||writing||lyricId!=null||pitch<0||pitch>127||time<0||time>=100000000)return;
     final latest=DockServices.of(context),target=MidiTarget.selected(latest);
     if(target==null||target.node['id']!=t.node['id']||!target.editable(latest))return;
     final length=math.min(midiGrid583(target.ppq,division),100000000-time);
     final voice=target.asset['legacy']?['midi_voice_provider']!=null;
     final existing=target.notes.where((n)=>n['track']==track&&(voice||n['channel']==channel&&n['pitch']==pitch)&&
       (n['start'] as int)<time+length&&time<(n['start'] as int)+(n['length'] as int)).firstOrNull;
     if(existing!=null){selectNote(existing['id'] as int);return;} // including second click after creation
     final id=target.notes.fold<int>(0,(m,n)=>math.max(m,n['id'] as int))+1;
     setState(()=>selected..clear()..add(id));unawaited(save(latest,target,[...target.notes,{'id':id,'track':track,'channel':channel,'pitch':pitch,'velocity':90,'start':time,'length':length,'lyric':voice?'あ':''}]));
   }
   return DragTarget<InstrumentDrag>(onWillAcceptWithDetails:(d)=>s.writable&&!s.playing&&(d.data.voice!=null&&!t.pool?t.editable(s):s.createInstrument!=null),onAcceptWithDetails:(d){if(d.data.voice!=null&&!t.pool){s.command({'op':'set_midi_voice585','id':t.node['id'],'voice':d.data.voice,'expected_revision':s.snapshot['revision']});}else{s.createInstrument?.call(d.data);}},builder:(_,__,___)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[if(widget.chrome==null)toolbar(s),
   Expanded(child:LayoutBuilder(builder:(ctx,bounds){
    final w=math.max(1.0,bounds.maxWidth-keyW),scale=w/span;
    Rect noteRect(Json n)=>Rect.fromLTWH(keyW+((n['start'] as int)-base)*scale,pianoRollPitchY821(n['pitch'] as int),(n['length'] as int)*scale,rowH);
    final area=Rect.fromLTWH(keyW,0,w,rows*rowH);
    final scrollY=pitchScroll.hasClients?pitchScroll.offset:pianoRollPitchY821(84);
    final view=Rect.fromLTWH(keyW,math.max(0,scrollY-2*rowH),w,bounds.maxHeight+4*rowH);
    final visible=notes.where((n)=>noteRect(n).overlaps(area)&&noteRect(n).overlaps(view)).toList();
    void startRange(Offset p){rollFocus.requestFocus();setState((){rangeStart=p;marquee=Rect.fromPoints(p,p);lyricId=null;});}
    void endRange(){final r=marquee;if(r==null)return;setState((){if(!additive)selected.clear();selected.addAll(visible.where((n)=>noteRect(n).intersect(area).overlaps(r)).map((n)=>n['id'] as int));marquee=null;rangeStart=null;});}
    void moveNotes(Json anchor,double dx,double dy,bool resize){
     final ids=selected.contains(anchor['id'])?Set<int>.of(selected):{anchor['id'] as int},group=notes.where((n)=>ids.contains(n['id'])).toList();if(group.isEmpty)return;
     final grid=midiGrid583(ppq,division),start=anchor['start'] as int;
     var shift=midiSnap((start+dx/scale).round(),ppq,division:division)-start,pitchShift=-(dy/rowH).round();
     final first=group.map((n)=>n['start'] as int).reduce(math.min),last=group.map((n)=>(n['start'] as int)+(n['length'] as int)).reduce(math.max);
     shift=shift.clamp(-first,100000000-last).toInt();pitchShift=pitchShift.clamp(-group.map((n)=>n['pitch'] as int).reduce(math.min),127-group.map((n)=>n['pitch'] as int).reduce(math.max)).toInt();
     final lengths=<int,int>{for(final n in group)n['id'] as int:math.max(grid,(((n['length'] as int)+dx/scale)/grid).round()*grid)};
     if(resize&&group.any((n)=>(n['start'] as int)+lengths[n['id']]!>100000000))return;
     unawaited(save(s,t,[for(final n in t.notes)if(ids.contains(n['id'])){...n,'length':resize?lengths[n['id']]!:n['length'],'start':resize?n['start']:(n['start'] as int)+shift,'pitch':resize?n['pitch']:(n['pitch'] as int)+pitchShift}else n]));
    }
    Future<void> noteMenu589(Offset global,int? hit)async{
     if(!enabled||lyricId!=null||writing)return;
     if(hit!=null&&!selected.contains(hit))setState(()=>selected..clear()..add(hit));
     final ids=Set<int>.of(selected);if(ids.isEmpty)return;
     final revision=s.snapshot['revision'],path=t.asset['path'];
     final action=await contextChoice(context,global,[contextItem('delete','選択音符を削除 (${ids.length})',Icons.delete_outline),contextItem('duplicate','末尾に複製',Icons.copy_all),contextItem('clear','選択解除',Icons.deselect)]);
     if(!mounted||action==null||writing)return;final latest=DockServices.of(context),target=MidiTarget.selected(latest);
     if(target==null||target.node['id']!=t.node['id']||target.asset['path']!=path||latest.snapshot['revision']!=revision||!target.editable(latest))return;
     if(action=='clear'){setState(()=>selected.clear());return;}
     if(action=='delete'){await save(latest,target,target.notes.where((n)=>!ids.contains(n['id'])).toList());return;}
     if(action=='duplicate'){
      final group=target.notes.where((n)=>ids.contains(n['id'])).toList();if(group.isEmpty)return;
      final grid=midiGrid583(ppq,division),first=group.map((n)=>n['start'] as int).reduce(math.min),end=target.notes.map((n)=>(n['start'] as int)+(n['length'] as int)).reduce(math.max),shift=((end+grid-1)~/grid)*grid-first;
      if(group.any((n)=>(n['start'] as int)+(n['length'] as int)+shift>100000000))return;
      var id=target.notes.fold<int>(0,(m,n)=>math.max(m,n['id'] as int));
      await save(latest,target,[...target.notes,for(final n in group){...n,'id':++id,'start':(n['start'] as int)+shift}]);
     }
    }
    Widget rangeSurface({required bool selectionOnly})=>Positioned.fromRect(rect:area,child:GestureDetector(
     supportedDevices:selectionOnly?null:const {PointerDeviceKind.mouse,PointerDeviceKind.trackpad},
     dragStartBehavior:DragStartBehavior.down,onPanStart:enabled?(d)=>startRange(d.localPosition+area.topLeft):null,
     onPanUpdate:enabled?(d){final p=rangeStart;if(p!=null)setState(()=>marquee=Rect.fromPoints(p,Offset(d.localPosition.dx.clamp(0.0,w).toDouble(),d.localPosition.dy.clamp(0.0,rows*rowH).toDouble())+area.topLeft));}:null,
     onPanEnd:enabled?(_)=>endRange():null,onPanCancel:()=>setState((){marquee=null;rangeStart=null;}),
     child:GestureDetector(key:selectionOnly?null:const ValueKey('piano-roll-note-area'),behavior:HitTestBehavior.opaque,
      onSecondaryTapUp:enabled?(d){final p=d.localPosition+area.topLeft;final hit=visible.where((n)=>noteRect(n).contains(p)).lastOrNull;unawaited(noteMenu589(d.globalPosition,hit?['id'] as int?));}:null,
      onTapUp:(d){final p=d.localPosition+area.topLeft,n=visible.where((n)=>noteRect(n).contains(p)).lastOrNull;if(n!=null){selectNote(n['id'] as int);return;}
       if(selectionOnly||additive){if(!additive)setState(()=>selected.clear());return;}
       final at=base+d.localPosition.dx/scale,pitch=pianoRollPitchAt821(d.localPosition.dy);if(pitch!=null)addAt(midiSnap(at.round(),ppq,division:division),pitch);
      })));
    return Focus(focusNode:rollFocus,onKeyEvent:(_,e){if(shortcutEventReservedForInput(e)||e.logicalKey!=LogicalKeyboardKey.delete||lyricId!=null)return KeyEventResult.ignored;if(e is KeyDownEvent&&enabled&&selected.isNotEmpty)unawaited(save(s,t,t.notes.where((n)=>!selected.contains(n['id'])).toList()));return KeyEventResult.handled;},child:pitchViewport821(base:base,span:span,ppq:ppq,now:now,colors:c,seek:seekLocal,body:SizedBox(width:bounds.maxWidth,height:rows*rowH,child:Stack(children:[
     Positioned.fill(child:CustomPaint(painter:_RollPainter(notes:notes,base:base,span:span,ppq:ppq,top:topPitch,now:now,selected:Set<int>.of(selected),colors:c,division:division))),keyboard((t.score['programs'] as List)[channel] as int),
     if(singing)Positioned.fromRect(rect:area,child:IgnorePointer(child:VocalWaveOverlay597(binding:t.asset['legacy']?['midi_plugin_render_v1'],clock:clock,base:base,span:span,notes:notes,topPitch:topPitch,rowH:rowH,now:now))),
     rangeSurface(selectionOnly:false),
     for(final n in visible)_NoteHit(key:ValueKey('${t.asset['id']}:${n['id']}'),left:noteRect(n).intersect(area).left,top:noteRect(n).top,width:noteRect(n).intersect(area).width,height:rowH,enabled:enabled,select:()=>selectNote(n['id'] as int),dragSelect:()=>selectNote(n['id'] as int,drag:true),contextMenu:(p)=>unawaited(noteMenu589(p,n['id'] as int)),edit:vocal(t,n)?(){selectNote(n['id'] as int);setState(()=>lyricId=n['id'] as int);}:null,commit:(dx,dy,resize)=>moveNotes(n,dx,dy,resize)),
     if(singing&&showPitch588&&notes.isNotEmpty)Positioned.fromRect(rect:area,child:IgnorePointer(child:VocalPitchOverlay588(binding:t.asset['legacy']?['midi_plugin_render_v1'],clock:clock,base:base,span:span,topPitch:topPitch,rowH:rowH))),

     if(editPitch600&&canExpression600(t))Positioned.fromRect(rect:area,child:GestureDetector(behavior:HitTestBehavior.opaque,child:const SizedBox.expand())),
     if(editPitch600&&canExpression600(t))for(final n in visible)Positioned.fromRect(rect:noteRect(n).intersect(area),child:_PitchHit600(key:ValueKey((t.asset['path'],n['id'],vocalModelKey600(t.asset))),enabled:enabled,prior:expressionFor600(t.asset,n)??defaultExpression600(),fullWidth:noteRect(n).width,offsetX:noteRect(n).intersect(area).left-noteRect(n).left,rowH:rowH,select:(){rollFocus.requestFocus();setState((){selected..clear()..add(n['id'] as int);notice590='';});},commit:(v)=>commitExpression600(t,n['id'] as int,v))),
     if(rangeMode)rangeSurface(selectionOnly:true),
     if(marquee!=null)Positioned.fromRect(rect:marquee!.intersect(area),child:IgnorePointer(child:DecoratedBox(decoration:BoxDecoration(color:c.primary.withOpacity(.15),border:Border.all(color:c.primary))))),
     if(lyricId!=null)Positioned.fill(child:TextFieldTapRegion(child:GestureDetector(behavior:HitTestBehavior.opaque,onTap:()=>FocusManager.instance.primaryFocus?.unfocus(),child:const SizedBox.expand()))),
     for(final n in visible.where((n)=>n['id']==lyricId))Positioned(left:noteRect(n).intersect(area).left,top:noteRect(n).top,width:math.min(math.max(80.0,noteRect(n).width),area.right-noteRect(n).intersect(area).left),height:rowH,child:_InlineLyric583(key:ValueKey((t.asset['path'],n['id'])),value:n['lyric'] as String,onSave:(v)=>saveLyric(t,n['id'] as int,v),onCancel:()=>setState(()=>lyricId=null))),
    ]))));})),_status594(s,t,c)]));
 }
}
// Read-only PCM envelope below each note, not a separate velocity/wave lane.
class VocalWaveOverlay597 extends StatefulWidget {
 const VocalWaveOverlay597({super.key,required this.binding,required this.clock,required this.base,required this.span,required this.notes,required this.topPitch,required this.rowH,required this.now});
 final Object? binding;final MidiClock clock;final int base,span,topPitch;final List<Json> notes;final double rowH,now;
 @override State<VocalWaveOverlay597> createState()=>_VocalWaveOverlay597State();
}
class _VocalWaveOverlay597State extends State<VocalWaveOverlay597>{
 String? path,hash;Future<VocalEnvelope587?>? load;
 void refresh(){final b=widget.binding,p=b is Map?b['path']:null,h=b is Map?b['source_sha256']:null;final next=p is String?p:null,sha=h is String?h:null;if(next==path&&sha==hash)return;path=next;hash=sha;load=next!=null&&sha!=null?readVocalEnvelope587(next,sha):null;}
 @override void initState(){super.initState();refresh();}
 @override void didUpdateWidget(covariant VocalWaveOverlay597 old){super.didUpdateWidget(old);refresh();}
 @override Widget build(BuildContext context)=>FutureBuilder<VocalEnvelope587?>(key:ValueKey((path,hash)),future:load,builder:(_,snapshot){final v=snapshot.data;return v==null?const SizedBox.expand():CustomPaint(painter:VocalWavePainter597(v,widget.clock,widget.base,widget.span,widget.notes,widget.topPitch,widget.rowH,widget.now),size:Size.infinite);});
}
class VocalWavePainter597 extends CustomPainter{
 const VocalWavePainter597(this.wave,this.clock,this.base,this.span,this.notes,this.top,this.rowH,this.now);
 final VocalEnvelope587 wave;final MidiClock clock;final int base,span,top;final List<Json> notes;final double rowH,now;
 @override void paint(Canvas canvas,Size size){
  if(size.isEmpty||span<=0)return;
  final ink=Paint()..color=const Color(0xff858585).withOpacity(.58),scale=size.width/span;
  canvas.save();canvas.clipRect(Offset.zero&size);
  for(final n in notes){final a=n['start'] as int,b=a+(n['length'] as int),pitch=n['pitch'] as int;if(b<=base||a>=base+span)continue;
   final middle=(top-pitch+1.7)*rowH;if(middle+rowH<0||middle-rowH>size.height)continue;
   final from=math.max(a,base),to=math.min(b,base+span);
   final first=(clock.seconds(from.toDouble())/wave.step).floor().clamp(0,wave.peaks.length).toInt(),last=(clock.seconds(to.toDouble())/wave.step).ceil().clamp(first,wave.peaks.length).toInt();
   for(var i=first;i<last;i++){final start=math.max(from.toDouble(),clock.tickAt(i*wave.step)),end=math.min(to.toDouble(),clock.tickAt(math.min(wave.seconds,(i+1)*wave.step)));if(end<=start||wave.peaks[i]==0)continue;
    final h=wave.peaks[i]/255*rowH*.55;canvas.drawRect(Rect.fromLTWH((start-base)*scale,middle-h,(end-start)*scale,2*h),ink);
   }
  }
  if(now>=base&&now<=base+span){final x=(now-base)*scale;canvas.drawLine(Offset(x,0),Offset(x,size.height),Paint()..color=const Color(0xffffd65f)..strokeWidth=2);}
  canvas.restore();
 }
 @override bool shouldRepaint(covariant VocalWavePainter597 old)=>old.wave!=wave||old.clock!=clock||old.base!=base||old.span!=span||old.notes!=notes||old.top!=top||old.rowH!=rowH||old.now!=now;
}
/// Read-only measured F0 overlay. It cannot take focus or intercept editing.
class VocalPitchOverlay588 extends StatefulWidget {
 const VocalPitchOverlay588({super.key,required this.binding,required this.clock,required this.base,required this.span,required this.topPitch,required this.rowH});
 final Object? binding;final MidiClock clock;final int base,span,topPitch;final double rowH;
 @override State<VocalPitchOverlay588> createState()=>_VocalPitchOverlay588State();
}
class _VocalPitchOverlay588State extends State<VocalPitchOverlay588>{
 String? path,hash;Future<VocalEnvelope587?>? load;
 void refresh(){final b=widget.binding,p=b is Map?b['path']:null,h=b is Map?b['source_sha256']:null;final next=p is String?p:null,sha=h is String?h:null;if(next==path&&sha==hash)return;path=next;hash=sha;load=next!=null&&sha!=null?readVocalEnvelope587(next,sha):null;}
 @override void initState(){super.initState();refresh();}
 @override void didUpdateWidget(covariant VocalPitchOverlay588 old){super.didUpdateWidget(old);refresh();}
 @override Widget build(BuildContext context)=>FutureBuilder<VocalEnvelope587?>(key:ValueKey((path,hash)),future:load,builder:(_,snapshot){final v=snapshot.data;if(v==null||v.pitch.isEmpty)return const SizedBox.expand();return CustomPaint(painter:VocalPitchPainter588(v,widget.clock,widget.base,widget.span,widget.topPitch,widget.rowH),size:Size.infinite);});
}
class VocalPitchPainter588 extends CustomPainter{
 const VocalPitchPainter588(this.wave,this.clock,this.base,this.span,this.top,this.rowH);
 final VocalEnvelope587 wave;final MidiClock clock;final int base,span,top;final double rowH;
 @override void paint(Canvas canvas,Size size){
  if(size.isEmpty||span<=0||wave.pitch.isEmpty)return;
  final first=((clock.seconds(base.toDouble())/wave.step).floor()-1).clamp(0,wave.pitch.length).toInt();
  final last=((clock.seconds((base+span).toDouble())/wave.step).ceil()+1).clamp(first,wave.pitch.length).toInt();
  final path=Path();Offset? previous;int? prior;
  canvas.save();canvas.clipRect(Offset.zero&size);
  final points=<Offset>[];
  for(var i=first;i<last;i++){
   final cents=wave.pitch[i];if(cents==null){previous=null;prior=null;continue;}
   final seconds=i*wave.step+math.min(wave.step,wave.seconds-i*wave.step)/2;
   final tick=clock.tickAt(seconds),point=Offset((tick-base)*size.width/span,(top-cents/100+0.5)*rowH);
   if(previous==null||prior==null||(cents-prior).abs()>600){path.moveTo(point.dx,point.dy);points.add(point);}else{path.lineTo(point.dx,point.dy);}
   previous=point;prior=cents;
  }
  // A dark outline keeps the measured line visible on both themes and notes.
  final shadow=Paint()..color=const Color(0xff202124)..strokeWidth=3.5..style=PaintingStyle.stroke..strokeJoin=StrokeJoin.round;
  final ink=Paint()..color=const Color(0xfff4b84a)..strokeWidth=1.5..style=PaintingStyle.stroke..strokeJoin=StrokeJoin.round;
  canvas.drawPath(path,shadow);canvas.drawPath(path,ink);
  for(final p in points){canvas.drawCircle(p,1.7,Paint()..color=const Color(0xfff4b84a));}
  canvas.restore();
 }
 @override bool shouldRepaint(covariant VocalPitchPainter588 old)=>old.wave!=wave||old.clock!=clock||old.base!=base||old.span!=span||old.top!=top||old.rowH!=rowH;
}
// The authored cents curve is distinct from the read-only measured pitch.
class _PitchHit600 extends StatefulWidget{
 const _PitchHit600({super.key,required this.enabled,required this.prior,required this.fullWidth,required this.offsetX,required this.rowH,required this.select,required this.commit});
 final bool enabled;final Json prior;final double fullWidth,offsetX,rowH;final VoidCallback select;final ValueChanged<Json> commit;
 @override State<_PitchHit600> createState()=>_PitchHit600State();
}
class _PitchHit600State extends State<_PitchHit600>{
 final samples=<int,int>{};
 void sample(Offset p){final fraction=((p.dx+widget.offsetX)/math.max(1.0,widget.fullWidth)).clamp(0.0,1.0);final bin=(fraction*32).round();samples[(bin*1000/32).round()]=((widget.rowH/2-p.dy)*100/widget.rowH).round().clamp(-200,200).toInt();}
 @override Widget build(BuildContext context)=>GestureDetector(behavior:HitTestBehavior.opaque,dragStartBehavior:DragStartBehavior.down,onTap:widget.select,onPanStart:widget.enabled?(d){widget.select();setState((){samples.clear();sample(d.localPosition);});}:null,onPanUpdate:widget.enabled?(d)=>setState(()=>sample(d.localPosition)):null,onPanCancel:()=>setState(samples.clear),onPanEnd:widget.enabled?(_){if(samples.isEmpty)return;final value=expressionCurve600(widget.prior,samples);setState(samples.clear);widget.commit(value);}:null,child:CustomPaint(painter:_ExpressionPainter600(samples.isEmpty?widget.prior:expressionCurve600(widget.prior,samples),widget.fullWidth,widget.offsetX,widget.rowH),size:Size.infinite));
}
class _ExpressionPainter600 extends CustomPainter{
 const _ExpressionPainter600(this.value,this.width,this.offset,this.rowH);final Json value;final double width,offset,rowH;
 @override void paint(Canvas canvas,Size size){final points=value['curve'];if(points is! List||points.isEmpty)return;final path=Path();var first=true;canvas.save();canvas.clipRect(Rect.fromLTWH(0,-2*rowH,size.width,5*rowH));for(final p in points){final x=(p['at'] as num)*width/1000-offset,y=rowH/2-(p['cents'] as num)*rowH/100;if(first){path.moveTo(x,y);first=false;}else{path.lineTo(x,y);}}canvas.drawPath(path,Paint()..color=const Color(0xff162f36)..style=PaintingStyle.stroke..strokeWidth=4);canvas.drawPath(path,Paint()..color=const Color(0xff63e6ff)..style=PaintingStyle.stroke..strokeWidth=2);canvas.restore();}
 @override bool shouldRepaint(covariant _ExpressionPainter600 old)=>true;
}
class _NoteHit extends StatefulWidget{
 const _NoteHit({super.key,required this.left,required this.top,required this.width,required this.height,required this.enabled,required this.select,required this.dragSelect,required this.contextMenu,required this.edit,required this.commit});final double left,top,width,height;final bool enabled;final VoidCallback select,dragSelect;final ValueChanged<Offset> contextMenu;final VoidCallback? edit;final void Function(double,double,bool) commit;
 @override State<_NoteHit> createState()=>_NoteHitState();
}
class _NoteHitState extends State<_NoteHit>{Offset delta=Offset.zero;bool resize=false;
 @override Widget build(BuildContext context)=>Positioned(left:widget.left+(resize?0:delta.dx),top:widget.top+(resize?0:delta.dy),width:math.max(1.0,widget.width+(resize?delta.dx:0)),height:widget.height,child:GestureDetector(behavior:HitTestBehavior.opaque,dragStartBehavior:DragStartBehavior.down,onTap:widget.select,onSecondaryTapUp:widget.enabled?(d)=>widget.contextMenu(d.globalPosition):null,onDoubleTap:widget.enabled?widget.edit:null,onPanStart:widget.enabled?(d){widget.dragSelect();setState((){resize=d.localPosition.dx>=widget.width-math.min(9,widget.width/3);delta=Offset.zero;});}:null,onPanUpdate:widget.enabled?(d)=>setState(()=>delta+=d.delta):null,onPanCancel:()=>setState(()=>delta=Offset.zero),onPanEnd:widget.enabled?(_){final old=delta;setState(()=>delta=Offset.zero);if(old.distance>1)widget.commit(old.dx,old.dy,resize);}:null,child:delta==Offset.zero?const SizedBox.expand():DecoratedBox(decoration:BoxDecoration(color:Theme.of(context).colorScheme.primary.withOpacity(.45),border:Border.all(color:Theme.of(context).colorScheme.primary)))));
}
class _InlineLyric583 extends StatefulWidget{
 const _InlineLyric583({super.key,required this.value,required this.onSave,required this.onCancel});final String value;final ValueChanged<String> onSave;final VoidCallback onCancel;
 @override State<_InlineLyric583> createState()=>_InlineLyric583State();
}
class _InlineLyric583State extends State<_InlineLyric583>{late final TextEditingController controller=TextEditingController(text:widget.value);final focus=FocusNode();bool done=false;
 void finish(){if(done||!mounted)return;done=true;widget.onSave(controller.text);}
 @override void initState(){super.initState();focus.addListener(changed);}
 void changed(){if(!focus.hasFocus)finish();}
 @override void dispose(){focus.removeListener(changed);focus.dispose();controller.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>Focus(onKeyEvent:(_,e){if(e is KeyDownEvent&&e.logicalKey==LogicalKeyboardKey.escape){done=true;widget.onCancel();return KeyEventResult.handled;}return KeyEventResult.ignored;},child:TextField(controller:controller,focusNode:focus,autofocus:true,maxLines:1,style:const TextStyle(fontSize:12),decoration:InputDecoration(isDense:true,filled:true,fillColor:Theme.of(context).colorScheme.surface,contentPadding:const EdgeInsets.symmetric(horizontal:3),border:const OutlineInputBorder()),onSubmitted:(_)=>finish(),onTapOutside:(_)=>finish()));
}
class _RollPainter extends CustomPainter{
 _RollPainter({required this.notes,required this.base,required this.span,required this.ppq,required this.top,required this.now,required this.selected,required this.colors,this.division=16,this.ruler=false});final bool ruler;final List<Json> notes;final int base,span,ppq,top,division;final double now;final Set<int> selected;final ColorScheme colors;
 @override void paint(Canvas canvas,Size size){const key=pianoRollKeyWidth821,h=0.0,row=pianoRollRowHeight821,rows=pianoRollRows821;final w=math.max(1.0,size.width-key),scale=w/span,end=h+row*rows;final paint=Paint();void fill(Rect r,Color c){canvas.drawRect(r,paint..color=c);}void line(Offset a,Offset b,Color c){canvas.drawLine(a,b,paint..color=c..strokeWidth=1);}void text(String t,double x,double y,Color c){final p=TextPainter(text:TextSpan(text:t,style:TextStyle(fontSize:10,color:c)),textDirection:TextDirection.ltr,maxLines:1)..layout(maxWidth:math.max(1.0,size.width-x));p.paint(canvas,Offset(x,y));}
  fill(Offset.zero&size,colors.surfaceContainerLow);
  if(ruler){
   for(var i=0;i<=span~/ppq;i++){final x=key+i*ppq*scale;line(Offset(x,0),Offset(x,size.height),colors.outlineVariant);if(i%4==0&&i<span~/ppq)text((base~/ppq+i+1).toString(),x+2,3,colors.onSurface);}
   if(now>=base&&now<=base+span){final x=key+(now-base)*scale;line(Offset(x,0),Offset(x,size.height),const Color(0xffffd65f));}return;
  }
  for(var i=0;i<rows;i++){final pitch=top-i,y=pianoRollPitchY821(pitch),black=pianoRollBlackKey821(pitch);fill(Rect.fromLTWH(0,y,key,row),pianoRollKeyColor821(pitch));fill(Rect.fromLTWH(key,y,w,row),pianoRollGridColor821(pitch,colors));line(Offset(0,y+row),Offset(size.width,y+row),colors.outlineVariant);text(pianoRollPitchName821(pitch),4,y+4,black?Colors.white:const Color(0xff252932));}
  final grid=midiGrid583(ppq,division);if(grid*scale>=4){for(var t=((base+grid-1)~/grid)*grid;t<base+span;t+=grid){if(t%ppq!=0){final x=key+(t-base)*scale;line(Offset(x,h),Offset(x,end),colors.outlineVariant.withOpacity(.45));}}}
  for(var i=0;i<=span~/ppq;i++){final x=key+i*ppq*scale;line(Offset(x,0),Offset(x,size.height),colors.outlineVariant);}
  canvas.save();canvas.clipRect(Rect.fromLTWH(key,h,w,row*rows));for(final n in notes){final pitch=n['pitch'] as int,a=n['start'] as int,b=a+(n['length'] as int);if(pitch>top||pitch<=top-rows||a>=base+span||b<=base)continue;final x=key+(a-base)*scale,y=h+(top-pitch)*row;final r=Rect.fromLTWH(x,y+2,math.max(1.0,(b-a)*scale-1),row-4);canvas.drawRRect(RRect.fromRectAndRadius(r,const Radius.circular(3)),paint..color=selected.contains(n['id'])?colors.tertiary:colors.primary);if(n['lyric'].toString().isNotEmpty&&r.width>20){canvas.save();canvas.clipRect(r);text(n['lyric'].toString(),math.max(key+2,x+3),y+4,colors.onPrimary);canvas.restore();}}
  canvas.restore();if(now>=base&&now<=base+span){final x=key+(now-base)*scale;canvas.drawLine(Offset(x,0),Offset(x,size.height),paint..color=const Color(0xffffd65f)..strokeWidth=2);}}
 @override bool shouldRepaint(covariant _RollPainter old)=>true;
}
/// Publish the legacy-converted draft into the ordinary project journal. The
/// exported files remain available if publication is cancelled or rejected.
Future<void> createMobileTetoDraft(BuildContext context,DockServices original) async {
  if(!original.writable||original.transport.running||!mobileTetoPreparationAvailable)return;
  final revision=original.snapshot['revision'],at=original.snapshot['tick'];
  final selected=original.snapshot['selection'];
  final folder=selected is List&&selected.length==1?original.items('nodes').where((n)=>n['id']==selected.single&&n['asset']==null).firstOrNull:null;
  final parent=folder?['id'] as String?;
  if(revision is! int||at is! int)return;
  final label='${folder?['name']??'全体'} / ${(at/original.transport.rate).toStringAsFixed(3)} 秒';
  try{await exportMobileTetoScore(context,publishLabel:label,publish:(bytes)async{
    DockServices current(){
      if(!context.mounted)throw StateError('配置先が閉じられました');
      final latest=DockServices.of(context);
      if(!identical(latest.transport,original.transport)||!latest.writable||latest.transport.running||latest.snapshot['revision']!=revision||latest.snapshot['tick']!=at)throw StateError('プロジェクトまたは再生位置が変わりました');
      if(parent!=null&&!latest.transfers.editable(parent))throw StateError('配置先フォルダーが変更されました');
      return latest;
    }
    current();
    final parentDir=Directory('${(await applicationDataRoot()).path}/assets');await parentDir.create(recursive:true);
    final dir=await parentDir.createTemp('teto-draft-');var committed=false;
    try{
      if(bytes.length<26||bytes.length>65536)throw const FormatException('歌唱譜面サイズ不正');
      final file=File('${dir.path}/score.mid');await file.writeAsBytes(bytes,flush:true);
      final latest=current();latest.execute({'op':'publish_teto_score','name':'重音テト 歌唱譜面','path':file.path,'parent':parent,'start':at,'expected_revision':revision,'expected_tick':at});committed=true;
      // UI refresh is not part of the transaction; keep the registered asset.
      try{latest.openDock?.call('ピアノロール・歌唱');}catch(_){/* existing journal remains committed */}
    }finally{if(!committed&&await dir.exists())await dir.delete(recursive:true);}
  });}catch(e){if(context.mounted)reportDaw(context,e);}
}

Widget _mobileTetoDraftAction(BuildContext context,DockServices s)=>ListenableBuilder(listenable:environmentTasks,builder:(_,__) {
  final active=environmentTasks.active;final own=active==mobileTetoBankEnvironment||active==mobileTetoScoreEnvironment||active==mobileTetoExportEnvironment;
  final state=own?environmentTasks.state(active!):null;
  return ListTile(dense:true,leading:const Icon(Icons.music_note),title: Text(avsMessage822(context,'gui.25668dd03a4703c9')),subtitle:Text(state?.message??avsMessage822(context,'gui.2c8a29c99f10341d')),onTap:s.writable&&!s.playing&&active==null?()=>createMobileTetoDraft(context,s):null,trailing:own?(environmentTasks.canCancel(active!)?IconButton(tooltip:avsMessage822(context,'gui.68122dc8dae80bd1'),onPressed:()=>environmentTasks.cancelActive(active),icon:const Icon(Icons.stop_circle_outlined)):const SizedBox(width:20,height:20,child:CircularProgressIndicator(strokeWidth:2))):null);
});
class InstrumentBrowserDock extends StatefulWidget{
 const InstrumentBrowserDock({super.key});
 @override State<InstrumentBrowserDock> createState()=>_InstrumentBrowserDockState();
}
class _InstrumentBrowserDockState extends State<InstrumentBrowserDock>{
 final audition=MidiKeyAudition();
 bool soundfontBusy585=false;
 Future<void> soundfontAction585(Future<void> Function() action)async{if(soundfontBusy585)return;setState(()=>soundfontBusy585=true);try{await action();}finally{if(mounted)setState(()=>soundfontBusy585=false);}}
 InstrumentDrag? pendingInstrument584;Set<String> knownAssets584={};Object? pendingProject584;
 bool drumTarget584(MidiTarget t)=>t.asset['legacy']?['midi_default_channel']==9||t.notes.any((n)=>n['channel']==9);
 bool matchesInstrument584(MidiTarget t,InstrumentDrag i){if(i.drum)return drumTarget584(t);if(i.voice!=null)return t.asset['legacy']?['midi_voice_provider']==i.voice;return !drumTarget584(t)&&t.asset['legacy']?['midi_voice_provider']==null&&(t.score['programs'] as List?)?.firstOrNull==i.program;}
 bool canTone584(DockServices s,MidiTarget t)=>t.editable(s)&&s.items('nodes').where((n)=>n['asset']==t.asset['id']).every((n)=>s.transfers.editable(n['id'] as String));
 Future<void> openInstrument584(DockServices s,MidiTarget t,{required bool drums})async{
  if(!canTone584(s,t)){reportDaw(context,'この楽器の素材はロックされているか、再生中です');return;}
  if(drums){await editDrumPads(context,s,t.asset,audition:(p)=>audition.play(p,channel:9,settings:{...dawSettings(t.asset),'drum_map':<String,dynamic>{}},allowed:()=>mounted&&!s.transport.running,report:(e)=>reportDaw(context,e)));}
  else{final program=((t.score['programs'] as List?)?.firstOrNull as num?)?.toInt()??0;await editDawInstrument(context,s,t.asset,audition:(p,d)=>audition.play(p,program:program,settings:d,allowed:()=>mounted&&!s.transport.running,report:(e)=>reportDaw(context,e)));}
 }
 Future<void> editInstrument584(InstrumentDrag instrument)async{
  final s=DockServices.of(context),t=MidiTarget.selected(s);if(!s.writable||s.playing)return;
  if(t!=null&&matchesInstrument584(t,instrument)){await openInstrument584(s,t,drums:instrument.drum);return;}
  final candidates=<MidiTarget>[];
  for(final a in s.items('assets')){final m=a['legacy'];if(a['kind']!='midi'||m is! Map||m['midi_score'] is! Map)continue;final candidate=MidiTarget({'id':a['id'],'name':a['name']},a,Map<String,dynamic>.from(m['midi_score'] as Map),pool:true);if(matchesInstrument584(candidate,instrument)&&canTone584(s,candidate))candidates.add(candidate);}
  final action=await showDialog<String>(context:context,builder:(dialog)=>SimpleDialog(title:Text(avsFormat822(context,'format.605420336abafd70',{'v1': (instrument.name).toString()})),children:[if(candidates.isNotEmpty) Padding(padding:EdgeInsets.all(12),child:Text(avsMessage822(context,'gui.b99ac127775ee092'))),for(final c in candidates)SimpleDialogOption(onPressed:()=>Navigator.pop(dialog,c.asset['id'] as String),child:Text(c.asset['name'].toString())),if(s.createInstrument!=null)SimpleDialogOption(onPressed:()=>Navigator.pop(dialog,'__create584'),child: Text(avsMessage822(context,'gui.031134325d3861e9'))),SimpleDialogOption(onPressed:()=>Navigator.pop(dialog),child: Text(avsMessage822(context,'gui.68f563da140e772e')))]));
  if(!mounted||action==null)return;final latest=context.getInheritedWidgetOfExactType<DockServices>();if(latest==null||!latest.writable||latest.playing||latest.snapshot['revision']!=s.snapshot['revision']||!identical(latest.focus,s.focus))return;
  if(action=='__create584'){pendingInstrument584=instrument;knownAssets584=latest.items('assets').map((a)=>a['id'] as String).toSet();pendingProject584=latest.focus;latest.createInstrument?.call(instrument);return;}
  final chosen=candidates.where((c)=>c.asset['id']==action).firstOrNull;if(chosen!=null)await openInstrument584(latest,chosen,drums:instrument.drum);
 }
 @override void didChangeDependencies(){super.didChangeDependencies();final s=DockServices.of(context),pending=pendingInstrument584;if(pending==null)return;if(!identical(pendingProject584,s.focus)){pendingInstrument584=null;return;}final t=MidiTarget.selected(s);if(!s.writable||s.playing||t==null||knownAssets584.contains(t.asset['id'])||!matchesInstrument584(t,pending))return;pendingInstrument584=null;WidgetsBinding.instance.addPostFrameCallback((_){if(!mounted)return;final latest=context.getInheritedWidgetOfExactType<DockServices>();if(latest==null)return;final current=MidiTarget.selected(latest);if(current!=null&&current.asset['id']==t.asset['id']&&identical(latest.focus,s.focus))unawaited(openInstrument584(latest,current,drums:pending.drum));});}
 @override void dispose(){audition.dispose();super.dispose();}
 @override Widget build(BuildContext context){final s=DockServices.of(context),t=MidiTarget.selected(s),enabled=t?.editable(s)==true;return ListView(padding:const EdgeInsets.all(6),children:[ Text(avsMessage822(context,'gui.cebe2a22c19f1316')),
 if(mobileTetoPreparationAvailable)_mobileTetoDraftAction(context,s),
 for(final instrument in midiInstruments)Draggable<InstrumentDrag>(data:instrument,maxSimultaneousDrags:s.writable&&!s.playing?1:0,dragAnchorStrategy:pointerDragAnchorStrategy,feedback:Material(child:Chip(label:Text(instrument.name))),child:Card(child:ListTile(dense:true,leading:Icon(instrument.drum?Icons.album:instrument.voice==null?Icons.piano:Icons.record_voice_over_outlined),title:Text(instrument.name),subtitle:instrument.voice!=null? Text(avsMessage822(context,'gui.243246a966c61cae')):null,trailing:Row(mainAxisSize:MainAxisSize.min,children:[if(t!=null&&instrument.program!=null&&!drumTarget584(t)&&t.asset['legacy']?['midi_voice_provider']==null)IconButton(tooltip:avsMessage822(context,'gui.a2ff7fde8d4a917a'),onPressed:enabled?()=>commitMidi(context,s,t,t.notes,program:[0,instrument.program!],onError:(v){if(mounted)reportDaw(context,v);}):null,icon:const Icon(Icons.swap_horiz)),if(instrument.voice==null)IconButton(tooltip:instrument.drum?avsMessage822(context,'gui.babd205ef9306c9e'):avsMessage822(context,'gui.542bbae21a67da48'),onPressed:s.writable&&!s.playing?()=>editInstrument584(instrument):null,icon:Icon(instrument.drum?Icons.grid_view:Icons.tune))else IconButton(tooltip:avsMessage822(context,'gui.e3bed8b84166115a'),onPressed:s.writable&&!s.playing?()=>configureVocalInstrument585(context,instrument.voice!):null,icon:const Icon(Icons.settings_outlined))])))),const Divider(), Text(avsMessage822(context,'gui.b2d74cd75c88ba70')),if(t==null) Text(avsMessage822(context,'gui.c5f0ccf55e2fc351')),if(t!=null)...[if(!t.pool&&t.asset['legacy']?['midi_voice_provider']==null)SwitchListTile(dense:true,title: Text(avsMessage822(context,'gui.c4150219e52cef32')),subtitle: Text(avsMessage822(context,'gui.f52b22e0e3d2170f')),value:t.node['legacy']?['daw_chord_follow_v1']==true,onChanged:enabled? (v)=>s.command({'op':'set_daw_chord_follow','id':t.node['id'],'enabled':v,'expected_revision':s.snapshot['revision']}):null),if(t.asset['legacy']?['midi_plugin_render_v1'] is Map)...[Text(avsFormat822(context,'format.d5be3bf32a2d8c4d',{'v1': (t.asset['legacy']['midi_plugin_render_v1']['label']).toString()})), Text(avsMessage822(context,'gui.1e5b516afff4c051')),if(!t.pool)TextButton.icon(onPressed:enabled?()=>s.command({'op':'set_midi_plugin_render','id':t.node['id'],'expected_revision':s.snapshot['revision']}):null,icon:const Icon(Icons.undo),label: Text(avsMessage822(context,'gui.6e3ced5ddbd8fae4')))],if(t.asset['legacy']?['midi_voice_provider']==null)...[if(soundfontBusy585)const LinearProgressIndicator(),TextButton.icon(onPressed:enabled&&!soundfontBusy585?()=>soundfontAction585(()=>installGeneralUser(context,s,t.asset)):null,icon:const Icon(Icons.cloud_download),label: Text(avsMessage822(context,'gui.b3992611936b0a0e'))),TextButton.icon(onPressed:enabled&&!soundfontBusy585?()=>soundfontAction585(()=>importSoundFont(context,s,t.asset)):null,icon:const Icon(Icons.download),label: Text(avsMessage822(context,'gui.4e7a66a84bdb5b41'))),TextButton.icon(onPressed:enabled&&!soundfontBusy585?()=>soundfontAction585(()=>chooseInstalledSoundFont(context,s,t.asset)):null,icon:const Icon(Icons.library_music),label: Text(avsMessage822(context,'gui.ef34597bcb86f765'))),if(dawSettings(t.asset)['soundfont']!=null)TextButton(onPressed:enabled?()=>setDaw(context,s,t.asset,{...dawSettings(t.asset),'soundfont':null,'soundfont_sha256':null}):null,child: Text(avsMessage822(context,'gui.6ab509a069d08589'))),TextButton.icon(onPressed:enabled?()=>editDawInstrument(context,s,t.asset,audition:(p,d)=>audition.play(p,program:((t.score['programs'] as List).first as num).toInt(),settings:d,allowed:()=>mounted&&!s.transport.running,report:(e)=>reportDaw(context,e))):null,icon:const Icon(Icons.tune),label: Text(avsMessage822(context,'gui.8143fe0851b5db68'))),TextButton.icon(onPressed:enabled?()=>editDrumPads(context,s,t.asset,audition:(p)=>audition.play(p,channel:9,settings:{...dawSettings(t.asset),'drum_map':<String,dynamic>{}},allowed:()=>mounted&&!s.transport.running,report:(e)=>reportDaw(context,e))):null,icon:const Icon(Icons.grid_view),label: Text(avsMessage822(context,'gui.3c235112686f27ec')))]],const Divider(),DawPluginInventory(score:t?.score,placementId:t!=null&&!t.pool?t.node['id'] as String:null)]);}
}
