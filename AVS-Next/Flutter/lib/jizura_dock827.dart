import 'avs_language822.dart';
import 'jizura_lyrics839.dart';
import 'package:flutter/services.dart';
import 'jizura_live835.dart';
import 'jizura_mv833.dart';
import 'dock_transfer.dart';
import 'dart:convert';
import 'package:file_selector/file_selector.dart';
import 'jizura_manual831.dart';
import 'package:flutter/material.dart';
import 'core.dart';
import 'dock_services.dart';
import 'environment_whisper.dart';
import 'generation_analysis.dart';
import 'media_analysis_metadata555.dart';
import 'jizura_preview829.dart';
export 'jizura_preview829.dart' show jizuraCue827;
import 'whisper_language797.dart';

Widget buildJizura827(String _) => const JizuraDock827();
String jizuraClock827(int tick,int rate){
  final ms=tick*1000~/rate;
  String n(int v,int width)=>v.toString().padLeft(width,'0');
  return [n(ms~/60000,2),n(ms~/1000%60,2)].join(':')+'.'+n(ms%1000,3);
}
class JizuraDock827 extends StatefulWidget{
 const JizuraDock827({super.key});
 @override State<JizuraDock827> createState()=>_JizuraDock827State();
}
class _JizuraDock827State extends State<JizuraDock827>{
 String notice='',lang='auto';
 bool details=true,syntax839=false;
 String scope839='sel';
 Future<void> chooseLayout839(JizuraMvState833 mv,int line,int cut,Map o)async{
  final catalog=jsonDecode(await rootBundle.loadString('assets/jizura/catalog837.json')) as Map;
  if(!mounted)return;
  final options=(catalog['layouts'] as List? ?? []).cast<Map>();
  final choice=await showDialog<String>(context:context,builder:(context)=>AlertDialog(
   title: Text(avsMessage822(context,'gui.dfe62a653b2e85b2')),content:SizedBox(width:400,child:ListView(shrinkWrap:true,children:[
    ListTile(title: Text(avsMessage822(context,'gui.9957a2dbbd88073a')),onTap:()=>Navigator.pop(context,'')),
    for(final it in options)ListTile(title:Text(it['name'] as String),onTap:()=>Navigator.pop(context,it['id'] as String)),
   ]))));
  if(choice==null||!mounted)return;
  final layouts={...(o['cutLayouts'] as Map? ?? {})};
  if(choice.isEmpty){layouts.remove('$cut');}else{layouts['$cut']=choice;}
  mv.editLine839(line,{'cutLayouts':layouts});
 }

 final selected839=<int>{};
 JizuraMvState833? _boundMv;
 late final ValueChanged<DockTransferReference> _receiver=_offer833;
 final _localDraft=JizuraDraft829();
 JizuraDraft829 get _draft=>DockServices.of(context).jizuraDraft829??_localDraft;
 @override void didChangeDependencies(){
  super.didChangeDependencies();
  final mv=DockServices.of(context).jizuraDraft829?.mv;
  if(identical(_boundMv,mv))return;
  if(_boundMv?.acceptDrag==_receiver)_boundMv?.acceptDrag=null;
  _boundMv=mv;
  mv?.acceptDrag=_receiver;
 }
 @override void dispose(){
  if(_boundMv?.acceptDrag==_receiver)_boundMv?.acceptDrag=null;
  _localDraft.dispose();super.dispose();
 }
 void _offer833(DockTransferReference d){
  if(!mounted||working)return;
  final s=DockServices.of(context),src=jizuraAudioDrop833(DockServices.of(context),d);
  if(!s.writable||s.playing||src==null||s.ai?.busy==true)return;
  _draft.mv.source(src.asset['id'] as String,src.clip?['id'] as String?,s.transport.tick);
  _draft.setEnabled(true);
  final saved=validMediaAnalysis555(mediaAnalysisLegacy555(src.asset,'MediaAnalysis'));
  final manual=_draft.manual;
  final rows=jizuraSourceRows833(src.asset,src.clip,saved,s.transport.rate,_draft.mv.anchor);
  if(rows.isNotEmpty&&manual.input.text.trim().isEmpty){_copy833(rows);return;}
  if(src.asset['kind']=='midi')return;
  if(whisperAvailable&&s.ai!=null&&(saved==null||(saved['segments'] as List).isEmpty)){
   _run(()=>_transcribe(s,src.asset,src.clip,manual.generation));
  }
 }
 bool working=false;
 Future<void> _run(Future<void> Function() body)async{
  setState((){working=true;notice='';});
  try{await body();}catch(e){if(mounted)notice=e.toString();}
  finally{if(mounted)setState(()=>working=false);}
 }
 void _copy833(List<Json> value){
  _draft.manual.replace(value.map((c)=>(start:c['start'] as int,duration:c['duration'] as int,text:c['text'] as String)));
  _draft.setEnabled(true);
 }
 Future<void> _transcribe(DockServices s,Json asset,Json? clip,int edit)async{
  final engine=s.ai,aid=asset['id'],rev=s.snapshot['revision'];
  if(engine==null||rev is! int||aid is! String)return;
  final generation=engine.generation;
  if(!await whisperModelPresent()){
   if(!mounted||!await setupWhisperModel(context,automatic:true))return;
  }
  if(!mounted)return;
  final live=DockServices.of(context);
  if(!identical(live.ai,engine)||engine.generation!=generation||engine.busy||!live.writable||
      live.playing||live.snapshot['revision']!=rev||_draft.mv.asset!=aid)return;
  await engine.analyzeMedia(live.jobs,asset,rev,transcribe:true,language:lang);
  if(!mounted||_draft.mv.asset!=aid||_draft.manual.generation!=edit||_draft.manual.input.text.trim().isNotEmpty)return;
  final now=DockServices.of(context),proposal=engine.mediaProposal;
  if(now.snapshot['revision']!=rev||proposal?.id!=aid||proposal?.revision!=rev)return;
  final rows=jizuraSourceRows833(asset,clip,proposal!.analysis,now.transport.rate,_draft.mv.anchor);
  if(rows.isNotEmpty)_copy833(rows);

 }

 Future<bool> _permitReplace(JizuraManual831 manual)async{
  if(manual.input.text.trim().isEmpty)return true;
  return (await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
   title: Text(avsMessage822(context,'gui.074ab3c5844f683e')),
   content: Text(avsMessage822(context,'gui.7a0fb41a8e9da5d1')),
   actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),
     FilledButton(onPressed:()=>Navigator.pop(c,true),child: Text(avsMessage822(context,'gui.eb42e790e6e9c4cc')))])))==true;
 }
 Future<void> _loadTimed(JizuraManual831 manual,int rate)async{
  final file=await openFile(acceptedTypeGroups:const [XTypeGroup(label:'LRC / SRT',extensions:['lrc','srt','vtt','txt'])]);
  if(file==null||!mounted)return;
  if(await file.length()>1024*1024)throw const FormatException('字幕ファイルは1 MiB以下にしてください。');
  final extension=file.name.split('.').last.toLowerCase(), text=utf8.decode(await file.readAsBytes());
  final input=(extension=='srt'||extension=='vtt')?importSubtitles839(text):text.replaceFirst('\ufeff','').replaceAll(RegExp(r'\r\n?'),'\n');
  if(input==null)throw const FormatException('字幕を読み込めませんでした。');
  final generation=manual.generation;
  if(!mounted||!await _permitReplace(manual)||!mounted||manual.generation!=generation)return;
  _draft.mv.overrides839={};manual.reset();manual.input.text=input;
  manual.write(input,0,rate);_draft.setEnabled(true);
 }
 Future<void> _editTime(JizuraManual831 manual,int i,int rate)async{
  final row=manual.rows[i],generation=manual.generation;
  final begin=TextEditingController(text:(row.start/rate).toStringAsFixed(3));
  final length=TextEditingController(text:(row.duration/rate).toStringAsFixed(3));
  try{
   final next=await showDialog<(String,String)>(context:context,builder:(c)=>AlertDialog(
    title: Text(avsMessage822(context,'gui.8707c6bec7fdf273')),content:Column(mainAxisSize:MainAxisSize.min,children:[
     TextField(controller:begin,keyboardType:const TextInputType.numberWithOptions(decimal:true),
       decoration: InputDecoration(labelText:avsMessage822(context,'gui.eebcabe1db3c9846'))),
     TextField(controller:length,keyboardType:const TextInputType.numberWithOptions(decimal:true),
       decoration: InputDecoration(labelText:avsMessage822(context,'gui.d34cf92a02428a66'))),
    ]),actions:[TextButton(onPressed:()=>Navigator.pop(c),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),
     FilledButton(onPressed:()=>Navigator.pop(c,(begin.text,length.text)),child: Text(avsMessage822(context,'gui.26f3161d96c7ddfc')))]));
   if(next==null||!mounted||manual.generation!=generation)return;
   final a=double.tryParse(next.$1.trim()),d=double.tryParse(next.$2.trim());
   if(a==null||d==null||!a.isFinite||!d.isFinite||a<0||d<=0||a*rate+d*rate>3600000000){
    throw const FormatException('開始と長さを秒で入力してください。');
   }
   manual.edit(i,(a*rate).round(),(d*rate).round());
  }finally{begin.dispose();length.dispose();}
 }
 @override Widget build(BuildContext context){
  final s=DockServices.of(context),ai=s.ai;
  return ListenableBuilder(listenable:Listenable.merge([s.jobs,_draft,_draft.manual,_draft.mv,if(ai!=null)ai]),builder:(context,_){
   final mv=_draft.mv;
   final clipId=mv.clip;
   final clip=s.items('nodes').where((n)=>clipId!=null&&n['id']==clipId&&n['asset']==mv.asset).firstOrNull;
   final asset=s.items('assets').where((a)=>a['id']==mv.asset).firstOrNull;
   final tick=s.transport.tick, rate=s.transport.rate;
   final manual=_draft.manual;
   final shown=manual.cues;
   final active=jizuraCue827(shown,tick), allCuts=planJizura833(shown,rate,mv);
   final allow=s.writable&&!s.playing&&!working&&ai?.busy!=true;
   final p=ai?.mediaProposal;
   final pending=p!=null&&p.id==asset?['id']&&p.revision==s.snapshot['revision']?p:null;
   final job=s.jobs.get(mediaAnalysisJob);
   final saved=validMediaAnalysis555(mediaAnalysisLegacy555(asset,'MediaAnalysis'));
   final candidates=asset==null||clip==null&&clipId!=null?const <Json>[]:
      jizuraSourceRows833(asset,clip,pending?.analysis??saved,rate,mv.anchor);
   const languages={'auto':'自動判定','ja':'日本語','zh-Hant':'繁體中文','zh-Hans':'简体中文','ko':'한국어','en':'English'};
   Widget head(String title,[Widget? right])=>Padding(padding:const EdgeInsets.fromLTRB(8,6,8,2),
     child:Wrap(spacing:8,crossAxisAlignment:WrapCrossAlignment.center,children:[Text(title,style:const TextStyle(fontWeight:FontWeight.bold)),if(right!=null)right]));
   Iterable<int> targets(){
    if(scope839=='all')return Iterable<int>.generate(shown.length);
    if(scope839=='part'){
     if(active<0)return const [];
     final rows=manual.parsed839.lines;
     var a=active,b=active+1;
     while(a>0&&a<rows.length&&!rows[a].gap){a--;}
     while(b<shown.length&&b<rows.length&&!rows[b].gap){b++;}
     return Iterable.generate(b-a,(i)=>a+i);
    }
    return selected839.where((i)=>i<shown.length);
   }
   void batch(Json Function(Json,int) f){mv.batchLines839(targets(),f);_draft.setEnabled(true);}
   Widget number(String name,double value,double lo,double hi,void Function(double) use)=>Expanded(
    child:TextFormField(key:ValueKey('jizura-timing839-$name-$value'),initialValue:value==0&&name=='BPM'?'':value.toString(),
      enabled:allow,keyboardType:const TextInputType.numberWithOptions(decimal:true),
      decoration:InputDecoration(labelText:name,isDense:true),
      onFieldSubmitted:(v){final n=double.tryParse(v);if(n!=null&&n.isFinite&&n>=lo&&n<=hi){use(n);_draft.setEnabled(true);}}));
   Widget source()=>DragTarget<DockTransferReference>(
      onWillAcceptWithDetails:(d)=>allow&&jizuraAudioDrop833(s,d.data)!=null,
      onAcceptWithDetails:(d)=>_offer833(d.data),
      builder:(context,items,_)=>Container(key:const ValueKey('jizura-source833'),margin:const EdgeInsets.all(7),
        width:double.infinity,padding:const EdgeInsets.all(8),
        decoration:BoxDecoration(color:items.isNotEmpty?const Color(0xff295054):const Color(0xff182126),borderRadius:BorderRadius.circular(8)),
        child:Text(asset==null?avsMessage822(context,'gui.c302e7050f2ae2b7'):
         '${asset['name']??avsMessage822(context,'gui.aa636ce005b0e9c9')}${clipId==null?avsMessage822(context,'gui.06a61f34a9706b4b'):avsMessage822(context,'gui.c260e97f85ce493f')}',maxLines:2,overflow:TextOverflow.ellipsis)));
   Widget lines()=>ListView(key:const ValueKey('jizura-left-scroll839'),padding:const EdgeInsets.symmetric(horizontal:4),children:[
    head('歌詞',Wrap(children:[
     TextButton(onPressed:allow?()=>_run(()=>_loadTimed(manual,rate)):null,child:const Text('LRC / SRT / VTT')),
     TextButton(onPressed:allow&&manual.rows.isNotEmpty?()=>_run(()async{if(await _permitReplace(manual)&&mounted){mv.overrides839={};manual.reset();}}):null,child: Text(avsMessage822(context,'gui.ed38afd07197b444'))),
     TextButton(onPressed:()=>setState(()=>syntax839=!syntax839),child: Text(avsMessage822(context,'gui.1124aa6b5cb0b122'))),
    ])),
    Padding(padding:const EdgeInsets.symmetric(horizontal:8),child:TextField(
      key:const ValueKey('jizura-main-lyrics831'),controller:manual.input,
      maxLength:16000,minLines:3,maxLines:9,keyboardType:TextInputType.multiline,
      decoration: InputDecoration(hintText:avsMessage822(context,'gui.9c86d97f0659541c'),border:OutlineInputBorder(),counterText:''),
      enabled:!working,
      onChanged:(v){
       try{manual.write(v,tick,rate);manual.useWhisper(false);_draft.setEnabled(true);setState(()=>notice='');}
       catch(e){manual.markInvalid();setState(()=>notice=e.toString());}
      })),
    if(syntax839) Padding(padding:EdgeInsets.all(8),child:Text(avsMessage822(context,'gui.e8d3cdcaacb6b945'))),
    Padding(padding:const EdgeInsets.symmetric(horizontal:8),child:Wrap(spacing:8,crossAxisAlignment:WrapCrossAlignment.center,children:[
      Text(avsMessage822(context,'gui.1470746fd8c0a59f')),
     DropdownButton<String>(key:const ValueKey('jizura-language839'),value:manual.language839,
       items:[for(final e in languages.entries)DropdownMenuItem(value:e.key,child:Text(e.value))],
       onChanged:allow?(v){if(v!=null){manual.languageChoice839(v);_draft.setEnabled(true);}}:null),
     if(manual.language839=='auto'&&manual.detected839.isNotEmpty)Text('→ ${languages[manual.detected839]??manual.detected839}'),
    ])),
    const Divider(),head('曲とタイミング'),source(),
    if(s.poolActions!=null)Align(alignment:Alignment.centerLeft,child:TextButton(onPressed:allow?s.poolActions!.importCompactAudio:null,child: Text(avsMessage822(context,'gui.2583cc17790495d4')))),
    Padding(padding:const EdgeInsets.symmetric(horizontal:8),child:Row(children:[
     number('BPM',manual.bpm839,0,300,(v)=>manual.changeTiming839(rate,bpm:v)),
     const SizedBox(width:8),number('開始（秒）',manual.offset839,0,3600,(v)=>manual.changeTiming839(rate,offset:v)),
     const SizedBox(width:8),number('行の長さ',manual.lineScale839,.4,3,(v)=>manual.changeTiming839(rate,lineScale:v)),
    ])),
    Wrap(spacing:4,crossAxisAlignment:WrapCrossAlignment.center,children:[
     FilterChip(label: Text(avsMessage822(context,'gui.4d0dd462a6cf968c')),selected:manual.snap839,onSelected:allow?(v)=>manual.changeTiming839(rate,snap:v):null),
     TextButton(onPressed:allow&&shown.isNotEmpty?()=>manual.changeTiming839(rate,clear:true):null,child: Text(avsMessage822(context,'gui.552309c646c53ffc'))),
     TextButton(onPressed:s.writable&&!working&&shown.isNotEmpty?()=>_run(()async{
      final beat=manual.bpm839>0&&manual.snap839?60*rate/manual.bpm839:0;
      final base=manual.anchor839+manual.offset839*rate;
      manual.tapAt(beat>0?(base+((tick-base)/beat).round()*beat).round().clamp(0,3600000000):tick);
     }):null,child:Text(avsFormat822(context,'format.1008b4a4dc24a3fc',{'v1': (manual.tapIndex + 1).toString()}))),
     TextButton(onPressed:allow?manual.tapBack839:null,child: Text(avsMessage822(context,'gui.953969dd9cc0f8af'))),
    ]),
    const Divider(),head('行とカット',Text(avsFormat822(context,'format.f66ce8499708cb5c',{'v1': (shown.length).toString(), 'v2': (mv.cuts839.isEmpty ? allCuts.length : mv.cuts839.length).toString()}))),
    if(details&&shown.isNotEmpty)Wrap(spacing:3,crossAxisAlignment:WrapCrossAlignment.center,children:[
     DropdownButton<String>(value:scope839,items: [
      DropdownMenuItem(value:'sel',child:Text(avsMessage822(context,'gui.e71833f4e2a02007'))),DropdownMenuItem(value:'part',child:Text(avsMessage822(context,'gui.bd23dbdca985a3e4'))),DropdownMenuItem(value:'all',child:Text(avsMessage822(context,'gui.2946f7da9e3d34ab'))),
     ],onChanged:(v){if(v!=null)setState(()=>scope839=v);}),
     TextButton(onPressed:()=>setState(()=>selected839.addAll(Iterable<int>.generate(shown.length))),child: Text(avsMessage822(context,'gui.b5d73e81eed18e2a'))),
     DropdownButton<int>(hint: Text(avsMessage822(context,'gui.54e303d2eec60089')),items:[for(var n=0;n<=12;n++)DropdownMenuItem(value:n,child:Text(n==0?avsMessage822(context,'gui.9957a2dbbd88073a'):'$n'))],
       onChanged:allow?(v){if(v!=null)batch((o,i)=>o['lock']==true?o:{...o,'cuts':v});}:null),
     TextButton(onPressed:allow?()=>batch((o,i)=>o['lock']==true?o:{...o,'reroll':(o['reroll'] as int? ??0)+1,'keptCuts':null,'keptInter':null}):null,child: Text(avsMessage822(context,'gui.0f618491e544cf82'))),
     TextButton(onPressed:allow?()=>batch((o,i)=>{...o,'lockRequest839':true}):null,child: Text(avsMessage822(context,'gui.8a91b2480030e5bf'))),
     TextButton(onPressed:allow?()=>batch((o,i)=>{...o,'lockRequest839':false}):null,child: Text(avsMessage822(context,'gui.95f17aa318612597'))),
    ]),
    for(var i=0;i<shown.length;i++)Builder(builder:(context){
      final cue=shown[i],start=cue['start'] as int,o=mv.overrides839['$i'] as Map? ?? {};
      final observed=mv.cuts839.where((c)=>c['line']==i).toList();
      final parsed=i<manual.parsed839.lines.length?manual.parsed839.lines[i]:null;
      final n=(o['cuts'] as int? ??0).clamp(0,12);
      return Column(children:[
       ListTile(dense:true,selected:i==active,leading:Text(jizuraClock827(start,rate)),
        title:Text(cue['text'] as String,maxLines:2,overflow:TextOverflow.ellipsis),
        subtitle:parsed?.note==null?null:Text(parsed!.note!),
        trailing:details?IconButton(tooltip:avsMessage822(context,'gui.0a378ef6b07de727'),icon:const Icon(Icons.schedule),
          onPressed:allow?()=>_run(()=>_editTime(manual,i,rate)):null):null,
        onTap:()=>s.transport.seek(start)),
       if(details)Wrap(spacing:2,crossAxisAlignment:WrapCrossAlignment.center,children:[
        DropdownButton<int>(value:n,items:[for(var j=0;j<=12;j++)DropdownMenuItem(value:j,child:Text(j==0?avsMessage822(context,'gui.44b2bbe8e5c3f558'):avsFormat822(context,'format.ff5c0c39a8816391',{'v1': (j).toString()})))],
          onChanged:allow&&o['lock']!=true?(v){if(v!=null)mv.editLine839(i,{'cuts':v});}:null),
        IconButton(tooltip:avsMessage822(context,'gui.291bf60127270c25'),icon:const Icon(Icons.adjust),onPressed:allow?(){manual.tapFrom839(i);s.transport.seek(start);}:null),
        IconButton(tooltip:avsMessage822(context,'gui.4a796817437ed565'),icon:const Icon(Icons.shuffle),onPressed:allow&&o['lock']!=true?()=>mv.editLine839(i,{'reroll':(o['reroll'] as int? ??0)+1,'keptCuts':null,'keptInter':null}):null),
        IconButton(tooltip:o['lock']==true?avsMessage822(context,'gui.95f17aa318612597'):avsMessage822(context,'gui.0d6124047031e891'),icon:Icon(o['lock']==true?Icons.lock:Icons.lock_open),onPressed:allow?()=>mv.editLine839(i,{'lockRequest839':o['lock']!=true}):null),
        Checkbox(value:selected839.contains(i),onChanged:(v)=>setState((){if(v==true){selected839.add(i);}else{selected839.remove(i);}})),
       ]),
       if(details)for(var k=0;k<observed.length;k++)ListTile(dense:true,
        leading:Text(((observed[k]['start'] as num?)??0).toStringAsFixed(2)),
        title:Text((observed[k]['name']??observed[k]['layout']) as String? ?? ''),
        onTap:allow&&o['lock']!=true?()=>_run(()=>chooseLayout839(mv,i,k,o)):null,
        trailing:k==0?null:IconButton(icon:const Icon(Icons.timer),tooltip:avsMessage822(context,'gui.54a19cf5e0ef8f2a'),onPressed:allow?()=>_run(()async{
         final c=TextEditingController(text:((observed[k]['start'] as num?)??0).toStringAsFixed(2));
         try{final v=await showDialog<double>(context:context,builder:(context)=>AlertDialog(title: Text(avsMessage822(context,'gui.86101049abbcb2c9')),
          content:TextField(controller:c,keyboardType:const TextInputType.numberWithOptions(decimal:true)),
          actions:[TextButton(onPressed:()=>Navigator.pop(context,double.tryParse(c.text)),child: Text(avsMessage822(context,'gui.26f3161d96c7ddfc')))]));
          if(v!=null&&v.isFinite&&mounted)mv.editLine839(i,{'cutTime':{...(o['cutTime'] as Map? ??{}),'$k':v-start/rate}});
         }finally{c.dispose();}
        }):null)),
      ]);
    }),
   ]);
   return Theme(data:_jizuraTheme833,child:Material(color:const Color(0xff101217),
    child:Column(children:[
     SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:[
      const Padding(padding:EdgeInsets.symmetric(horizontal:12),child:Text('J I Z U R A')),
      Text(jizuraClock827(tick,rate),key:const ValueKey('jizura-tick')),
      TextButton(onPressed:()=>setState(()=>details=!details),child:Text(details?avsMessage822(context,'gui.51acd09559c1ab38'):avsMessage822(context,'gui.86b65271098ace0c'))),
     ])),
     if(asset!=null)SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:[
       if(asset['kind']!='midi')DropdownButton<String>(value:lang,items:[for(final e in whisperLanguages797.entries)
         DropdownMenuItem(value:e.key,child:Text(e.value))],onChanged:allow?(v){if(v!=null)setState(()=>lang=v);}:null),
       if(candidates.isNotEmpty)
        TextButton(onPressed:allow?()=>_run(()async{
         final generation=manual.generation;
         if(!await _permitReplace(manual)||!mounted||manual.generation!=generation)return;
         _copy833(candidates);
        }):null,child: Text(avsMessage822(context,'gui.894a8f1cef65a695'))),
       if(job?.active==true)TextButton(onPressed:()=>s.jobs.cancel(mediaAnalysisJob),child: Text(avsMessage822(context,'gui.b9aa4cadbc48762e'))),
     ])),
     if(working||job?.active==true)LinearProgressIndicator(value:job?.active==true?job!.percent/100:null),
     if(notice.isNotEmpty||ai?.error.isNotEmpty==true)
       Text(notice.isNotEmpty?notice:ai!.error,maxLines:2,overflow:TextOverflow.ellipsis),
     Expanded(child:lines()),
    ])));
  });
 }
}

final _jizuraTheme833=ThemeData.dark().copyWith(
 colorScheme:ColorScheme.fromSeed(seedColor:const Color(0xff79ead2),brightness:Brightness.dark));

Widget buildJizuraStyle833(String _)=>const JizuraStyleDock833();
class JizuraStyleDock833 extends StatefulWidget{
 const JizuraStyleDock833({super.key});
 @override State<JizuraStyleDock833> createState()=>_JizuraStyleDock833State();
}
class _JizuraStyleDock833State extends State<JizuraStyleDock833>{
 int tab=0;
 late final Future<Map<String,dynamic>> catalog837=rootBundle.loadString('assets/jizura/catalog837.json').then(
   (raw)=>Map<String,dynamic>.from(jsonDecode(raw) as Map));
 @override Widget build(BuildContext context){
  final s=DockServices.of(context),draft=s.jizuraDraft829;
  if(draft==null)return  Center(child:Text(avsMessage822(context,'gui.f1250676fec03904')));
  final mv=draft.mv;
  return ListenableBuilder(listenable:Listenable.merge([mv,draft.manual]),builder:(context,_){
   final cuts=planJizura833(draft.manual.cues,s.transport.rate,mv);
   final busy=s.busy;
   final existing=s.items('nodes').where((n)=>n['parent']==null&&n['asset']==null&&
      n['legacy']?['jizura835'] is Map).toList();
   return Theme(data:_jizuraTheme833,child:Material(color:const Color(0xff101217),child:ListView(
    padding:const EdgeInsets.all(8),children:[
    Wrap(spacing:3,children:[
     for(final (i,label) in [(0,'スタイル'),(1,'演出'),(2,'手法'),(3,'書き出し')])
      ChoiceChip(label:Text(label),selected:tab==i,onSelected:(_)=>setState(()=>tab=i)),
    ]),
    const SizedBox(height:7),
    FutureBuilder<Map<String,dynamic>>(future:catalog837,builder:(context,state){
     if(!state.hasData)return Text(state.hasError?avsMessage822(context,'gui.5bc7a894f63ffd81'):avsMessage822(context,'gui.826d1ad66a4dc507'));
     final cat=state.data!,themes=(cat['themes'] as List).cast<Map>(),styles=(cat['styles'] as List).cast<Map>();
     return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      DropdownButton<String>(key:const ValueKey('jizura-upstream-theme837'),isExpanded:true,value:mv.recommend837,
       items:[for(final t in themes)DropdownMenuItem(value:t['id'] as String,child:Text(t['name'] as String))],
       onChanged:busy?null:(v){if(v!=null){setState(()=>mv.recommend837=v);}}),
      FilledButton.tonal(key:const ValueKey('jizura-recommend837'),
       onPressed:busy?null:(){mv.recommendOriginal837();draft.setEnabled(true);},child: Text(avsMessage822(context,'gui.8f539d4d494d27b8'))),
      if(tab==0)LayoutBuilder(builder:(context,box){
       final columns=box.maxWidth>=310?3:box.maxWidth>=190?2:1;
       final width=(box.maxWidth-(columns-1)*6)/columns;
       return Wrap(spacing:6,runSpacing:6,children:[
        for(final style in styles)Builder(builder:(context){
         final id=style['id'] as String,selected=(mv.style837.isEmpty?mv.theme.name:mv.style837)==id;
         final category=switch(style['set']){'typo'=>'文','kinetic'=>'動','horror'=>'ホ','extra2'=>'E2',_=>null};
         final badges=[if(style['extra']==true)'追加',if(style['wa']==true)'和',if(category!=null)category];
         return SizedBox(width:width,child:Tooltip(message:style['desc'] as String? ?? '',child:Material(
          color:const Color(0xff191a22),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(8),
            side:BorderSide(color:selected?const Color(0xffffb400):const Color(0xff30313a),width:selected?2:1)),
          clipBehavior:Clip.antiAlias,child:InkWell(key:ValueKey('jizura-style-$id'),
           onTap:busy?null:(){mv.chooseStyle837(id);draft.setEnabled(true);},
           child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            Stack(children:[
             Opacity(opacity:style['random']==false ? 0.52 : 1.0,child:Image.asset('assets/jizura/styles/$id.png',
              width:width,fit:BoxFit.contain,semanticLabel:avsFormat822(context,'format.0781e0f64ef76bb0',{'v1': (style['name']).toString()}))),
             if(badges.isNotEmpty)Positioned(top:3,left:3,child:Wrap(spacing:2,children:[
              for(final b in badges)Container(padding:const EdgeInsets.symmetric(horizontal:2),
               decoration:BoxDecoration(color:const Color(0xd91b1d22),borderRadius:BorderRadius.circular(3),
                border:Border.all(color:b=='ホ'?const Color(0xffae6f4c):const Color(0xff419591))),
               child:Text(b,style:const TextStyle(fontSize:10))),
             ])),
            ]),
            Padding(padding:const EdgeInsets.fromLTRB(5,4,5,4),child:Text(style['name'] as String,maxLines:1,overflow:TextOverflow.ellipsis)),
           ])))));
        }),
       ]);
      }),
     ]);
    }),
    if(tab==1)...[
     Text(avsFormat822(context,'format.072557f0365d6d6e',{'v1': ((mv.motion * 100).round()).toString()})),
     Slider(value:mv.motion,onChanged:busy?null:(v){mv.setMotion(v);draft.setEnabled(true);}),
     DropdownButton<int>(value:mv.density,isExpanded:true,items:[
       for(final n in [0,1,2,3])DropdownMenuItem(value:n,child:Text(n==0?avsMessage822(context,'gui.24f9d69d5e8b3762'):avsFormat822(context,'format.afb293282c415072',{'v1': (n).toString()})))],
       onChanged:busy?null:(n){if(n!=null){mv.setDensity(n);draft.setEnabled(true);}}),
    ],
    if(tab==2)for(final (technique,label) in [
      (JizuraTechnique833.auto,'自動：スライドとズーム'),
      (JizuraTechnique833.slide,'登場：スライド'),
      (JizuraTechnique833.zoom,'登場：ズーム'),
      (JizuraTechnique833.hinge,'登場：回転して落下'),
      (JizuraTechnique833.shutter,'登場：シャッター風ズーム'),
      (JizuraTechnique833.still,'動かさない')])
       ListTile(dense:true,title:Text(label),selected:mv.technique==technique,
        onTap:busy?null:(){mv.setTechnique(technique);draft.setEnabled(true);}),
    if(tab==3)TextButton(onPressed:s.openDock==null?null:()=>s.openDock!('書き出し設定'),child: Text(avsMessage822(context,'gui.b7694a15e6224dbd'))),
    Text(avsFormat822(context,'format.4d68052e89fecb7c',{'v1': (cuts.length).toString()})),
    const SizedBox(height:8),
    if(mv.status835.isNotEmpty)Text(mv.status835),
    TextButton(onPressed:busy?null:(){
      mv.suppressSync835=true;
      restoreMv835(draft,null);
      mv.suppressSync835=false;
    },child: Text(avsMessage822(context,'gui.af58f7e02f215cc9'))),
    if(existing.isNotEmpty)PopupMenuButton<String>(
      tooltip:avsMessage822(context,'gui.5ff06fd42560ab9d'),onSelected:(v){final node=existing.firstWhere((n)=>n['id']==v);
       mv.suppressSync835=true;restoreMv835(draft,node);mv.suppressSync835=false;},
      itemBuilder:(_)=>[for(final n in existing)PopupMenuItem(value:n['id'] as String,child:Text(n['name'] as String))],
      child: Padding(padding:EdgeInsets.all(8),child:Text(avsMessage822(context,'gui.5ff06fd42560ab9d')))),
   ])));
  });
 }
}

