import 'avs_language822.dart';
import 'aivmx_inspection_dialog826.dart';
import 'environment_tasks.dart';
import 'voice_pack433.dart';
import 'mobile_teto_speech314.dart';
import 'generation_analysis.dart';
import 'package:flutter/material.dart';
import 'dock_services.dart';
import 'speech_production.dart';
import 'speech_check_widget757.dart';
import 'ai_production.dart';
import 'ai_docks.dart';
import 'production_jobs.dart';
import 'reference_media.dart';
import 'environment_speech.dart';
import 'environment_voice_execution.dart';
import 'environment_aivis.dart';
import 'bundled_aivis_frontend.dart';
import 'environment_teto_speech.dart';
import 'platform/native_library.dart' as platform;

Widget buildAiCenter(String id)=>const AiCenterDock();
Widget buildSpeechDock(String id)=>const SpeechDock();

class _ProviderCard extends StatelessWidget {
  const _ProviderCard(this.production,this.provider);
  final SpeechProduction production;final String provider;
  bool get supported=>platform.environmentLlamaRid!=null||(provider=='VOICEVOX'&&bundledVoiceAvailable)||(provider=='AivisSpeech'&&aivisHubAvailable591)||(provider==speechProviders[2]&&mobileTetoSpeechAvailable);
  @override Widget build(BuildContext context)=>ListenableBuilder(listenable:environmentTasks,builder:(context,_){
    final active=environmentTasks.active;final own=active!=null&&(provider=='VOICEVOX'?active.startsWith('voicevox'):provider=='AivisSpeech'?active.startsWith('aivis'):active==tetoSpeechEnvironment);
    final progress=own?environmentTasks.state(active):null;final match=RegExp(r'(\d+(?:\.\d+)?)%').firstMatch(progress?.message??'');final percent=match==null?null:(double.tryParse(match.group(1)!)??0).clamp(0,100).toDouble();
    final detail=progress?.message??(supported?production.status(provider):'このOSの内蔵エンジン未接続');
    return Card(clipBehavior:Clip.antiAlias,child:Stack(children:[if(progress?.active==true&&percent!=null)Positioned.fill(child:FractionallySizedBox(alignment:Alignment.centerLeft,widthFactor:percent/100,child:ColoredBox(color:Theme.of(context).colorScheme.primaryContainer))),ListTile(title:Text(own&&environmentTasks.target!=null?environmentTasks.target!:provider),subtitle:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(detail,maxLines:2,overflow:TextOverflow.ellipsis),if(detail.contains('Traceback')||detail.startsWith('未接続:')||progress?.phase==EnvironmentPhase.failed)TextButton(onPressed:()=>showDialog<void>(context:context,builder:(ctx)=>AlertDialog(title:Text(avsFormat822(context,'format.a86c89c96b3f194a',{'v1': (provider).toString()})),content:SingleChildScrollView(child:SelectableText(detail)),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.603bc62f3f34e958')))])),child: Text(avsMessage822(context,'gui.ee19c5ce4fb0387c'))),SpeechSampleCheck757(production:production,provider:provider,enabled:supported&&!production.generating&&active==null)]),trailing:progress?.active==true?(percent==null?const SizedBox.square(dimension:20,child:CircularProgressIndicator(strokeWidth:2)):Text('${percent.toStringAsFixed(0)}%')):TextButton(onPressed:!supported||production.generating||production.probing(provider)||active!=null?null:()async{
      if(provider=='VOICEVOX'){if(!await voicevoxInstallPresent()){if(!context.mounted||!await setupSpeechRuntime(context,voicevoxEnvironment))return;}}
      else if(provider=='AivisSpeech'){if(bundledAivisAcousticAvailable){if(!await bundledAivisAcousticPresent()){if(!context.mounted||!await setupBundledAivisAcoustic(context))return;}}else if(!await aivisInstallPresent()){if(!context.mounted||!await setupAivisRuntime(context))return;}}
      else if(provider==speechProviders[2]){if(!await tetoSpeechInstallPresent()){if(!context.mounted||!await setupTetoSpeech(context))return;}}
      if(context.mounted)await production.probe(provider);
    },child: Text(avsMessage822(context,'gui.806e64bf632bb48b'))))]));
  });
}
class AiCenterDock extends StatelessWidget {
  const AiCenterDock({super.key});
  @override Widget build(BuildContext context){final s=DockServices.of(context),p=s.speech;if(p==null)return const SizedBox.shrink();
    return ListenableBuilder(listenable:Listenable.merge([p,s.jobs,environmentTasks,if(s.ai!=null)s.ai!]),builder:(context,_)=>ListView(padding:const EdgeInsets.all(8),children:[
      Text(avsMessage822(context,'gui.ca2b300f07bd23a3'),style:Theme.of(context).textTheme.titleMedium),
      for(final provider in speechProviders)_ProviderCard(p,provider),
      FilledButton.tonalIcon(onPressed:s.openDock==null?null:()=>s.openDock!('音声・会話'),icon:const Icon(Icons.record_voice_over),label: Text(avsMessage822(context,'gui.cbfe70a32c463e2f'))),
      if(s.ai!=null)LlmCard(ai:s.ai!,services:s),
      FilledButton.tonal(onPressed:s.openDock==null?null:()=>s.openDock!('AI編集'),child: Text(avsMessage822(context,'gui.ea180b9bdbd6c79e'))),
      FilledButton.tonal(onPressed:s.openDock==null?null:()=>s.openDock!('資料画像検索'),child: Text(avsMessage822(context,'gui.64861bdfdbc0e69f'))),
      for(final name in ['画像生成AI','映像・音声解析'])FilledButton.tonal(onPressed:s.openDock==null?null:()=>s.openDock!(name),child:Text(name)),
      const Divider(),Text(avsMessage822(context,'gui.d36be3a9903f3009'),style:Theme.of(context).textTheme.titleMedium),
      if(s.jobs.snapshots.isEmpty) Text(avsMessage822(context,'gui.cc6a59787bbb0083')),
      for(final j in s.jobs.snapshots)Card(child:ListTile(title:Text(j.dock),subtitle:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(j.message),LinearProgressIndicator(value:j.percent/100)]),trailing:[speechJob,articleJob,draftJob,editJob,modelJob,referenceSearchJob,referenceImageJob,visionLabelJob,researchPageJob,comfyJob,mediaAnalysisJob].contains(j.dock)&&j.status==ProductionStatus.running?IconButton(tooltip:avsMessage822(context,'gui.436dc09ad9b04fbf'),onPressed:()=>s.jobs.cancel(j.dock),icon:const Icon(Icons.stop_circle_outlined)):null)),
    ]));
  }
}
class SpeechDock extends StatefulWidget {const SpeechDock({super.key});@override State<SpeechDock> createState()=>_SpeechDockState();}
class _SpeechDockState extends State<SpeechDock>{
  bool conversation=false,articleMode=false,articleTab=false;
  int speaker=0;String provider=speechProviders.first,query='';
  Future<void> settings(SpeechProduction p)async{var gap=p.gap.toDouble();final value=await showDialog<int>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,set)=>AlertDialog(title: Text(avsMessage822(context,'gui.f94288f62b586078')),content:Column(mainAxisSize:MainAxisSize.min,children:[Text(avsFormat822(context,'format.85cb38311ed8c047',{'v1': (gap.round()).toString()})),Slider(min:0,max:5000,divisions:100,value:gap,onChanged:(v)=>set(()=>gap=v))]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,gap.round()),child: Text(avsMessage822(context,'gui.80b89d5ebaad6bbf')))])));if(mounted&&value!=null&&!p.generating)p.setGap(value);}

  @override Widget build(BuildContext context){final s=DockServices.of(context),p=s.speech;if(p==null)return const SizedBox.shrink();
    return ListenableBuilder(listenable:Listenable.merge([p,s.jobs,environmentTasks,if(s.ai!=null)s.ai!]),builder:(context,_){
      final job=s.jobs.get(speechJob),enabled=!p.generating&&!s.busy;
      final cast=p.cast,turns=p.turns,voices=p.voices;final slot=speaker.clamp(0,cast.length-1).toInt();
      return ListView(padding:const EdgeInsets.all(8),children:[
        SegmentedButton<bool>(segments: [ButtonSegment(value:false,label:Text(avsMessage822(context,'gui.0173d0112b23e373'))),ButtonSegment(value:true,label:Text(avsMessage822(context,'gui.11276962bb4ec52e')))],selected:{articleMode},onSelectionChanged:s.ai==null?null:(v)=>setState((){articleMode=v.single;articleTab=articleMode;})),
        if(articleMode)TextButton(onPressed:()=>setState(()=>articleTab=!articleTab),child:Text(articleTab?avsMessage822(context,'gui.13d9a136495a57fd'):avsMessage822(context,'gui.8385bc843c1407e5'))),
        if(articleMode&&articleTab&&s.ai!=null)ArticleDraftPanel(services:s,ai:s.ai!,speech:p,onApplied:()=>setState((){articleTab=false;conversation=true;}))else ...[
        SegmentedButton<bool>(segments: [ButtonSegment(value:false,label:Text(avsMessage822(context,'gui.65c842f9d71a61a7'))),ButtonSegment(value:true,label:Text(avsMessage822(context,'gui.c88715bdf2b32926')))],selected:{conversation},onSelectionChanged:(v)=>setState(()=>conversation=v.single)),
        if(!conversation)...[
          Wrap(spacing:6,runSpacing:4,children:[for(var i=0;i<cast.length;i++)ChoiceChip(label:Text('${String.fromCharCode(65+i)} ${cast[i]?.name??avsMessage822(context,'gui.364c55728654c3fa')}'),selected:slot==i,onSelected:enabled?(_)=>setState(()=>speaker=i):null),ActionChip(avatar:const Icon(Icons.add,size:18),label: Text(avsMessage822(context,'gui.8c528d3731b0d874')),onPressed:enabled&&cast.length<6?(){p.setCount(cast.length+1);setState(()=>speaker=cast.length);}:null)]),
          if(cast.length>1&&slot==cast.length-1&&!turns.any((t)=>t.speaker==slot))Align(alignment:Alignment.centerRight,child:TextButton(onPressed:enabled?(){p.setCount(cast.length-1);setState(()=>speaker=cast.length-2);}:null,child: Text(avsMessage822(context,'gui.2daa097a32bf070b')))),
          Wrap(spacing:4,children:[for(final v in speechProviders)ChoiceChip(label:Text(v==speechProviders[2]?avsMessage822(context,'gui.0b803bedf93edaf1'):v),selected:provider==v,onSelected:enabled?(_)=>setState((){provider=v;query='';}):null)]),
          TextField(key:ValueKey(provider),decoration: InputDecoration(prefixIcon:Icon(Icons.search),hintText:avsMessage822(context,'gui.940906a58af68c0f'),border:InputBorder.none),onChanged:(v)=>setState(()=>query=v)),
          _ProviderCard(p,provider),
          if(provider=='VOICEVOX')VoicePackCatalog433(query:query,enabled:enabled,onInstalled:()=>p.probe('VOICEVOX')),
          if(provider=='AivisSpeech'&&aivisHubAvailable591)FilledButton.tonal(onPressed:enabled&&environmentTasks.active==null?()async{if(await setupBundledAivisHub(context)&&mounted)await p.probe(provider);}:null,child: Text(avsMessage822(context,'gui.accf33e8ecbf055b'))),
          if(provider=='AivisSpeech')TextButton.icon(
            onPressed:enabled?()=>showAivmxInspection826(context):null,
            icon:const Icon(Icons.info_outline),label: Text(avsMessage822(context,'gui.ff918908ec2a985c'))),
                if(provider=='AivisSpeech'&&localAivisAvailable823)TextButton.icon(onPressed:enabled&&environmentTasks.active==null?()async{if(await addLocalAivis823(context)&&mounted)await p.probe('AivisSpeech');}:null,icon:const Icon(Icons.upload_file_outlined),label: Text(avsMessage822(context,'gui.6891707f3f2b151e'))),
 if(provider=='AivisSpeech'&&aivisDesktopHubManager593)TextButton.icon(onPressed:enabled&&environmentTasks.active==null?()async{if(await manageAivisHub593(context)&&mounted)await p.probe(provider);}:null,icon:const Icon(Icons.library_music_outlined),label: Text(avsMessage822(context,'gui.3ef3e8ad9fefea56'))),
          for(final v in voices.where((v)=>v.provider==provider&&v.name.toLowerCase().contains(query.toLowerCase())))Card(child:ListTile(dense:true,leading:CircleAvatar(child:Text(String.fromCharCode(65+slot))),title:Text(v.name),subtitle:Text(v.provider),selected:cast[slot]?.key==v.key,trailing:Icon(cast[slot]?.key==v.key?Icons.check:Icons.chevron_right),onTap:enabled?()=>p.setVoice(slot,v.key):null)),
          FilledButton(onPressed:cast.every((v)=>v!=null)&&enabled?()=>setState(()=>conversation=true):null,child: Text(avsMessage822(context,'gui.34b7f7b3685eb8c1'))),
        ]else ...[
          Row(children:[ Expanded(child:Text(avsMessage822(context,'gui.c88715bdf2b32926'))),IconButton(tooltip:avsMessage822(context,'gui.f94288f62b586078'),onPressed:enabled?()=>settings(p):null,icon:const Icon(Icons.settings_outlined))]),
          ReorderableListView.builder(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),buildDefaultDragHandles:false,itemCount:turns.length,onReorder:(from,to){if(!enabled)return;if(to>from)to--;if(to!=from)p.reorderTurn(turns[from].id,to);},itemBuilder:(context,i)=>_TurnCard(key:ValueKey(turns[i].id),production:p,turn:turns[i],index:i,enabled:enabled)),
          if(turns.isEmpty) Text(avsMessage822(context,'gui.3247fba5224281b1')),
          Wrap(spacing:4,runSpacing:4,children:[for(var i=0;i<cast.length;i++)ActionChip(avatar:const Icon(Icons.add,size:16),onPressed:enabled&&cast[i]!=null&&turns.length<100?()=>p.addTurn(i):null,label:Text(cast[i]?.name??avsFormat822(context,'format.35928f169d60a59d',{'v1': (String.fromCharCode(65+i)).toString()})))]),
          FilledButton.icon(onPressed:s.writable&&!s.playing&&p.ready?s.generateSpeech:null,icon:const Icon(Icons.record_voice_over),label: Text(avsMessage822(context,'gui.8515273a9f1429da'))),
        ],
        ],
        if(job!=null)...[LinearProgressIndicator(value:job.percent/100),Text('${job.message} ${job.percent}%'),if(job.status==ProductionStatus.running)TextButton.icon(onPressed:()=>s.jobs.cancel(speechJob),icon:const Icon(Icons.stop_circle_outlined),label: Text(avsMessage822(context,'gui.436dc09ad9b04fbf')))],
      ]);
    });
  }
}
class _TurnCard extends StatelessWidget {
  const _TurnCard({super.key,required this.production,required this.turn,required this.index,required this.enabled});
  final SpeechProduction production;final SpeechTurn turn;final int index;final bool enabled;
  Future<void> menu(BuildContext context,Offset global)async{
    if(!enabled)return;final overlay=Overlay.of(context).context.findRenderObject() as RenderBox;final pos=overlay.globalToLocal(global);
    final action=await showMenu<String>(context:context,position:RelativeRect.fromSize(Rect.fromLTWH(pos.dx,pos.dy,0,0),overlay.size),items: [PopupMenuItem(value:'audio',child:Text(avsMessage822(context,'gui.aede73c40910b5c4'))),PopupMenuItem(value:'delete',child:Text(avsMessage822(context,'gui.8deafb711f09a3a2')))]);
    if(!context.mounted||production.generating)return;final i=production.turns.indexWhere((t)=>t.id==turn.id);if(i<0)return;if(action=='delete'){production.deleteTurn(i);return;}if(action!='audio')return;
    var speed=turn.speed??production.speed,volume=turn.volume??production.volume;
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,set)=>AlertDialog(title: Text(avsMessage822(context,'gui.63ee1e939e94ca15')),content:Column(mainAxisSize:MainAxisSize.min,children:[Text(avsFormat822(context,'format.c62d3db6bf41b1ca',{'v1': (speed.toStringAsFixed(2)).toString()})),Slider(min:.5,max:2,value:speed,onChanged:(v)=>set(()=>speed=v)),Text(avsFormat822(context,'format.9c59da1b04c69786',{'v1': (volume.toStringAsFixed(2)).toString()})),Slider(min:0,max:2,value:volume,onChanged:(v)=>set(()=>volume=v))]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.80b89d5ebaad6bbf')))])));if(context.mounted&&ok==true&&!production.generating)production.setTurnAudio(turn.id,speed,volume);
  }
  @override Widget build(BuildContext context){final colors=Theme.of(context).colorScheme,right=turn.speaker.isOdd,fill=right?colors.secondaryContainer:colors.primaryContainer,ink=right?colors.onSecondaryContainer:colors.onPrimaryContainer;
    final badge=CircleAvatar(radius:17,backgroundColor:fill,foregroundColor:ink,child:Text(String.fromCharCode(65+turn.speaker)));
    final card=GestureDetector(onSecondaryTapUp:enabled?(d)=>menu(context,d.globalPosition):null,child:Card(color:fill,margin:const EdgeInsets.symmetric(vertical:5),child:Padding(padding:const EdgeInsets.fromLTRB(10,4,10,7),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      ReorderableDragStartListener(index:index,enabled:enabled,child:MouseRegion(cursor:enabled?SystemMouseCursors.grab:SystemMouseCursors.basic,child:Padding(padding:const EdgeInsets.symmetric(vertical:7),child:Row(children:[Expanded(child:Text(production.cast[turn.speaker]?.name??String.fromCharCode(65+turn.speaker),style:TextStyle(color:ink),overflow:TextOverflow.ellipsis)),Icon(Icons.drag_indicator,color:ink,size:17),if(enabled)GestureDetector(onTapDown:(d)=>menu(context,d.globalPosition),child:Icon(Icons.more_horiz,color:ink,size:19))])))),
      TextFormField(initialValue:turn.text,enabled:enabled,minLines:2,maxLines:6,maxLength:12000,style:TextStyle(color:ink),decoration:InputDecoration(border:InputBorder.none,hintText:avsMessage822(context,'gui.25e82632908854a7'),hintStyle:TextStyle(color:ink.withValues(alpha:.65)),counterText:''),onChanged:(v){final i=production.turns.indexWhere((t)=>t.id==turn.id);if(i>=0)production.editTurn(i,v);}),
    ]))));
    return Row(crossAxisAlignment:CrossAxisAlignment.start,children:[if(!right)badge else const SizedBox(width:34),const SizedBox(width:6),Expanded(child:card),const SizedBox(width:6),if(right)badge else const SizedBox(width:34)]);
  }
}
