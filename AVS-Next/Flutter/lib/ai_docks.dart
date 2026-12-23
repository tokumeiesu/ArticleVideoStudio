import 'dart:async';
import 'storyboard926.dart';
import 'transcript_marker_dock909.dart';
import 'multi_digest_dock920.dart';
import 'saved_edit_chat923.dart';
import 'batch_language903.dart';
import 'edit_batch902.dart';
import 'narration_plan901.dart';
import 'subtitles436.dart';
import 'caption_flow900.dart';
import 'deck_ai561.dart';
import 'quality_review446.dart';
import 'video_agent435.dart';
import 'production_jobs.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'ai_production.dart';
import 'avs_language822.dart';
import 'ai_edit_command_l10n.dart';
import 'dock_services.dart';
import 'property_docks.dart';
import 'speech_production.dart';
import 'reference_media.dart';
import 'environment_llama_model.dart';
import 'environment_whisper.dart';

Widget buildAiEditDock(String id)=>const AiEditDock();
void aiNotice(BuildContext context,Object error)=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(avsDiagnostic822(context,error.toString()))));
class LlmCard extends StatefulWidget {
  const LlmCard({super.key,required this.ai,required this.services});final AiProduction ai;final DockServices services;
  @override State<LlmCard> createState()=>_LlmCardState();
}
class _LlmCardState extends State<LlmCard>{
  @override Widget build(BuildContext context)=>Card(child:Padding(padding:const EdgeInsets.all(10),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[ Text(avsMessage822(context,'gui.475b5e5b30d2b923')),FutureBuilder<String?>(future:llamaModelName(),builder:(context,snapshot)=>Text(!llamaAvailable?avsMessage822(context,'gui.dcd2dcd727b2937d'):snapshot.data??avsMessage822(context,'gui.779f38c0f073252e'))),Text(bundledLlamaAvailable?avsFormat822(context,'format.d2b68b9fd585e943',{'v1': (llamaOutputLimit==4096?16384:4096).toString(), 'v2': (llamaOutputLimit).toString()}):avsMessage822(context,'gui.6578149fe6fdbc2e')),if(widget.ai.error.isNotEmpty)Text(widget.ai.error),])));

}
class ArticleDraftPanel extends StatelessWidget {
  const ArticleDraftPanel({super.key,required this.services,required this.ai,required this.speech,required this.onApplied});
  final DockServices services;final AiProduction ai;final SpeechProduction speech;final VoidCallback onApplied;
  @override Widget build(BuildContext context){final a=ai,enabled=!a.busy&&!speech.generating&&!services.busy;final selected=services.items('assets').where((x)=>x['id']==services.selectedAssetId&&x['legacy'] is Map&&(x['legacy']['VisionDescription'] is String||x['legacy']['MediaAnalysis'] is Map)).firstOrNull;return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
     Text(avsMessage822(context,'gui.a413271ab80d6629')), Text(avsMessage822(context,'gui.099b69ad004c4f71')),
    TextFormField(key:ValueKey(('url',a.sourceEpoch)),initialValue:a.url,enabled:enabled,maxLength:4096,decoration: InputDecoration(labelText:avsMessage822(context,'gui.10e66ba130bcc523'),border:InputBorder.none),onChanged:a.setUrl),
    FilledButton.tonalIcon(onPressed:enabled&&a.url.trim().isNotEmpty?()=>a.fetch(services.jobs):null,icon:const Icon(Icons.download),label: Text(avsMessage822(context,'gui.ab632d77ab24ed76'))),
    if(a.body.isNotEmpty)Text(a.fetchedUrl.isEmpty?avsMessage822(context,'gui.e54b095f5dd5a7e8'):avsFormat822(context,'format.8b7a6f956c9634cf',{'v1': (a.fetchedUrl).toString()})),
    TextFormField(key:ValueKey(('title',a.sourceEpoch)),initialValue:a.title,enabled:enabled,maxLength:512,decoration: InputDecoration(labelText:avsMessage822(context,'gui.83254fff9ba12176'),border:InputBorder.none),onChanged:a.setTitle),
    TextFormField(key:ValueKey(('body',a.sourceEpoch)),initialValue:a.body,enabled:enabled,minLines:4,maxLines:10,maxLength:60000,decoration: InputDecoration(labelText:avsMessage822(context,'gui.2ce64210b1d11f3a'),border:InputBorder.none),onChanged:a.setBody),
    if(a.images.isNotEmpty)ExpansionTile(title:Text(avsFormat822(context,'ai.article.imageCandidates',{'count':a.images.length})),children:[for(final url in a.images)ListTile(dense:true,title:Text(url,maxLines:2,overflow:TextOverflow.ellipsis),trailing:IconButton(tooltip:avsMessage822(context,'gui.4343b399107114cd'),onPressed:()=>Clipboard.setData(ClipboardData(text:url)),icon:const Icon(Icons.copy)))]),
    TextFormField(key:ValueKey(('instruction',a.sourceEpoch)),initialValue:a.instruction,enabled:enabled,minLines:2,maxLines:4,maxLength:2000,decoration: InputDecoration(labelText:avsMessage822(context,'gui.462b74a242130abc'),border:InputBorder.none),onChanged:a.setInstruction),
    if(selected!=null)Text(avsFormat822(context,'ai.script.sourceNote',{'name':selected['name']})),
    FilledButton.tonal(onPressed:services.openDock==null?null:()=>services.openDock!('資料画像検索'),child: Text(avsMessage822(context,'gui.2779095d1af81a07'))),
    LlmCard(ai:a,services:services),Text(avsFormat822(context,'format.35928f169d60a59d',{'v1': (speech.cast.map((v)=>v?.name??"未選択").join(" / ")).toString()})),
    FilledButton.icon(onPressed:enabled&&llamaAvailable&&a.body.trim().isNotEmpty&&speech.cast.every((v)=>v!=null)?()async{
      final epoch=a.generation,revision=services.snapshot['revision'],body=a.body,title=a.title,instruction=a.instruction,url=a.url,cast=speech.cast.map((v)=>v?.key).join('|');
      if(!await llamaModelPresent()){if(!context.mounted||!await setupLlamaModel(context))return;}
      if(!context.mounted)return;final latest=DockServices.of(context);if(latest.ai!=a||a.generation!=epoch||latest.snapshot['revision']!=revision||a.busy||speech.generating||a.body!=body||a.title!=title||a.instruction!=instruction||a.url!=url||speech.cast.map((v)=>v?.key).join('|')!=cast)return;
      await a.generate(latest.jobs,speech,material:selected==null?null:materialContext(selected));
    }:null,icon:const Icon(Icons.auto_awesome),label: Text(avsMessage822(context,'gui.5b001b58e077257d'))),
    if(a.draft.isNotEmpty)...[const Divider(),Text(avsFormat822(context,'ai.script.draftCount',{'count':a.draft.length})),SelectableText(a.draft.map((t)=>'${String.fromCharCode(65+t.speaker)}: ${t.text}').join('\n')),
      if(!a.canApply(speech)) Text(avsMessage822(context,'gui.b03a50c991e78087')),
      FilledButton(onPressed:enabled&&a.canApply(speech)?()async{final candidate=a.draft;final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.1dce5b9736aa2eef')),content: Text(avsMessage822(context,'gui.6501183f861aa40b')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.5e0e1efd1bae2265')))]));if(!context.mounted||ok!=true)return;if(identical(candidate,a.draft)&&a.apply(speech)){onApplied();}else{aiNotice(context,'台本または会話が変わりました');}}:null,child: Text(avsMessage822(context,'gui.6c85e6af3e65e946')))],
    for(final k in [articleJob,draftJob])if(services.jobs.get(k)?.active==true)TextButton.icon(onPressed:()=>services.jobs.cancel(k),icon:const Icon(Icons.stop_circle_outlined),label: Text(avsMessage822(context,'gui.436dc09ad9b04fbf'))),
  ]);}
}

final aiEditSettings941=_AiEditSettings941();
class _AiEditSettings941 extends ChangeNotifier{
  bool autoApply=false,allowAudio=false,review=false,refine=false,vision=false;
  void update(VoidCallback change){change();notifyListeners();}
}
Future<void> showAiEditSettings941(BuildContext context)=>showDialog<void>(context:context,builder:(ctx){
  final prefs=aiEditSettings941;
  return AlertDialog(title:const Text('AI'),content:SizedBox(width:450,child:ListenableBuilder(listenable:prefs,
    builder:(context,_)=>ListView(shrinkWrap:true,children:[
      SwitchListTile(title:Text(avsMessage822(ctx,'gui.986bca8a2c26ff73')),value:prefs.autoApply,onChanged:(v)=>prefs.update(()=>prefs.autoApply=v)),
      SwitchListTile(title:Text(avsMessage822(ctx,'gui.fc2e140f001b0f66')),value:prefs.allowAudio,onChanged:(v)=>prefs.update(()=>prefs.allowAudio=v)),
      if(prefs.autoApply)SwitchListTile(title:Text(avsMessage822(ctx,'gui.a6d7d95109099081')),value:prefs.review,onChanged:(v)=>prefs.update(()=>prefs.review=v)),
      if(prefs.autoApply&&prefs.review)...[
        if(visionDesktopAvailable457)SwitchListTile(title:Text(avsMessage822(ctx,'gui.0580b8829fdba4fe')),value:prefs.vision,onChanged:(v)=>prefs.update(()=>prefs.vision=v)),
        SwitchListTile(title:Text(avsMessage822(ctx,'gui.ac1bd5c76e533e80')),value:prefs.refine,onChanged:(v)=>prefs.update(()=>prefs.refine=v)),
      ],
    ]))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(avsMessage822(ctx,'gui.603bc62f3f34e958')))]);
});

class AiEditDock extends StatefulWidget {const AiEditDock({super.key});@override State<AiEditDock> createState()=>_AiEditDockState();}
class _AiEditDockState extends State<AiEditDock>{
  ({PreparedStoryboard926 prepared,int revision,int tick,Object? project,String? visual})? storyboard926;
  bool storyBusy926=false;
  bool storyScope926(DockServices now,int revision,int tick,Object? project)=>
    now.writable&&!now.playing&&now.items('nodes').isEmpty&&selectedPlacements(now).isEmpty&&
    now.snapshot['revision']==revision&&now.snapshot['tick']==tick&&now.raster?.controls.projectEpoch==project;
  void discardStory926(){
    final old=storyboard926;storyboard926=null;
    if(old!=null)unawaited(old.prepared.discard().catchError((Object _){}));
  }
  void applyStory926(BuildContext context){
    final pending=storyboard926;
    if(pending==null)throw StateError('適用する動画案がありません。');
    final now=DockServices.of(context);
    if(!storyScope926(now,pending.revision,pending.tick,pending.project))throw StateError('プロジェクトが変わったため適用しません。');
    now.execute(pending.prepared.command(pending.revision,pending.tick,(now.project['tick_rate'] as int?)??1000));
    setState((){storyboard926=null;history.add(('生成したカードと音声案を共通タイムラインに配置しました。Undo一回で戻せます。',false));});
  }
  final instruction=TextEditingController();
  final savedEditChat923=SavedEditChat923();
  bool savedEditBusy923=false;
  final history=<(String,bool)>[];
  ({String text,int duration,SubtitleStyle827 style,int rev,int tick,Object? epoch,CaptionDraft900 draft})? captionPending900;
  bool captionBusy900=false;
  NarrationDraft901? narrationPending901;
  int narrationSlot901=0;
  bool narrationBusy901=false;
  EditBatch902? batch902;
  Map<String,dynamic>? batchPreview902;
  bool batchBusy902=false,languageDraft903=false,preparingLanguage903=false;
  bool timelineChat924=false,permission925=false;
  int permissionEpoch925=0;
  bool get autoApply=>aiEditSettings941.autoApply;
  bool get allowAudio=>aiEditSettings941.allowAudio;
  bool get reviewBeforeAuto446=>aiEditSettings941.review;
  bool get refineAfterReview447=>aiEditSettings941.refine;
  bool get visualReview459=>aiEditSettings941.review&&aiEditSettings941.vision;
  @override void dispose(){discardStory926();instruction.dispose();super.dispose();}
  @override Widget build(BuildContext context){final s=DockServices.of(context),a=s.ai;if(a==null)return const SizedBox.shrink();return ListenableBuilder(listenable:Listenable.merge([a,s.jobs,s.speech,aiEditSettings941]),builder:(context,_){
    final nodes=selectedPlacements(s),n=nodes.length==1?nodes.single:null,asset=n==null?null:placementAsset(s,n),meta=asset?['legacy'];
    final supported=n!=null&&n['asset']!=null&&((n['transform_keys'] as List?)??[]).isEmpty&&(asset?['kind']=='image'||asset?['kind']=='video'&&meta is Map&&meta['avi_profile']==true||asset?['kind']=='vector'&&meta is Map&&meta['vector_profile']==true||asset?['kind']=='model3d'&&meta is Map&&meta['mesh_profile']==true);
    final videoSupported=nodes.isNotEmpty&&nodes.length<=8&&nodes.every((v)=>const ['video','audio'].contains(placementAsset(s,v)?['kind'])&&s.transfers.editable(v['id'] as String));
    final videoMode=videoSupported&&!RegExp(r'変形|拡大|縮小|不透明度|回転|transform|opacity|rotate',caseSensitive:false).hasMatch(instruction.text);
    bool sameTargets(DockServices current,List<String> ids){final selected=selectedPlacements(current);return selected.length==ids.length&&selected.every((v)=>ids.contains(v['id']));}
    final slideTarget=slideTarget561(s),scope567=deckTargets567(s,instruction.text),deckRequest=deckRequest561(s,instruction.text)&&(!videoMode||!videoSupported||RegExp(r'スライド|プレゼン|PowerPoint|PPTX|\bslides?\b|\bdeck\b',caseSensitive:false).hasMatch(instruction.text));
    final storyRequest926=nodes.isEmpty&&s.items('nodes').isEmpty&&blankStoryRequest926(instruction.text);
    final storyIntent926=avsLocalEditIntent(instruction.text);
    final storyCommand926=storyIntent926=='動画案を適用'||storyIntent926=='動画案を破棄';
    final readyStory926=storyboard926;
    final production925=videoSupported&&nodes.any((v)=>placementAsset(s,v)?['kind']=='video')&&isProductionRequest925(instruction.text);
    final clipAgent924=production925||videoSupported&&RegExp(r'クリップ|切り貼り|切り出|貼り付|並べ|レーン|配置|移動|コピー|カット|トリム|分割').hasMatch(instruction.text.replaceAll(RegExp(r'「[^」]*」'),' '));
    final lanes924=<Map<String,dynamic>>[for(final row in s.items('lanes'))if(row['id'] is String&&row['locked']!=true&&row['loop_enabled']!=true){'id':row['id'],'name':row['name']}];
    final enabled=s.writable&&!s.playing&&!a.busy&&(deckRequest?(scope567.every((v)=>s.transfers.editable(v['id'] as String))):(videoMode||clipAgent924)?videoSupported:supported&&s.transfers.editable(n['id'] as String)),p=a.proposal;
    final audioCatalog=allowAudio?agentAudioCatalog440(s.items('assets')):const <Map<String,dynamic>>[];
    final vp=a.videoPlan435;bool validPlan(DockServices current,VideoAgentPlan435 plan)=>current.ai==a&&identical(a.videoPlan435,plan)&&!a.busy&&current.writable&&!current.playing&&current.snapshot['revision']==plan.revision&&current.snapshot['tick']==plan.tick&&plan.targets.every(current.transfers.editable)&&sameTargets(current,plan.targets)&&((plan.command['steps'] as List).where((v)=>v['action']=='audio').every((v)=>allowAudio&&agentAudioCatalog440(current.items('assets')).any((a)=>a['id']==v['asset'])));
    void applyPlan(VideoAgentPlan435 plan){final current=DockServices.of(context);if(!validPlan(current,plan)){aiNotice(context,'選択・時間・編集履歴が変わりました');return;}try{final checked=current.transfers.previewVideoAgent437(plan.command);final count=(checked['changes'] as List).length;final result=current.execute(plan.command);a.clearVideo435();setState(()=>history.add(('編集を適用しました：${plan.summary}（変更・追加・削除 $count 件、revision ${result['revision']}）',false)));}catch(e){aiNotice(context,e);}}
    Future<bool> reviewPlan446(VideoAgentPlan435 plan)async{
      if(!context.mounted||!validPlan(DockServices.of(context),plan))return false;
      final epoch=a.generation,visual=visualReview459;
      void check(){if(!context.mounted)throw const ProductionCancelled();final now=DockServices.of(context);if(visualReview459!=visual||now.ai!=a||a.generation!=epoch||!identical(a.videoPlan435,plan)||!now.writable||now.playing||now.snapshot['revision']!=plan.revision||now.snapshot['tick']!=plan.tick||!sameTargets(now,plan.targets)||!plan.targets.every(now.transfers.editable))throw const ProductionCancelled();}
      await a.reviewVideo446(s.jobs,plan,(){check();return DockServices.of(context).transfers.reviewVideoAgent446(plan.command);},check,visual459:visual);
      if(!context.mounted)return false;if(!identical(a.reviewedPlan446,plan)){if(a.error.isNotEmpty)aiNotice(context,a.error);return false;}return visualReview459==visual&&a.reviewUsedVision459==visual&&validPlan(DockServices.of(context),plan);
    }
    Future<VideoAgentPlan435?> refinePlan447(VideoAgentPlan435 plan,List<Map<String,dynamic>> originalNodes,int rate,String goal,List<Map<String,dynamic>> catalog)async{
      if(!context.mounted||!validPlan(DockServices.of(context),plan)||!identical(a.reviewedPlan446,plan))return null;
      final epoch=a.generation,permission=allowAudio,visual=visualReview459;
      if(a.reviewUsedVision459!=visual)return null;
      void check(){if(!context.mounted)throw const ProductionCancelled();final now=DockServices.of(context);if(now.ai!=a||a.generation!=epoch||!identical(a.videoPlan435,plan)||!now.writable||now.playing||now.snapshot['revision']!=plan.revision||now.snapshot['tick']!=plan.tick||!sameTargets(now,plan.targets)||!plan.targets.every(now.transfers.editable)||!videoMode||!autoApply||!reviewBeforeAuto446||!refineAfterReview447||allowAudio!=permission||visualReview459!=visual)throw const ProductionCancelled();}
      await a.refineVideo447(s.jobs,plan,originalNodes,rate,goal,catalog,(candidate){check();return DockServices.of(context).transfers.previewVideoAgent437(candidate.command);},(candidate){check();return DockServices.of(context).transfers.reviewVideoAgent446(candidate.command);},check);
      if(!context.mounted)return null;final approved=a.approvedPlan447;
      if(approved==null||visualReview459!=visual||a.reviewUsedVision459!=visual||!autoApply||!reviewBeforeAuto446||!refineAfterReview447||!validPlan(DockServices.of(context),approved)){if(a.error.isNotEmpty)aiNotice(context,a.error);return null;}return approved;
    }
    VideoAgentPlan435? quick;
    Object? quickError;
    if(videoSupported&&!deckRequest){
      try{quick=quickVideoEdit899(instruction.text,nodes,s.snapshot['revision'] as int,s.snapshot['tick'] as int,(s.project['tick_rate'] as int?)??1000);}
      catch(e){quickError=e;}
    }
    final narrationRequest901=narrationInstruction901(instruction.text);
    final narrate901=narrationPending901;
    final cast901=s.speech?.cast??const <SpeechVoice?>[];
    final available901=[for(var i=0;i<cast901.length;i++)if(cast901[i]!=null)i];
    final slot901=available901.contains(narrationSlot901)?narrationSlot901:(available901.isEmpty?null:available901.first);
    final voice901=slot901==null?null:NarrationVoice901(slot901,cast901[slot901]!);
    final canStage901=s.applyNarration901!=null&&s.writable&&!s.playing&&!a.busy&&!captionBusy900&&!narrationBusy901&&s.speech?.generating!=true;
    final validNarration901=narrate901!=null&&canStage901&&voice901!=null&&narrate901.revision==s.snapshot['revision']&&
      narrate901.tick==s.snapshot['tick']&&narrate901.projectEpoch==s.raster?.controls.projectEpoch&&narrate901.folder==s.narrationFolder901;
    final requestBatch902=isBatchRequest902(instruction.text);
    final input903=instruction.text.replaceAll(RegExp(r'「[^」]*」'),' ');
    final requestLanguage903=!requestBatch902&&instruction.text.contains('「')&&
      RegExp(r'分割|切り分け|切って|トリム|カット').hasMatch(input903)&&
      RegExp(r'テロップ|字幕|画面|読み上げ|ナレーション|声で|と読|を読').hasMatch(input903);
    final pendingBatch902=batch902;
    final batchDraft900=s.caption900;
    final batchReady902=s.applyEditBatch902!=null&&s.writable&&!s.playing&&!a.busy&&!batchBusy902&&!preparingLanguage903&&!captionBusy900&&!narrationBusy901&&s.speech?.generating!=true;
    final batchValid902=pendingBatch902!=null&&batchReady902&&sameTargets(s,pendingBatch902.video.targets)&&
      pendingBatch902.video.targets.every(s.transfers.editable)&&pendingBatch902.video.revision==s.snapshot['revision']&&
      pendingBatch902.video.tick==s.snapshot['tick']&&pendingBatch902.epoch==s.raster?.controls.projectEpoch&&
      (pendingBatch902.speech==null||(voice901!=null&&s.narrationFolder901==pendingBatch902.folder));
    final batchRate902=(s.project['tick_rate'] as int?)??1000;
    final captionRequest900=captionInstruction900(instruction.text);
    final pending900=captionPending900;
    final cap900=s.caption900;
    final allowCaption900=s.writable&&!s.playing&&!a.busy&&!captionBusy900&&cap900!=null;
    final validCaption900=allowCaption900&&pending900!=null&&pending900.draft==cap900&&pending900.rev==s.snapshot['revision']&&pending900.tick==s.snapshot['tick']&&pending900.epoch==s.raster?.controls.projectEpoch;
    final applicable=enabled&&p!=null&&p.id==(n?['id'])&&p.revision==s.snapshot['revision']&&p.tick==s.snapshot['tick'];
    final localIntent923=avsLocalEditIntent(instruction.text);
    final permissionCommand925=timelinePermissionCommand925(localIntent923);

    final localCommand923=const {'クリップ編集案を適用','クリップ編集案を破棄','カット案を適用','カット案を破棄','テロップ案を適用','テロップ案を破棄',
      '読み上げ案を適用','読み上げ案を破棄','まとめて編集案を適用','まとめて編集案を破棄',
      '読み上げ原稿へ追記','このテロップの読み上げ案を作る','音声合成を中断'}.contains(localIntent923);
    final digestRequest923=DigestChat923.parse(instruction.text);
    final savedEditRequest923=digestRequest923==null?SavedEditRequest923.parse(instruction.text):null;
    final highlightRequest923=digestRequest923==null?HighlightChat923.parse(instruction.text):null;
    return MultiDigestCard920(chatBuilder923:(digestChat,digestPreview)=>
      TranscriptHighlightCard909(chatBuilder923:(highlightChat,highlightPreview)=>Column(children:[Expanded(child:ListView(padding:const EdgeInsets.all(8),children:[
      highlightPreview,
      digestPreview,
      if(pendingBatch902!=null)Card(child:Padding(padding:const EdgeInsets.all(8),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        if(languageDraft903)Text(avsMessage822(context,'gui.8db32415a40245eb')),
        Text(avsFormat822(context,'ai.batch.pending',{'count':pendingBatch902.count})),
        Text(avsMessage822(context,'gui.436c465e2ea4625a')+(nodes.length==1?(nodes.single['name']?.toString()??pendingBatch902.video.id):pendingBatch902.video.id)+' ／ '+pendingBatch902.video.summary),
        if(batchPreview902!=null)for(final row in (batchPreview902!['changes'] as List).whereType<Map>())_agentChange437(context,row,batchRate902),
        if(pendingBatch902.caption!=null)Text(avsMessage822(context,'gui.e64e0c34b9ac5d67')+pendingBatch902.caption!+' ／ '+pendingBatch902.style.label+' ／ '+
          (pendingBatch902.video.tick/batchRate902).toStringAsFixed(3)+avsMessage822(context,'gui.592fb0866c90c263')+(pendingBatch902.captionDuration/batchRate902).toStringAsFixed(3)+avsMessage822(context,'gui.3e611b04fe707e47')),
        if(pendingBatch902.speech!=null)...[
          Text(avsMessage822(context,'gui.744f1534bfa6fb86')+pendingBatch902.speech!+' ／ '+(pendingBatch902.video.tick/batchRate902).toStringAsFixed(3)+avsMessage822(context,'gui.005802e8d5237b15')+
            (pendingBatch902.folder==null?avsMessage822(context,'gui.01b63eb6e3556d37'):(s.items('nodes').where((v)=>v['id']==pendingBatch902.folder).firstOrNull?['name']?.toString()??avsMessage822(context,'gui.541308c0ed0efca8')))+'）'),
          if(voice901!=null)DropdownButton<int>(isExpanded:true,value:slot901,
            items:[for(final slot in available901)DropdownMenuItem(value:slot,child:Text(cast901[slot]!.provider+' / '+cast901[slot]!.name,overflow:TextOverflow.ellipsis))],
            onChanged:batchBusy902?null:(slot){if(slot!=null)setState(()=>narrationSlot901=slot);})
          else TextButton(onPressed:s.openDock==null?null:()=>s.openDock!('音声・会話'),child:Text(avsMessage822(context,'gui.6306c3d8ffeaacaf'))),
        ],
        if(batchBusy902)...[const LinearProgressIndicator(),if(pendingBatch902.speech!=null)TextButton(onPressed:()=>s.jobs.cancel(speechJob),child:Text(avsMessage822(context,'gui.46be114f8406591c')))],
        if(!batchValid902&&!batchBusy902) Text(avsMessage822(context,'gui.35f3af7e61b1cd08')),
         Text(avsMessage822(context,'gui.8293dc4a21abec6d')),
      ]))),
      if(narrate901!=null)Card(child:Padding(padding:const EdgeInsets.all(8),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(avsMessage822(context,'gui.5d7c9fedab2865b2')),
        SelectableText(narrate901.text),
        Text(avsMessage822(context,'gui.899d460662447c26')+(narrate901.tick/((s.project['tick_rate'] as int?)??1000)).toStringAsFixed(3)+avsMessage822(context,'gui.fb76b640b72cd99f')+
          (narrate901.folder==null?avsMessage822(context,'gui.15dce105e2d30e7f'):(s.items('nodes').where((v)=>v['id']==narrate901.folder).firstOrNull?['name']?.toString()??avsMessage822(context,'gui.541308c0ed0efca8')))),
        if(voice901!=null) DropdownButton<int>(isExpanded:true,value:slot901,
          items:[for(final slot in available901)DropdownMenuItem(value:slot,child:Text(cast901[slot]!.provider+' / '+cast901[slot]!.name,overflow:TextOverflow.ellipsis))],
          onChanged:narrationBusy901?null:(slot){if(slot!=null)setState(()=>narrationSlot901=slot);})
        else TextButton(onPressed:s.openDock==null?null:()=>s.openDock!('音声・会話'),child:Text(avsMessage822(context,'gui.6306c3d8ffeaacaf'))),
        if(!narrationBusy901&&(narrate901.tick!=s.snapshot['tick']||narrate901.revision!=s.snapshot['revision']||
          narrate901.folder!=s.narrationFolder901||narrate901.projectEpoch!=s.raster?.controls.projectEpoch))
           Text(avsMessage822(context,'gui.46af727e343df63e')),
        if(narrationBusy901)...[const LinearProgressIndicator(),TextButton(onPressed:()=>s.jobs.cancel(speechJob),child:Text(avsMessage822(context,'gui.46be114f8406591c')))],
         Text(avsMessage822(context,'gui.b5c1e36cfe9a5773')),
      ]))),
      if(pending900!=null)Card(child:Padding(padding:const EdgeInsets.all(8),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(avsMessage822(context,'gui.aa6c93345f677f36')),
        Text(pending900.text),
        Text(avsMessage822(context,'gui.4fbe51574e390778')+(pending900.tick/((s.project['tick_rate'] as int?)??1000)).toStringAsFixed(3)+avsMessage822(context,'gui.fb76b640b72cd99f')+(pending900.duration/((s.project['tick_rate'] as int?)??1000)).toStringAsFixed(3)+avsMessage822(context,'gui.fb76b640b72cd99f')+pending900.style.label),
        if(!validCaption900&&!captionBusy900) Text(avsMessage822(context,'gui.6a272a8294f87e29')),
         Text(avsMessage822(context,'gui.f94cada68f30c141')),
      ]))),
      if(deckRequest&&deckNarrationRequested567(instruction.text))... [Text(avsFormat822(context,'format.9dbe3d74740524eb',{'v1': (s.speech?.cast.whereType<SpeechVoice>().map((v)=>v.name).join(" / ")??avsMessage822(context,'gui.ad7e1d8deb50265b')).toString()})),TextButton(onPressed:s.openDock==null?null:()=>s.openDock!('音声・会話'),child: Text(avsMessage822(context,'gui.e915347a568093a5')))],
      for(final message in history)_editBubble(context,message.$1,message.$2),
      if(a.busy)const LinearProgressIndicator(),
      if(storyBusy926)const LinearProgressIndicator(),
      if(readyStory926!=null)Card(child:Padding(padding:const EdgeInsets.all(8),child:Column(
        crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(avsFormat822(context,'ai.story.pending',{'name':readyStory926.prepared.draft['name']})),
          for(final (i,row) in (readyStory926.prepared.draft['scenes'] as List<Map<String,dynamic>>).indexed)...[
            Image.memory(readyStory926.prepared.frames[i],height:94,fit:BoxFit.contain),
            Text(avsFormat822(context,'ai.story.cardDuration',{'index':i+1,'title':row['title'],'seconds':row['seconds']})),
          ],
          Text(readyStory926.prepared.audio==null?avsMessage822(context,'gui.349e6a5d3078b3f1'):avsMessage822(context,'gui.3d127fb129b90ef1')),
          Text(readyStory926.visual==null?avsMessage822(context,'gui.48dfbca47454e20f'):avsFormat822(context,'format.794b8e0ca8782192',{'v1': (readyStory926.visual).toString()})),
           Text(avsMessage822(context,'gui.0d16c7086158f2b3')),
        ]))),
      if(vp!=null)...[ Text(avsMessage822(context,'gui.2b707fd3ad45e13d')),if(a.quickVideo899)Text(avsMessage822(context,'gui.002bd0225d6e4342')),if(a.quickVideo899&&nodes.length==1)Text(avsMessage822(context,'gui.d762362fc42c4490')+(nodes.single['name']?.toString()??vp.targets.single)),Text(vp.summary),if(a.videoPreview437!=null)...[Text(avsFormat822(context,'ai.video.validationPassed',{'attempt':a.videoAttempts437})),for(final row in (a.videoPreview437!['changes'] as List).whereType<Map>())_agentChange437(context,row,(s.project['tick_rate'] as int?)??1000)],FilledButton.tonalIcon(onPressed:validPlan(s,vp)&&llamaAvailable?()=>reviewPlan446(vp):null,icon:const Icon(Icons.fact_check_outlined),label:Text(avsMessage822(context,'gui.2ab4eeeaa8109f07'))),if(a.reviewDecision447!=null)Text(a.reviewDecision447!),if(identical(a.reviewedPlan446,vp))...[_reviewResult446(context,a.reviewFrames446,a.reviewComment446??'',stale:!validPlan(s,vp),vision:a.reviewVision459)],if(a.quickVideo899) Text(avsMessage822(context,'gui.de610a0931b157ca'))else if(!timelineChat924)...[
        FilledButton(onPressed:validPlan(s,vp)?()=>applyPlan(vp):null,child:Text(avsMessage822(context,'gui.544d27d1e92e9251'))),
        TextButton(onPressed:a.busy?null:a.clearVideo435,child:Text(avsMessage822(context,'gui.d7bcb9c4533bd1db')))]],
      if(p!=null)...[const Divider(),
        if(!applicable)Text(avsMessage822(context,'gui.467250191ccc8cfb')),
        FilledButton(onPressed:applicable?()async{final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(avsMessage822(context,'gui.81306243925ea985')),content:Text(avsMessage822(context,'gui.e86edbf2618b3ff1')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(avsMessage822(context,'gui.26f3161d96c7ddfc')))]));if(!context.mounted||ok!=true)return;final current=DockServices.of(context);if(!identical(a.proposal,p)||a.busy||!current.writable||current.playing){aiNotice(context,'編集状態が変わりました');return;}try{current.execute(p.command);a.clearProposal();}catch(e){aiNotice(context,e);}}:null,child:Text(avsMessage822(context,'gui.1aa1ba18eb401911'))),TextButton(onPressed:a.busy?null:a.clearProposal,child:Text(avsMessage822(context,'gui.e132495dfe6a4b81')))],
      if(s.jobs.get(editJob)?.active==true)TextButton.icon(onPressed:()=>s.jobs.cancel(editJob),icon:const Icon(Icons.stop_circle_outlined),label:Text(avsMessage822(context,'gui.9d00198bd8f6f216'))),
    ])),Padding(padding:const EdgeInsets.all(8),child:Row(crossAxisAlignment:CrossAxisAlignment.end,children:[Expanded(child:TextField(controller:instruction,enabled:(!a.busy||permission925)&&(!storyBusy926||permission925)&&!highlightChat.chatHighlightBusy923&&!savedEditBusy923&&!digestChat.chatWorking923,onChanged:(_)=>setState((){}),maxLength:2000,minLines:1,maxLines:5,decoration:InputDecoration(hintText:avsMessage822(context,'gui.a2404032dd8cfffb'),filled:true,fillColor:Theme.of(context).colorScheme.surfaceContainerHigh,border:OutlineInputBorder(borderRadius:BorderRadius.circular(24),borderSide:BorderSide.none),counterText:''))),IconButton.filled(tooltip:avsMessage822(context,'gui.5ca1a42055c26820'),onPressed:!highlightChat.chatHighlightBusy923&&!savedEditBusy923&&!digestChat.chatWorking923&&!batchBusy902&&!preparingLanguage903&&!captionBusy900&&!narrationBusy901&&
        (permissionCommand925!=null?(permissionCommand925==false||!a.busy&&!storyBusy926):storyCommand926||storyRequest926?(!storyBusy926&&!a.busy&&!s.playing&&s.writable):localCommand923?(!a.busy):digestRequest923!=null||savedEditRequest923!=null||highlightRequest923!=null?!a.busy:requestLanguage903?(batchReady902&&a.batchLlamaAvailable903&&instruction.text.trim().isNotEmpty):requestBatch902?batchReady902:narrationRequest901!=null?canStage901:((captionRequest900!=null&&allowCaption900)||(s.writable&&!s.playing&&!a.busy&&(quick!=null||quickError!=null))||(enabled&&llamaAvailable)))?()async{
        if(permissionCommand925!=null){
          setState((){permission925=permissionCommand925;permissionEpoch925++;instruction.clear();
            history.add((permission925?'全て許可モードをONにしました。対応するタイムライン編集は検証後に自動適用します。公開・書き出し・削除は対象外です。':
              '全て許可モードをOFFにしました。適用には確認が必要です。',false));});
          return;
        }
        if(storyCommand926){
          try{
            instruction.clear();
            if(storyIntent926=='動画案を破棄')setState(discardStory926);else applyStory926(context);
          }catch(e){if(mounted)setState(()=>history.add(('動画案を適用しませんでした：$e',false)));}
          return;
        }
        if(storyRequest926){
          final rev=s.snapshot['revision'] as int,tick=s.snapshot['tick'] as int,scope=s.raster?.controls.projectEpoch;
          final permissionAtStart=permission925,authority=permissionEpoch925;
          final music=!RegExp(r'無音|BGMなし|音楽なし|音声なし|silent',caseSensitive:false).hasMatch(storyIntent926);
          PreparedStoryboard926? prepared;
          void check(){
            if(!context.mounted||DockServices.of(context).ai!=a||!storyScope926(DockServices.of(context),rev,tick,scope)){
              throw const ProductionCancelled();
            }
          }
          setState((){discardStory926();storyBusy926=true;instruction.clear();history.add((storyIntent926,true));});
          try{
            check();
            if(!llamaAvailable)throw StateError('この環境ではテキストLLMを利用できません。');
            if(!await llamaModelPresent()){
              if(!context.mounted||!await setupLlamaModel(context))return;
            }
            check();
            await a.planStoryboard926(s.jobs,storyIntent926,(draft,jobCheck)async{
              prepared=await prepareStoryboard926(draft,music,(){check();jobCheck();});
            });
            check();
            final result=prepared;
            if(result==null)throw StateError(a.error.isEmpty?'構成を生成できませんでした。':a.error);
            var hasVision=false;
            try{hasVision=await visionPairName457()!=null;}catch(_){}
            check();
            final lastUs=(result.draft['scenes'] as List<Map<String,dynamic>>).take(result.frames.length-1)
              .fold<int>(0,(t,r)=>t+(r['seconds'] as int)*1000000);
            final visual=hasVision?await a.inspectStoryboard926(s.jobs,result.frames,lastUs):null;
            check();
            setState((){
              storyboard926=(prepared:result,revision:rev,tick:tick,project:scope,visual:visual);prepared=null;
              history.add((visual==null?'生成した場面画像の明暗・寸法を確認しました。視覚LLMは未使用です。':'視覚LLMに生成映像の先頭と末尾のフレームを渡しました。',false));
            });
            if(permissionAtStart&&permission925&&authority==permissionEpoch925)applyStory926(context);
          }on ProductionCancelled{
            if(mounted)setState(()=>history.add(('プロジェクトまたは処理が変わったため、適用しませんでした。',false)));
          }catch(e){
            if(mounted)setState(()=>history.add(('動画を作成しませんでした：$e',false)));
          }finally{
            final unused=prepared;if(unused!=null)await unused.discard().catchError((Object _){});
            if(mounted)setState(()=>storyBusy926=false);
          }
          return;
        }
        if(localCommand923){
          setState((){history.add((instruction.text.trim(),true));if(history.length>30)history.removeAt(0);instruction.clear();});
          void reply(String text){if(mounted)setState(()=>history.add((text,false)));}
          try{
            switch(localIntent923){
              case 'クリップ編集案を適用':
                if(vp==null||!validPlan(s,vp))throw StateError('有効なクリップ編集案がありません。');
                applyPlan(vp);
              case 'クリップ編集案を破棄':
                a.clearVideo435();reply(avsMessage822(context,'ai.reply.ff134b7acc'));
              case 'カット案を適用':
                if(vp==null||!a.quickVideo899||!validPlan(s,vp))throw StateError('現在の対象と位置に合うカット案がありません。');
                applyPlan(vp);
              case 'カット案を破棄':
                if(a.quickVideo899)a.clearVideo435();
                reply(avsMessage822(context,'ai.reply.e12bee8e82'));
              case 'テロップ案を適用':
                if(!validCaption900)throw StateError('現在の位置に合うテロップ案がありません。');
                setState(()=>captionBusy900=true);
                try{await createCaption900(context,pending900.text,pending900.duration,pending900.style);
                  if(mounted)setState(()=>captionPending900=null);
                  reply(avsMessage822(context,'ai.reply.2353a0a1d7'));
                }finally{if(mounted)setState(()=>captionBusy900=false);}
              case 'テロップ案を破棄':
                setState(()=>captionPending900=null);reply(avsMessage822(context,'ai.reply.3c8b266060'));
              case '読み上げ原稿へ追記':
                if(!validCaption900||s.speech==null||s.openDock==null)throw StateError('追加できるテロップ案がありません。');
                if(!s.speech!.addTurn(0,text:pending900.text))throw StateError('読み上げ原稿に追加できません。');
                s.openDock!('音声・会話');reply(avsMessage822(context,'ai.reply.5c1511b26e'));
              case 'このテロップの読み上げ案を作る':
                if(!validCaption900||!canStage901)throw StateError('有効なテロップ案がありません。');
                setState(()=>narrationPending901=NarrationDraft901(pending900.text,pending900.rev,pending900.tick,s.narrationFolder901,pending900.epoch));
              case '読み上げ案を適用':
                if(!validNarration901)throw StateError('現在の配置と話者に合う読み上げ案がありません。');
                setState(()=>narrationBusy901=true);
                try{await s.applyNarration901!(narrate901,voice901);
                  if(mounted)setState(()=>narrationPending901=null);
                  reply(avsMessage822(context,'ai.reply.9716961317'));
                }finally{if(mounted)setState(()=>narrationBusy901=false);}
              case '読み上げ案を破棄':
                setState(()=>narrationPending901=null);reply(avsMessage822(context,'ai.reply.ae04087cb5'));
              case 'まとめて編集案を適用':
                if(!batchValid902)throw StateError('現在の素材・位置・話者に合うまとめて編集案がありません。');
                setState(()=>batchBusy902=true);
                try{await s.applyEditBatch902!(pendingBatch902,voice901);
                  if(mounted)setState((){batch902=null;batchPreview902=null;});
                  reply(avsMessage822(context,'ai.reply.6518954aff'));
                }finally{if(mounted)setState(()=>batchBusy902=false);}
              case 'まとめて編集案を破棄':
                setState((){batch902=null;batchPreview902=null;});reply(avsMessage822(context,'ai.reply.ea998eaa19'));
              case '音声合成を中断':
                s.jobs.cancel(speechJob);
            }
          }on ProductionCancelled{reply(avsMessage822(context,'ai.reply.3d31f33258'));}
          catch(e){reply(avsFormat822(context,'ai.reply.applyError',{'detail':avsDiagnostic822(context,e.toString())}));}
          return;
        }
        if(digestRequest923!=null){
          final sent=instruction.text;
          setState((){history.add((sent,true));if(history.length>30)history.removeAt(0);instruction.clear();});
          await digestChat.sendChat923(digestRequest923);
          return;
        }
        if(highlightRequest923!=null){
          final sent=instruction.text;
          setState((){history.add((sent,true));if(history.length>30)history.removeAt(0);instruction.clear();});
          await highlightChat.sendHighlight923(highlightRequest923);
          return;
        }
        if(savedEditRequest923!=null){
          final sent=instruction.text;
          setState((){savedEditBusy923=true;history.add((sent,true));if(history.length>30)history.removeAt(0);instruction.clear();});
          try{
            final reply=await savedEditChat923.send(context,savedEditRequest923);
            if(mounted)setState(()=>history.add((reply,false)));
          }catch(e){
            if(mounted)setState(()=>history.add(('変更していません：$e',false)));
          }finally{if(mounted)setState(()=>savedEditBusy923=false);}
          return;
        }
        if(requestLanguage903){
          final currentText=instruction.text,epoch=a.generation,projectEpoch=s.raster?.controls.projectEpoch,scope=s.narrationFolder901;
          final revision=s.snapshot['revision'] as int,tick=s.snapshot['tick'] as int;
          final style=batchDraft900?.style,seconds=batchDraft900?.seconds;
          setState((){batch902=null;batchPreview902=null;languageDraft903=false;preparingLanguage903=true;});
          try{
            authorizeBatch903(currentText);
            if(!videoSupported||nodes.length!=1||style==null||seconds==null)throw StateError('編集できる動画を1つ選んでください');
            void check({bool allowBusy=false}){
              if(!context.mounted)throw const ProductionCancelled();
              final now=DockServices.of(context);
              if(instruction.text!=currentText||now.ai!=a||a.generation!=epoch||
                 (!allowBusy&&a.busy)||now.raster?.controls.projectEpoch!=projectEpoch||now.narrationFolder901!=scope||
                 now.snapshot['revision']!=revision||now.snapshot['tick']!=tick||!now.writable||now.playing||
                 now.caption900?.style!=style||now.caption900?.seconds!=seconds||
                 !sameTargets(now,[nodes.single['id'] as String])||!now.transfers.editable(nodes.single['id'] as String)){
                throw const ProductionCancelled();
              }
            }
            if(!await a.batchModelPresent903()){check();if(!await setupLlamaModel(context))return;}
            check();
            await a.planBatchLanguage903(s.jobs,currentText,nodes,revision,tick,batchRate902,style,seconds,scope,projectEpoch,(draft){
              check(allowBusy:true);
              final checked=DockServices.of(context).transfers.previewVideoAgent437(draft.video.command);
              check(allowBusy:true);
              setState((){batch902=draft;batchPreview902=checked;languageDraft903=true;instruction.clear();});
            });
            if(context.mounted&&batch902==null&&a.error.isNotEmpty)aiNotice(context,a.error);
          }on ProductionCancelled{if(context.mounted)aiNotice(context,'対象や配置が変わったため案を破棄しました');}
          catch(e){if(context.mounted)aiNotice(context,e);}
          finally{if(mounted)setState(()=>preparingLanguage903=false);}
          return;
        }
        if(requestBatch902){
          setState((){batch902=null;batchPreview902=null;});
          try{
            if(!videoSupported||nodes.length!=1||batchDraft900==null)throw StateError('編集できる動画を1つ選択してください');
            final current=parseEditBatch902(instruction.text,nodes,s.snapshot['revision'] as int,s.snapshot['tick'] as int,batchRate902,
              style:batchDraft900.style,captionSeconds:batchDraft900.seconds,folder:s.narrationFolder901,epoch:s.raster?.controls.projectEpoch);
            final checked=s.transfers.previewVideoAgent437(current.video.command);
            setState((){batch902=current;batchPreview902=checked;languageDraft903=false;instruction.clear();});
          }catch(e){aiNotice(context,e);}
          return;
        }
        if(narrationRequest901!=null){
          setState((){
            narrationPending901=NarrationDraft901(narrationRequest901,s.snapshot['revision'] as int,s.snapshot['tick'] as int,
              s.narrationFolder901,s.raster?.controls.projectEpoch);
            history.add((instruction.text,true));if(history.length>30)history.removeAt(0);
            instruction.clear();
          });
          return;
        }
        if(captionRequest900!=null&&allowCaption900){
          final rate=(s.project['tick_rate'] as int?)??1000;
          setState((){
            captionPending900=(text:captionRequest900,duration:(cap900.seconds*rate).round(),style:cap900.style,rev:s.snapshot['revision'] as int,tick:s.snapshot['tick'] as int,epoch:s.raster?.controls.projectEpoch,draft:cap900);
            history.add((instruction.text,true));if(history.length>30)history.removeAt(0);
            instruction.clear();
          });
          return;
        }
        final epoch=a.generation,revision=s.snapshot['revision'] as int,tick=s.snapshot['tick'] as int,id=n?['id'] as String?,requested=instruction.text,authority925=permissionEpoch925,auto925=permission925&&clipAgent924,originalMode=videoMode,mode=videoMode||clipAgent924,automatic=autoApply&&!clipAgent924,audioPermission=allowAudio,reviewFirst=reviewBeforeAuto446,refineFirst=refineAfterReview447,visualFirst=visualReview459;final ids=nodes.map((v)=>v['id'] as String).toList();final projectEpoch=s.raster?.controls.projectEpoch;final selectionKey=(s.snapshot['selection'] as List?)?.join('|');
        if(quickError!=null){aiNotice(context,quickError);return;}
        final direct=quick;
        if(direct!=null){
          try{
            final preview=s.transfers.previewVideoAgent437(direct.command);
            a.stageQuickVideo899(direct,preview);
            setState((){history.add((requested,true));if(history.length>30)history.removeAt(0);instruction.clear();});
            if(permission925&&authority925==permissionEpoch925&&safeAutonomousTimeline925(direct,false))applyPlan(direct);
          }catch(e){aiNotice(context,e);}
          return;
        }
        if(!await llamaModelPresent()){if(!context.mounted||!await setupLlamaModel(context))return;}
        if(deckRequest&&deckCaptionsRequested568(requested)&&!await whisperModelPresent()){if(!context.mounted||!await setupWhisperModel(context))return;}
        if(!context.mounted)return;final latest=DockServices.of(context);if(latest.ai!=a||a.generation!=epoch||latest.raster?.controls.projectEpoch!=projectEpoch||(latest.snapshot['selection'] as List?)?.join('|')!=selectionKey||latest.snapshot['revision']!=revision||latest.snapshot['tick']!=tick||!latest.writable||latest.playing||a.busy||(!deckRequest&&(!ids.every(latest.transfers.editable)||!sameTargets(latest,ids)))||instruction.text!=requested||videoMode!=originalMode||(!clipAgent924&&autoApply!=automatic)||allowAudio!=audioPermission||reviewBeforeAuto446!=reviewFirst||refineAfterReview447!=refineFirst||visualReview459!=visualFirst)return;
        if(requested.trim().isEmpty)return;setState((){history.add((requested,true));if(history.length>30)history.removeAt(0);instruction.clear();});
        if(deckRequest){try{final scope=deckTargets567(latest,requested),material=deckContext567(latest,scope,requested),speech=latest.speech;final voiceSignature=speech?.cast.map((v)=>v==null?'': '${v.key}:${v.name}').join('|');String? message;await a.editDeck561(latest.jobs,requested,material,'$deckPrompt561\n$deckExtraPrompt567\n$deckExtraPrompt568\n$deckExtraPrompt572',(raw,check)async{
          final plan=parseDeckPlan561(raw),explicitCreate=RegExp(r'新規|新しい|別の|\bnew\b|(?:スライド|プレゼン)[^。！？\n]{0,20}(?:作成|作って|作り)|create\s+(?:a\s+)?(?:deck|slides?)',caseSensitive:false).hasMatch(requested),allowNarration=deckNarrationRequested567(requested);
          DockServices current(){if(!mounted)throw const ProductionCancelled();return DockServices.of(context);}
          Future<String> apply([LocalSpeechClient? client,ProductionReporter? report])=>applyDeckPlan561(plan,latest,slideTarget,current,check,allowCreate:explicitCreate||scope.isEmpty&&((latest.snapshot['selection'] as List?)??[]).isEmpty,scope567:scope,narrationClient567:client,allowNarration567:allowNarration,report567:report?.report,instruction568:requested,registerCancel568:a.setDeckCancel567);
          if(deckPlanHasNarration567(plan)){if(!allowNarration||speech==null||speech.cast.every((v)=>v==null)||speech.cast.map((v)=>v==null?'':'${v.key}:${v.name}').join('|')!=voiceSignature)throw StateError('ナレーションは音声・会話ドックで話者を選択してから指示してください');message=await speech.withDeckSpeech567(latest.jobs,(client,report)=>apply(client,report),a.setDeckCancel567);}else{message=await apply();}
        });if(mounted)setState(()=>history.add((message??(a.error.isNotEmpty?a.error:'処理が中断されました'),false)));}catch(e){if(mounted)setState(()=>history.add((e.toString(),false)));}return;}
        if(mode){
          String? ref925,audio925;
          final productionNodes=<Map<String,dynamic>>[for(final row in nodes){...row,'kind925':placementAsset(latest,row)?['kind']}];
          if(production925){
            try{ref925=productionUrl925(requested);audio925=productionSoundtrack925(requested,productionNodes);}
            catch(e){if(mounted)setState(()=>history.add((e.toString(),false)));return;}
          }
          setState(()=>timelineChat924=clipAgent924);
          await a.planVideo435(latest.jobs,productionNodes,revision,tick,(latest.project['tick_rate'] as int?)??1000,requested,audioCatalog:audioCatalog,production925:production925,reference925:ref925,soundtrack925:audio925,outputStart925:production925?productionAppendTick925(latest.items('nodes')):0,editLanes924:clipAgent924?lanes924:const [],materials:[for(final v in nodes)if(placementAsset(latest,v)!=null){'id':v['id'],'material':videoMaterialContext438(placementAsset(latest,v)!,v,(latest.project['tick_rate'] as int?)??1000)}],preview:(plan){if(!context.mounted)throw const ProductionCancelled();final now=DockServices.of(context);if(now.ai!=a||a.generation!=epoch||now.snapshot['revision']!=revision||now.snapshot['tick']!=tick||!now.writable||now.playing||!sameTargets(now,ids)||!ids.every(now.transfers.editable))throw const ProductionCancelled();return now.transfers.previewVideoAgent437(plan.command);});if(mounted){final plan=a.videoPlan435;if(plan!=null){setState(()=>history.add((plan.summary,false)));
          if(auto925&&permission925&&authority925==permissionEpoch925){
            final now=DockServices.of(context);
            if(now.raster?.controls.projectEpoch==projectEpoch&&safeAutonomousTimeline925(plan,production925)){
              applyPlan(plan);return;
            }
            setState(()=>history.add(('自動適用の対象外です。差分を確認してください。',false)));
          }
          if(automatic&&(!visualFirst||reviewFirst)){if(!reviewFirst||await reviewPlan446(plan)){if(mounted&&videoMode==mode&&autoApply&&allowAudio==audioPermission&&reviewBeforeAuto446==reviewFirst&&refineAfterReview447==refineFirst&&visualReview459==visualFirst){if(reviewFirst&&a.reviewComment446!=null)setState(()=>history.add((a.reviewComment446!,false)));final approved=reviewFirst&&refineFirst?await refinePlan447(plan,nodes,(latest.project['tick_rate'] as int?)??1000,requested,audioCatalog):plan;if(mounted&&approved!=null&&visualReview459==visualFirst){if(a.reviewDecision447!=null)setState(()=>history.add((a.reviewDecision447!,false)));applyPlan(approved);}}}}}else if(a.error.isNotEmpty){setState(()=>history.add((a.error,false)));}}return;}
        await a.propose(latest.jobs,id!,revision,tick,Map<String,dynamic>.of(n!['transform'] as Map<String,dynamic>),requested,material:asset==null?null:materialContext(asset));
        if(mounted){final result=a.proposal;if(result!=null&&result.id==id&&result.revision==revision){setState(()=>history.add((result.patch.entries.map((e)=>'${e.key}: ${result.base[e.key]} → ${e.value}').join('\n'),false)));}else if(a.error.isNotEmpty){setState(()=>history.add((a.error,false)));}}
      }:null,icon:const Icon(Icons.send_rounded))]))])));
  });}
}
Widget _editBubble(BuildContext context,String message,bool user){final c=Theme.of(context).colorScheme;return Align(alignment:user?Alignment.centerRight:Alignment.centerLeft,child:Card(color:user?c.primaryContainer:c.surfaceContainerHigh,child:Padding(padding:const EdgeInsets.all(12),child:SelectableText(message,style:TextStyle(color:user?c.onPrimaryContainer:c.onSurface)))));}

Widget _agentChange437(BuildContext context,Map row,int rate){
 final before=row['before'] as Map?,after=row['after'] as Map?;
 final ui=AvsUi822.of(context);
 String time(Map? value,String k)=>value==null?'—':ui.message('ai.preview.seconds',{'value':((value[k] as num)/rate).toStringAsFixed(3)});
 String pair(String id,Object? first,Object? second)=>ui.message(id,{'before':first,'after':second});
 final none=ui.message('ai.preview.none'),defaultValue=ui.message('ai.preview.default');
 return Card(child:ListTile(title:Text((after??before)?['name']?.toString()??ui.message('ai.preview.media')),subtitle:Text([
   pair('ai.preview.changeStart',time(before,'start'),time(after,'start')),
   pair('ai.preview.changeDuration',time(before,'duration'),time(after,'duration')),
   pair('ai.preview.changeSourceIn',time(before,'source_in'),time(after,'source_in')),
   pair('ai.preview.changeTrack',before?['lane_name']??before?['lane']??none,after?['lane_name']??after?['lane']??none),
   pair('ai.preview.changeTiming',before?['media']??defaultValue,after?['media']??defaultValue),
   pair('ai.preview.changeTransform',before?['transform']??'—',after?['transform']??'—'),
   pair('ai.preview.changeKeys',_agentKeys441(ui,before,rate),_agentKeys441(ui,after,rate)),
   pair('ai.preview.changeVisible',before?['visible']??'—',after?['visible']??'—'),
   pair('ai.preview.changeGain',before?['lane_gain']??'—',after?['lane_gain']??'—'),
 ].join('\n'))));
}

String _agentKeys441(AvsUi822 ui,Map? node,int rate){
 final raw=node?['transform_keys'];if(raw is! List||raw.isEmpty)return ui.message('ai.preview.none');
 final rows=raw.whereType<Map>().take(8).map((k){
  final t=k['tick'],channels=k['channels'],transform=k['transform'];
  final active=channels is List?channels:const ['x','y','scale_x','scale_y','rotation','opacity'];
  final values=active.map((c){
   final v=transform is Map?(transform[c]??(c=='scale_x'||c=='scale_y'?transform['scale']:null)):null;
   return '$c='+(v is num?v.toStringAsFixed(3):'?');
  }).join('/');
  final ease=(k['ease_out'] as List?)??const [];
  return ui.message('ai.preview.seconds',{'value':t is num?(t/rate).toStringAsFixed(3):'?'})+' '+values+(ease.isEmpty?'':' '+ease.toString());
 }).join(ui.message('ai.preview.keySep'));
 return ui.message('ai.preview.keyTiming',{'rows':rows,'total':raw.length>8?ui.message('ai.preview.keyTotal',{'count':raw.length}):''});
}

Widget _reviewResult446(BuildContext context,List<ReviewPair446> pairs,String comment,{required bool stale,List<Map<String,dynamic>> vision=const []}){
 final ui=AvsUi822.of(context);
 String pct(Object? v)=>v==null?'—':'$v%';
 Widget frame(String label,ReviewFrame446 f)=>Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   Text(label),
   AspectRatio(aspectRatio:16/9,child:ColoredBox(color:Colors.black,child:f.png==null?
     Center(child:Text(ui.message('ai.review.blank'),style:const TextStyle(color:Colors.white))):
     Image.memory(f.png!,fit:BoxFit.contain))),
   Text(ui.message('ai.review.metrics',{'layers':f.metrics['layers'],'dark':pct(f.metrics['dark_pct']),'bright':pct(f.metrics['bright_pct'])}),style:const TextStyle(fontSize:11)),
 ]));
 final before=ui.message('ai.review.before'),after=ui.message('ai.review.after');
 return Card(child:Padding(padding:const EdgeInsets.all(8),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   Text(ui.message(stale?'ai.review.stale':'ai.review.heading')),
   Text(ui.message(vision.isEmpty?'ai.review.samples':'ai.review.visionSamples')),
   if(vision.isNotEmpty)ExpansionTile(title:Text(ui.message('ai.review.visionEvidence')),children:[
     for(final v in vision)ListTile(
       title:Text(ui.message('ai.review.frameTime',{'seconds':v['seconds'],'side':v['side']=='before'?before:after})),
       subtitle:Text(ui.message('ai.review.inference',{'comment':v['text'],'backend':v['backend460']??'cpu','projection':v['backend460']=='metal'?'Metal':'CPU'})),
     ),
   ]),
   SelectableText(comment),
   for(final p in pairs)...[
    const Divider(),Text(ui.message('ai.review.timelineTime',{'seconds':p.seconds.toStringAsFixed(3)})),
    Row(crossAxisAlignment:CrossAxisAlignment.start,children:[frame(before,p.before),const SizedBox(width:4),frame(after,p.after)]),
   ],
 ])));
}

