import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_selector/file_selector.dart';
import 'comfy_upstream_service479.dart';

// Candidate management, not a replacement for the upstream Manager UI.
class ComfyRegistryControl485 extends StatefulWidget {
  const ComfyRegistryControl485({super.key,this.currentWorkflow});
  final String Function()? currentWorkflow;
  @override State<ComfyRegistryControl485> createState()=>_ComfyRegistryControl485State();
}
class _ComfyRegistryControl485State extends State<ComfyRegistryControl485>{
  final query=TextEditingController();
  List<Map<String,dynamic>> results=[];
  int page=1;bool searched=false;
  String status='Registry 検索・取得・依存準備';
  @override void dispose(){query.dispose();super.dispose();}
  Future<void> run(String op,{Map<String,dynamic> args=const {},int? targetPage})async{
    if(mounted)setState(()=>status='処理中…');
    try{
      final r=await comfyUpstream479.registryJob485(op,args);
      if(!mounted)return;
      setState((){
        if(op=='search'){
          results=(r['nodes'] as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList();page=targetPage??1;searched=true;
          status='検索結果 ${results.length} 件 / ページ $page';
        }else if(op=='stage'){
          status='${r['id']} ${r['version']} 取得・検査済み（未実行）';
        }else if(op=='dependencies'){
          status='公式＋カスタム依存 ${r['packages']} パッケージ検査済み（未有効化）';
        }else{status='取得候補を更新しました';}
      });
    }catch(e){if(mounted)setState(()=>status='保留: $e');}
  }
  Future<void> stage(Map<String,dynamic> node)async{
    final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text('${node['id']} を取得'),content:const Text('第三者のコードをアプリ内部へダウンロードします。検査済み候補として保存し、取得時にはインストールスクリプトやノードは実行しません。'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('取消')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('取得'))]));
    if(yes==true&&mounted)await run('stage',args:{'id':node['id']});
  }
  Future<void> github488({String repository='',String commit=''})async{
    final entered=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('GitHub カスタムノード取得'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        TextFormField(initialValue:repository,decoration:const InputDecoration(labelText:'公開 GitHub URL または owner/repo'),onChanged:(v)=>repository=v),
        TextFormField(initialValue:commit,decoration:const InputDecoration(labelText:'コミットSHA（空欄＝既定ブランチを追従）'),onChanged:(v)=>commit=v),
        const Text('取得元を確認し、コードは実行せず候補として保管します。'),
      ]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('取消')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('版を確認'))]));
    if(entered!=true||!mounted)return;
    try{
      setState(()=>status='GitHubコミットを確認中…');
      final service=comfyUpstream479;
      final plan=await service.registryJob485('github_plan',{'repo':repository.trim(),if(commit.trim().isNotEmpty)'commit':commit.trim()});
      if(!mounted)return;
      final approved=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('取得元・コミットの確認'),content:Text("https://github.com/${plan['repo']}\n${plan['version']}\n${plan['track_default']==true?'既定ブランチを自動追従':'固定コミット'}\n第三者コードの実行には別途承認が必要です。"),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('取消')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('取得'))]));
      if(approved!=true||!mounted)return;
      setState(()=>status='GitHubノードと依存を取得中…');
      final result=await service.registryJob485('github_stage',{'approved':true,'repo':plan['repo'],'commit':plan['version'],'track_default':plan['track_default']});
      if(mounted)setState(()=>status="${plan['repo']} 取得済み / 依存 ${result['dependency']!=null?'検査済み':result['dependency_error']??'未準備'}（未実行）");
    }catch(e){if(mounted)setState(()=>status='GitHub取得保留: $e');}
  }
  Future<void> workflow487({required bool fromFile})async{
    try{
      String raw;
      if(fromFile){
        final file=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'ComfyUI workflow JSON',extensions:['json'])]);
        if(file==null||!mounted)return;
        if(await file.length()>2*1024*1024)throw const FormatException('JSON容量上限（2MB）');
        raw=await file.readAsString();
      }else{raw=widget.currentWorkflow?.call()??'';}
      if(!mounted)return;
      if(utf8.encode(raw).length>2*1024*1024)throw const FormatException('JSON容量上限（2MB）');
      final graph=jsonDecode(raw);if(graph is! Map<String,dynamic>)throw const FormatException('ワークフローJSON形式不正');
      setState(()=>status='不足ノードの取得先を確認中…');
      final service=comfyUpstream479;
      final plan=await service.registryJob485('workflow_plan',{'workflow':graph});
      if(!mounted)return;
      final packs=(plan['packs'] as List).cast<Map>();
      final unresolved=(plan['unresolved'] as List).cast<Map>();
      final hints=(plan['github_hints'] as List? ?? const []).cast<Map>();
      final missing=packs.where((p)=>p['state']=='missing').toList();
      final approved=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
        title:const Text('不足カスタムノード'),
        content:SizedBox(width:520,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('取得候補 ${missing.length} 件 / 特定不能 ${unresolved.length} 件。取得済みでも実行は未検証です。'),
          if(packs.any((p)=>p['state']=='disabled'))const Text('無効の取得済みノードは、ノード一覧で有効にしてください。再取得は不要です。'),
          const Text('ノード名からの推定は誤る可能性があります。取得元とバージョンを確認してください。既存の別バージョンは上書きしません。'),
          for(final p in packs)ListTile(dense:true,title:Text('${p['id']} ${ (p['versions'] as List).join(', ')}'),subtitle:Text('${p['state']} / ${(p['origins'] as List).join(', ')} / ${(p['types'] as List).join(', ')}')),
          for(final p in hints)ListTile(dense:true,title:Text("GitHub: ${p['repo']}"),subtitle:Text("${p['type']} / ${p['commit']??'版指定なし'}"),trailing:TextButton(onPressed:(){Navigator.pop(ctx,false);github488(repository:p['repo'] as String,commit:p['commit'] as String? ?? '');},child:const Text('版を確認'))),
          for(final p in unresolved)ListTile(dense:true,title:Text('${p['type']}'),subtitle:Text('保留: ${p['reason']}')),
        ]))),
        actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('閉じる')),FilledButton(onPressed:missing.isEmpty?null:()=>Navigator.pop(ctx,true),child:const Text('不足候補を一括取得'))]));
      if(!mounted)return;
      if(approved!=true){return;}
      setState(()=>status='不足候補・依存を取得中…');
      final result=await service.registryJob485('workflow_stage',{'approved':true,'packs':[for(final p in missing){'id':p['id'],'version':(p['versions'] as List).single}]});
      if(!mounted)return;
      setState(()=>status='取得 ${(result['acquired'] as List).length} 件 / 失敗 ${result['errors']} / 依存 ${result['dependency']!=null?'検査済み':result['dependency_error']??'未準備'}（未実行）');
    }catch(e){if(mounted)setState(()=>status='不足ノード確認保留: $e');}
  }
  @override Widget build(BuildContext context)=>ListenableBuilder(listenable:comfyUpstream479,builder:(context,_){
    final u=comfyUpstream479,enabled=u.initialized&&!u.busy&&!u.backendRunning483;
    return ExpansionTile(title:const Text('カスタムノード（Registry・GitHub）'),subtitle:Text(u.registryStatus485),onExpansionChanged:(open){if(open&&enabled)run('list');},children:[
      TextField(controller:query,enabled:enabled,decoration:const InputDecoration(labelText:'ノード名・ID'),onSubmitted:(_)=>run('search',args:{'query':query.text,'page':1},targetPage:1)),
      Wrap(children:[TextButton.icon(onPressed:enabled?()=>run('search',args:{'query':query.text,'page':1},targetPage:1):null,icon:const Icon(Icons.search),label:const Text('検索')),TextButton.icon(onPressed:enabled?()=>run('refresh'):null,icon:const Icon(Icons.refresh),label:const Text('取得済みノードを更新')),TextButton.icon(onPressed:enabled&&(u.registryEnabled517.isNotEmpty&&(u.mobileRegistry512?u.frontend!=null:u.dependencies484!=null))?()=>run('dependencies'):null,icon:const Icon(Icons.download),label:const Text('公式＋ノード依存を一括取得'))]),
      Wrap(children:[TextButton.icon(onPressed:enabled?()=>workflow487(fromFile:true):null,icon:const Icon(Icons.file_open),label:const Text('JSONから不足ノード')),if(widget.currentWorkflow!=null)TextButton.icon(onPressed:enabled?()=>workflow487(fromFile:false):null,icon:const Icon(Icons.account_tree),label:const Text('現在のグラフから不足ノード'))]),
      TextButton.icon(onPressed:enabled?()=>github488():null,icon:const Icon(Icons.add_link),label:const Text('GitHub URLから取得')),
      Text(status),
      if(u.mobileRegistry512&&u.registryDependencies485!=null)ExpansionTile(title:Text('統合依存 ${u.registryDependencies485!['packages']} 件 / 未解決 ${(u.registryDependencies485!['blockers'] as List).length} 件'),children:[
        SelectableText((u.registryDependencies485!['blockers'] as List).join('\n')),
        SelectableText((u.registryDependencies485!['issues'] as List).join('\n')),
        const Text('純Python・ネイティブ統合依存候補。Androidは承認後に実行試験、iOSのネイティブ依存は署名ビルドが必要です。'),
        if(u.registryDependencies485!['ios_lock'] is Map)TextButton.icon(onPressed:()=>Clipboard.setData(ClipboardData(text:const JsonEncoder.withIndent('  ').convert(u.registryDependencies485!['ios_lock']))),icon:const Icon(Icons.copy),label:const Text('iOS署名ビルド用lockをコピー')),
      ]),
      if(searched)...[for(final n in results)ListTile(title:Text('${n['name']}'),subtitle:Text('${n['id']} / ${n['version']}\n${n['description']}'),trailing:IconButton(tooltip:'候補を取得',onPressed:enabled?()=>stage(n):null,icon:const Icon(Icons.download))),
      Wrap(children:[TextButton(onPressed:enabled&&page>1?()=>run('search',args:{'query':query.text,'page':page-1},targetPage:page-1):null,child:const Text('前へ')),TextButton(onPressed:enabled&&results.isNotEmpty?()=>run('search',args:{'query':query.text,'page':page+1},targetPage:page+1):null,child:const Text('次へ'))])],
      for(final n in u.registryNodes485)SwitchListTile(value:!u.registryDisabled517.contains(n['id'].toString().toLowerCase()),onChanged:enabled?(v)=>run('selection',args:{'id':n['id'],'version':n['version'],'sha256':n['sha256'],'enabled':v}):null,title:Text('${(n['github'] as Map?)?['repo']??n['id']} ${n['version']}'),subtitle:Text('${u.registryDisabled517.contains(n['id'].toString().toLowerCase())?"無効（取得済み・実行対象外）":"有効（次回承認起動の対象）"} / 依存 ${(n['requirements'] as List).length} 件')),
      Text(u.mobileRegistry512?'Registry公開版と公開GitHubのコミットをアプリ内部へ取得します。自動更新は取得候補のみ。有効なノードのみ純Python・ネイティブ依存を一括解決します。無効にしても取得済みファイルは保持します。Androidは承認済みセットのみ試験起動できます。iOSネイティブ依存は署名ビルド用lockを生成します。iOS実行は未接続です。公式Managerは専用候補の取得・Android試験起動に対応（実機未検証）。':'Registry公開版と公開GitHubのコミットを取得します。全OS共通の有効・無効設定を保存し、有効ノードのみ依存解決・承認起動します。無効ノードの取得済みファイルは保持します。'),
    ]);
  });
}
