import 'avs_language822.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'ai_docks.dart';
import 'core.dart';
import 'ai_production.dart';
import 'dock_services.dart';
import 'reference_media.dart';
import 'environment_llama_model.dart';

Widget buildReferenceDock(String id)=>const ReferenceDock();
class ReferenceDock extends StatefulWidget {
  const ReferenceDock({super.key});
  @override State<ReferenceDock> createState()=>_ReferenceDockState();
}
class _ReferenceDockState extends State<ReferenceDock>{
  final query=TextEditingController(),pageUrl=TextEditingController();String provider='Commons';bool committing=false;
  late Future<String?> visionPair457;
  final rangeStart462=TextEditingController(text:'0'),rangeEnd462=TextEditingController();
  bool customRange462=false,append462=false;
  void analyzeVideo462(DockServices s,Json chosen,AiProduction a){
    int? start,end;
    if(customRange462){
      final x=double.tryParse(rangeStart462.text.trim()),y=double.tryParse(rangeEnd462.text.trim());
      if(x==null||y==null||!x.isFinite||!y.isFinite||x<0||y<=x||y>3600000){aiNotice(context,'開始・終了秒を確認してください');return;}
      start=(x*1000000).round();end=(y*1000000).round();
      if(end<=start){aiNotice(context,'解析区間が短すぎます');return;}
    }
    a.analyzeVideo458(s.jobs,chosen,s.snapshot['revision'] as int,startUs:start,endUs:end,append:append462);
  }
  @override void initState(){super.initState();visionPair457=visionPairName457();}
  Future<void> registerVision457()async{
    setState(()=>committing=true);try{final ok=await importVisionPair457(context);if(mounted){setState(()=>visionPair457=visionPairName457());aiNotice(context,ok?'画像モデルを登録しました（推論未検査）':'登録は確定していません');}}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}
  }
  @override void dispose(){query.dispose();pageUrl.dispose();rangeStart462.dispose();rangeEnd462.dispose();super.dispose();}
  Future<void> register(DockServices s,ReferencePreview p,AiProduction a)async{
    final revision=s.snapshot['revision'] as int,generation=a.generation;setState(()=>committing=true);
    try{await s.registerReference!(p,revision,generation);if(mounted)aiNotice(context,'素材プールへ登録しました');}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}
  }
  Future<void> accept(DockServices s,VisionProposal p,AiProduction a)async{
    final generation=a.generation;setState(()=>committing=true);
    try{await s.acceptVision!(p,generation);if(mounted)aiNotice(context,'内容解析テキストを保存しました');}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}
  }
  @override Widget build(BuildContext context){final s=DockServices.of(context),a=s.ai;if(a==null)return const SizedBox.shrink();return ListenableBuilder(listenable:Listenable.merge([a,s.jobs]),builder:(context,_){
    final enabled=!a.busy&&!committing,preview=a.referencePreview,proposal=a.visionProposal;
    final chosen=s.items('assets').where((x)=>x['id']==s.selectedAssetId&&['image','video'].contains(x['kind'])).firstOrNull;
    final metadata=chosen?['legacy'];
    return ListView(padding:const EdgeInsets.all(8),children:[
      Text(avsMessage822(context,'gui.127809c0ffa5b67a'),style:Theme.of(context).textTheme.titleMedium), Text(avsMessage822(context,'gui.4db1c49c0727a184')),
      DropdownButton<String>(value:provider,isExpanded:true,items:const [DropdownMenuItem(value:'Commons',child:Text('Wikimedia Commons')),DropdownMenuItem(value:'Openverse',child:Text('Openverse'))],onChanged:enabled?(v){if(v!=null)setState(()=>provider=v);}:null),
      TextField(controller:query,enabled:enabled,maxLength:120,decoration: InputDecoration(labelText:avsMessage822(context,'gui.030891b073df92f5'),border:InputBorder.none)),
      FilledButton.tonalIcon(onPressed:enabled?()=>a.searchReferences(s.jobs,query.text,provider):null,icon:const Icon(Icons.search),label: Text(avsMessage822(context,'gui.3c2220c03a030f40'))),
      Text(avsFormat822(context,'format.dc2834126a26511e',{'v1': (a.references.length).toString()})),
      for(final c in a.references)candidateTile(c,a,s,enabled),
      if(a.images.isNotEmpty&&a.fetchedUrl.isNotEmpty)ExpansionTile(title:Text(avsFormat822(context,'format.042bd56ab119870f',{'v1': (a.images.length).toString()})),children:[for(final u in a.images)candidateTile(ReferenceCandidate('記事資料画像',u,a.fetchedUrl,'不明（要確認）','','article'),a,s,enabled)]),
      if(preview!=null)Card(child:Padding(padding:const EdgeInsets.all(8),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Text(preview.candidate.title),Image.memory(preview.png,height:180,fit:BoxFit.contain),Text('${preview.width} × ${preview.height} PNG'),SelectableText(avsFormat822(context,'format.7f6d80d1f4da00f4',{'v1': (preview.candidate.source).toString(), 'v2': (preview.candidate.author).toString(), 'v3': (preview.candidate.license).toString()})),FilledButton.icon(onPressed:enabled&&s.writable&&s.registerReference!=null?()=>register(s,preview,a):null,icon:const Icon(Icons.add_photo_alternate_outlined),label: Text(avsMessage822(context,'gui.238dc66bbd9b54dd')))]))),
      const Divider(),Text(avsMessage822(context,'gui.ca90785a7ca15970'),style:Theme.of(context).textTheme.titleMedium), Text(avsMessage822(context,'gui.27cb4a41806bee22')),
      TextField(controller:pageUrl,enabled:enabled,maxLength:4096,decoration: InputDecoration(labelText:avsMessage822(context,'gui.b49909d92d63a8d8'),border:InputBorder.none)),
      FilledButton.tonal(onPressed:enabled?()=>a.browseResearchPage(s.jobs,pageUrl.text):null,child: Text(avsMessage822(context,'gui.da59b276249c9864'))),
      if(a.researchPage case final page?)...[
        Text(page.title),SelectableText(page.url),ExpansionTile(title: Text(avsMessage822(context,'gui.8d3b74874fddbbcc')),children:[SelectableText(page.body)]),
        ExpansionTile(title:Text(avsFormat822(context,'format.5db5aebfb1feb41a',{'v1': (page.links.length).toString()})),children:[for(final link in page.links)ListTile(title:Text(link,maxLines:2,overflow:TextOverflow.ellipsis),onTap:enabled?(){pageUrl.text=link;a.browseResearchPage(s.jobs,link);}:null)]),
        ExpansionTile(title:Text(avsFormat822(context,'format.bca8826b6badd1b8',{'v1': (page.images.length).toString()})),children:[for(final u in page.images)candidateTile(ReferenceCandidate('ページ資料画像',u,page.url,'不明（要確認）','','article'),a,s,enabled)]),
        FilledButton.tonal(onPressed:enabled?()async{final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.42e8df62f0c77c45')),content: Text(avsMessage822(context,'gui.8d99f982479202cf')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.5e0e1efd1bae2265')))]));if(!context.mounted||ok!=true||a.busy||!identical(a.researchPage,page))return;a.useResearchPage();s.openDock?.call('音声・会話');}:null,child: Text(avsMessage822(context,'gui.fa7aa79c7addc957'))),
      ],
      const Divider(),Text(avsMessage822(context,'gui.34cb35f54883b629'),style:Theme.of(context).textTheme.titleMedium), Text(avsMessage822(context,'gui.5a9491b5747da552')),
      Text(chosen==null?avsMessage822(context,'gui.b10967e7e679191b'):avsFormat822(context,'format.e09f071f3956a171',{'v1': (chosen['name']).toString()})),
      if(metadata is Map&&metadata['VisionDescription'] is String)SelectableText(avsFormat822(context,'format.0222aae7366234ef',{'v1': (metadata['VisionDescription']).toString()})),
      if(metadata is Map&&metadata['VisionFrames458'] is List)ExpansionTile(title:Text(avsFormat822(context,'format.ea866f3827290cde',{'v1': ((metadata['VisionFrames458'] as List).length).toString()})),children:[for(final row in (metadata['VisionFrames458'] as List).whereType<Map>().where((v)=>v['time_us'] is int&&v['text'] is String).take(32))ListTile(title:Text(avsFormat822(context,'format.1145042e95533cbf',{'v1': ((row['time_us'] as num) / 1000000).toString()})),subtitle:SelectableText('${row['text']}'))]),
      if(chosen?['kind']=='video'&&visionDesktopAvailable457)...[
       SwitchListTile(title: Text(avsMessage822(context,'gui.39fc38bad6330357')),value:customRange462,onChanged:enabled?(v)=>setState(()=>customRange462=v):null),
       if(customRange462)...[TextField(controller:rangeStart462,enabled:enabled,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration: InputDecoration(labelText:avsMessage822(context,'gui.baa30af4a298d602'))),TextField(controller:rangeEnd462,enabled:enabled,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration: InputDecoration(labelText:avsMessage822(context,'gui.e3c046d9c3023cec')))],
       SwitchListTile(title: Text(avsMessage822(context,'gui.eb06dfbbcf5d8606')),subtitle: Text(avsMessage822(context,'gui.86ebe11e494afe6a')),value:append462,onChanged:enabled?(v)=>setState(()=>append462=v):null),
      ],
      if(visionDesktopAvailable457)...[
       if(visionMetalAvailable461)ValueListenableBuilder<bool>(valueListenable:visionMetal461,builder:(context,value,_)=>SwitchListTile(title: Text(avsMessage822(context,'gui.a51df144f4df04a5')),subtitle: Text(avsMessage822(context,'gui.39c81a9e733f5a33')),value:value,onChanged:enabled?(v)=>visionMetal461.value=v:null)),
       FilledButton.tonalIcon(onPressed:enabled?()=>registerVision457():null,icon:const Icon(Icons.folder_open),label: Text(avsMessage822(context,'gui.d97b5e989c655727'))),
       FutureBuilder<String?>(future:visionPair457,builder:(context,snapshot)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Text(snapshot.connectionState==ConnectionState.waiting?avsMessage822(context,'gui.50f49ded499c5ce6'):snapshot.data==null?avsMessage822(context,'gui.d40c54ee9d3c7637'):avsFormat822(context,'format.2f752793be949556',{'v1': (snapshot.data).toString()})),FilledButton.tonalIcon(onPressed:enabled&&chosen!=null&&snapshot.connectionState==ConnectionState.done&&snapshot.data!=null?()=>chosen['kind']=='video'?analyzeVideo462(s,chosen,a):a.analyzeImage(s.jobs,chosen,s.snapshot['revision'] as int):null,icon:const Icon(Icons.visibility_outlined),label:Text(chosen?['kind']=='video'?avsMessage822(context,'gui.58ee67cb19341e49'):avsMessage822(context,'gui.6c4b31c969d0bcc0')))])),
      ]else  Text(avsMessage822(context,'gui.3b9d278a66c42937')),
      if(proposal!=null)...[Text(avsFormat822(context,'format.3d3f6b958a1d03f0',{'v1': (proposal.model).toString()})),SelectableText(proposal.description),if(proposal.frames458!=null)Text(avsFormat822(context,'format.dd2f8a1164ccf35c',{'v1': (proposal.frames458!.length).toString()})),FilledButton(onPressed:enabled&&s.writable&&s.acceptVision!=null&&chosen?['id']==proposal.id&&s.snapshot['revision']==proposal.revision?()=>accept(s,proposal,a):null,child: Text(avsMessage822(context,'gui.80ad8561132b0d50'))),TextButton(onPressed:enabled?a.clearVision:null,child: Text(avsMessage822(context,'gui.6f2b1e8c3dc38bb7')))],
      for(final k in [referenceSearchJob,referenceImageJob,visionLabelJob,researchPageJob])if(s.jobs.get(k)?.active==true)TextButton.icon(onPressed:()=>s.jobs.cancel(k),icon:const Icon(Icons.stop_circle_outlined),label: Text(avsMessage822(context,'gui.436dc09ad9b04fbf'))),
      if(a.error.isNotEmpty)Text(avsDiagnostic822(context,a.error),style:TextStyle(color:Theme.of(context).colorScheme.error)),
    ]);
  });}
  Widget candidateTile(ReferenceCandidate c,AiProduction a,DockServices s,bool enabled)=>Card(child:Padding(padding:const EdgeInsets.all(8),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(c.title),Text('${c.provider} / ${c.license}'),if(c.author.isNotEmpty)Text(c.author),SelectableText(c.source),Wrap(children:[TextButton.icon(onPressed:enabled?()=>a.previewReference(s.jobs,c):null,icon:const Icon(Icons.image_search),label: Text(avsMessage822(context,'gui.fe3383d0210ed477'))),TextButton.icon(onPressed:()=>Clipboard.setData(ClipboardData(text:c.source)),icon:const Icon(Icons.copy),label: Text(avsMessage822(context,'gui.c02b1e8e26b2e7d6')))])])));
}
