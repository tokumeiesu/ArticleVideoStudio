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
      Text('資料画像検索',style:Theme.of(context).textTheme.titleMedium),const Text('公開HTTPS画像のみ。出典・著作者・ライセンスは検索先の情報であり、利用前に確認してください。'),
      DropdownButton<String>(value:provider,isExpanded:true,items:const [DropdownMenuItem(value:'Commons',child:Text('Wikimedia Commons')),DropdownMenuItem(value:'Openverse',child:Text('Openverse'))],onChanged:enabled?(v){if(v!=null)setState(()=>provider=v);}:null),
      TextField(controller:query,enabled:enabled,maxLength:120,decoration:const InputDecoration(labelText:'検索語',border:InputBorder.none)),
      FilledButton.tonalIcon(onPressed:enabled?()=>a.searchReferences(s.jobs,query.text,provider):null,icon:const Icon(Icons.search),label:const Text('検索')),
      Text('検索結果 ${a.references.length}件'),
      for(final c in a.references)candidateTile(c,a,s,enabled),
      if(a.images.isNotEmpty&&a.fetchedUrl.isNotEmpty)ExpansionTile(title:Text('取得記事内の画像候補 ${a.images.length}件'),children:[for(final u in a.images)candidateTile(ReferenceCandidate('記事資料画像',u,a.fetchedUrl,'不明（要確認）','','article'),a,s,enabled)]),
      if(preview!=null)Card(child:Padding(padding:const EdgeInsets.all(8),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Text(preview.candidate.title),Image.memory(preview.png,height:180,fit:BoxFit.contain),Text('${preview.width} × ${preview.height} PNG'),SelectableText('出典: ${preview.candidate.source}\n著作者: ${preview.candidate.author}\nライセンス: ${preview.candidate.license}'),FilledButton.icon(onPressed:enabled&&s.writable&&s.registerReference!=null?()=>register(s,preview,a):null,icon:const Icon(Icons.add_photo_alternate_outlined),label:const Text('確認した画像を素材プールへ登録'))]))),
      const Divider(),Text('資料閲覧（本文・リンク）',style:Theme.of(context).textTheme.titleMedium),const Text('公開HTTPSの静的ページを読み取ります。JavaScript・ログイン・Google検索画面操作は未対応。'),
      TextField(controller:pageUrl,enabled:enabled,maxLength:4096,decoration:const InputDecoration(labelText:'資料ページ URL',border:InputBorder.none)),
      FilledButton.tonal(onPressed:enabled?()=>a.browseResearchPage(s.jobs,pageUrl.text):null,child:const Text('本文を取得')),
      if(a.researchPage case final page?)...[
        Text(page.title),SelectableText(page.url),ExpansionTile(title:const Text('取得本文'),children:[SelectableText(page.body)]),
        ExpansionTile(title:Text('ページ内リンク ${page.links.length}件'),children:[for(final link in page.links)ListTile(title:Text(link,maxLines:2,overflow:TextOverflow.ellipsis),onTap:enabled?(){pageUrl.text=link;a.browseResearchPage(s.jobs,link);}:null)]),
        ExpansionTile(title:Text('ページ内画像 ${page.images.length}件'),children:[for(final u in page.images)candidateTile(ReferenceCandidate('ページ資料画像',u,page.url,'不明（要確認）','','article'),a,s,enabled)]),
        FilledButton.tonal(onPressed:enabled?()async{final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('記事制作資料を置き換える'),content:const Text('現在の記事本文をこのページで置き換えます。会話・タイムラインは変更しません。'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('取消')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('反映'))]));if(!context.mounted||ok!=true||a.busy||!identical(a.researchPage,page))return;a.useResearchPage();s.openDock?.call('音声・会話');}:null,child:const Text('確認して記事制作に使用')),
      ],
      const Divider(),Text('素材内容解析',style:Theme.of(context).textTheme.titleMedium),const Text('選択画像・動画を端末内の画像対応LLMで解析します。デスクトップCPU／Windowsの導入済みCUDA・Vulkan（mmprojはCPU）／Apple Siliconの試験的Metal経路（mmprojもMetal）。動画は最大4時点（長辺384px）を抽出し、各時刻の説明を保存します。動きや音声の解析ではありません。'),
      Text(chosen==null?'素材プールで画像・動画を選択してください':'対象: ${chosen['name']}'),
      if(metadata is Map&&metadata['VisionDescription'] is String)SelectableText('保存済み解析の抜粋: ${metadata['VisionDescription']}'),
      if(metadata is Map&&metadata['VisionFrames458'] is List)ExpansionTile(title:Text('保存済みの全時点 ${(metadata['VisionFrames458'] as List).length}件'),children:[for(final row in (metadata['VisionFrames458'] as List).whereType<Map>().where((v)=>v['time_us'] is int&&v['text'] is String).take(32))ListTile(title:Text('${(row['time_us'] as num)/1000000}秒'),subtitle:SelectableText('${row['text']}'))]),
      if(chosen?['kind']=='video'&&visionDesktopAvailable457)...[
       SwitchListTile(title:const Text('解析する時間区間を指定'),value:customRange462,onChanged:enabled?(v)=>setState(()=>customRange462=v):null),
       if(customRange462)...[TextField(controller:rangeStart462,enabled:enabled,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'開始秒（元素材）')),TextField(controller:rangeEnd462,enabled:enabled,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'終了秒（元素材）'))],
       SwitchListTile(title:const Text('保存済み解析に追加（最大32時点）'),subtitle:const Text('同じ素材・モデル・演算器で解析した00.462以降の記録のみ追加可。OFFでは置き換え。'),value:append462,onChanged:enabled?(v)=>setState(()=>append462=v):null),
      ],
      if(visionDesktopAvailable457)...[
       if(visionMetalAvailable461)ValueListenableBuilder<bool>(valueListenable:visionMetal461,builder:(context,value,_)=>SwitchListTile(title:const Text('視覚推論にMetalを使用（試験的）'),subtitle:const Text('LLM本体とmmprojをMetalで処理。統合メモリを排他予約し、失敗時はCPUへ自動切替しません。AI編集にも共通適用。再起動時はOFF。'),value:value,onChanged:enabled?(v)=>visionMetal461.value=v:null)),
       FilledButton.tonalIcon(onPressed:enabled?()=>registerVision457():null,icon:const Icon(Icons.folder_open),label:const Text('画像対応GGUF・mmprojを登録')),
       FutureBuilder<String?>(future:visionPair457,builder:(context,snapshot)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Text(snapshot.connectionState==ConnectionState.waiting?'登録情報確認中':snapshot.data==null?'未登録':'登録済み（解析時に再検査）: ${snapshot.data}'),FilledButton.tonalIcon(onPressed:enabled&&chosen!=null&&snapshot.connectionState==ConnectionState.done&&snapshot.data!=null?()=>chosen['kind']=='video'?analyzeVideo462(s,chosen,a):a.analyzeImage(s.jobs,chosen,s.snapshot['revision'] as int):null,icon:const Icon(Icons.visibility_outlined),label:Text(chosen?['kind']=='video'?'動画の最大4時点を解析':'選択画像を解析'))])),
      ]else const Text('Android・iOSの画像対応モデルは未接続'),
      if(proposal!=null)...[Text('解析候補（未保存）: ${proposal.model}'),SelectableText(proposal.description),if(proposal.frames458!=null)Text('保存候補: ${proposal.frames458!.length}時点（上記は最大4時点の抜粋）'),FilledButton(onPressed:enabled&&s.writable&&s.acceptVision!=null&&chosen?['id']==proposal.id&&s.snapshot['revision']==proposal.revision?()=>accept(s,proposal,a):null,child:const Text('確認して説明文を保存')),TextButton(onPressed:enabled?a.clearVision:null,child:const Text('候補を破棄'))],
      for(final k in [referenceSearchJob,referenceImageJob,visionLabelJob,researchPageJob])if(s.jobs.get(k)?.active==true)TextButton.icon(onPressed:()=>s.jobs.cancel(k),icon:const Icon(Icons.stop_circle_outlined),label:const Text('中断')),
      if(a.error.isNotEmpty)Text(a.error,style:TextStyle(color:Theme.of(context).colorScheme.error)),
    ]);
  });}
  Widget candidateTile(ReferenceCandidate c,AiProduction a,DockServices s,bool enabled)=>Card(child:Padding(padding:const EdgeInsets.all(8),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(c.title),Text('${c.provider} / ${c.license}'),if(c.author.isNotEmpty)Text(c.author),SelectableText(c.source),Wrap(children:[TextButton.icon(onPressed:enabled?()=>a.previewReference(s.jobs,c):null,icon:const Icon(Icons.image_search),label:const Text('画像を取得・確認')),TextButton.icon(onPressed:()=>Clipboard.setData(ClipboardData(text:c.source)),icon:const Icon(Icons.copy),label:const Text('出典URLをコピー'))])])));
}
