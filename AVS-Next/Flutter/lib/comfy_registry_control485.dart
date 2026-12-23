import 'avs_language822.dart';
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
    final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(avsFormat822(context,'format.79cb161d0ba036c3',{'v1': (node['id']).toString()})),content: Text(avsMessage822(context,'gui.92f900ce2dbea731')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.a714c49e3166568b')))]));
    if(yes==true&&mounted)await run('stage',args:{'id':node['id']});
  }
  Future<void> github488({String repository='',String commit=''})async{
    final entered=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title: Text(avsMessage822(context,'gui.2f2f819ab45f1b8a')),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        TextFormField(initialValue:repository,decoration: InputDecoration(labelText:avsMessage822(context,'gui.0d160b14b7b53bc6')),onChanged:(v)=>repository=v),
        TextFormField(initialValue:commit,decoration: InputDecoration(labelText:avsMessage822(context,'gui.9d5eabe5ccc9f689')),onChanged:(v)=>commit=v),
         Text(avsMessage822(context,'gui.fb36546f5f7bda00')),
      ]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.934ffeeaadceceab')))]));
    if(entered!=true||!mounted)return;
    try{
      setState(()=>status='GitHubコミットを確認中…');
      final service=comfyUpstream479;
      final plan=await service.registryJob485('github_plan',{'repo':repository.trim(),if(commit.trim().isNotEmpty)'commit':commit.trim()});
      if(!mounted)return;
      final approved=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.7e72626bb5e4e1b8')),content:Text(avsFormat822(context,'format.e0984c6ef99ebb85',{'v1': (plan['repo']).toString(), 'v2': (plan['version']).toString(), 'v3': (plan['track_default']==true?avsMessage822(context,'gui.cd11b57f6442ffe6'):avsMessage822(context,'gui.9a76158a50632e69')).toString()})),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.a714c49e3166568b')))]));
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
        title: Text(avsMessage822(context,'gui.fd3b1cbebd2aaff3')),
        content:SizedBox(width:520,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(avsFormat822(context,'format.82132f1365ee0cff',{'v1': (missing.length).toString(), 'v2': (unresolved.length).toString()})),
          if(packs.any((p)=>p['state']=='disabled')) Text(avsMessage822(context,'gui.65c1eef3e0afd439')),
           Text(avsMessage822(context,'gui.5968dfd22d8c458d')),
          for(final p in packs)ListTile(dense:true,title:Text('${p['id']} ${ (p['versions'] as List).join(', ')}'),subtitle:Text('${p['state']} / ${(p['origins'] as List).join(', ')} / ${(p['types'] as List).join(', ')}')),
          for(final p in hints)ListTile(dense:true,title:Text("GitHub: ${p['repo']}"),subtitle:Text("${p['type']} / ${p['commit']??avsMessage822(context,'gui.8070d7dd04372d63')}"),trailing:TextButton(onPressed:(){Navigator.pop(ctx,false);github488(repository:p['repo'] as String,commit:p['commit'] as String? ?? '');},child: Text(avsMessage822(context,'gui.934ffeeaadceceab')))),
          for(final p in unresolved)ListTile(dense:true,title:Text('${p['type']}'),subtitle:Text(avsFormat822(context,'format.9d6f5891e2b47785',{'v1': (p['reason']).toString()}))),
        ]))),
        actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.603bc62f3f34e958'))),FilledButton(onPressed:missing.isEmpty?null:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.10f7f269f0a7355b')))]));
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
    return ExpansionTile(title: Text(avsMessage822(context,'gui.29fcf2b4840592e7')),subtitle:Text(u.registryStatus485),onExpansionChanged:(open){if(open&&enabled)run('list');},children:[
      TextField(controller:query,enabled:enabled,decoration: InputDecoration(labelText:avsMessage822(context,'gui.0ffcd95dfe3c2f32')),onSubmitted:(_)=>run('search',args:{'query':query.text,'page':1},targetPage:1)),
      Wrap(children:[TextButton.icon(onPressed:enabled?()=>run('search',args:{'query':query.text,'page':1},targetPage:1):null,icon:const Icon(Icons.search),label: Text(avsMessage822(context,'gui.3c2220c03a030f40'))),TextButton.icon(onPressed:enabled?()=>run('refresh'):null,icon:const Icon(Icons.refresh),label: Text(avsMessage822(context,'gui.73012c558a225cdc'))),TextButton.icon(onPressed:enabled&&(u.registryEnabled517.isNotEmpty&&(u.mobileRegistry512?u.frontend!=null:u.dependencies484!=null))?()=>run('dependencies'):null,icon:const Icon(Icons.download),label: Text(avsMessage822(context,'gui.70b3593ed7e140cb')))]),
      Wrap(children:[TextButton.icon(onPressed:enabled?()=>workflow487(fromFile:true):null,icon:const Icon(Icons.file_open),label: Text(avsMessage822(context,'gui.59819cd2eee5d698'))),if(widget.currentWorkflow!=null)TextButton.icon(onPressed:enabled?()=>workflow487(fromFile:false):null,icon:const Icon(Icons.account_tree),label: Text(avsMessage822(context,'gui.d94503d2896e37d8')))]),
      TextButton.icon(onPressed:enabled?()=>github488():null,icon:const Icon(Icons.add_link),label: Text(avsMessage822(context,'gui.000d91acb57c3941'))),
      Text(status),
      if(u.mobileRegistry512&&u.registryDependencies485!=null)ExpansionTile(title:Text(avsFormat822(context,'format.b86e53ee7834773e',{'v1': (u.registryDependencies485!['packages']).toString(), 'v2': ((u.registryDependencies485!['blockers'] as List).length).toString()})),children:[
        SelectableText((u.registryDependencies485!['blockers'] as List).join('\n')),
        SelectableText((u.registryDependencies485!['issues'] as List).join('\n')),
         Text(avsMessage822(context,'gui.f3eb59ded28732dc')),
        if(u.registryDependencies485!['ios_lock'] is Map)TextButton.icon(onPressed:()=>Clipboard.setData(ClipboardData(text:const JsonEncoder.withIndent('  ').convert(u.registryDependencies485!['ios_lock']))),icon:const Icon(Icons.copy),label: Text(avsMessage822(context,'gui.2f5e2989e483847e'))),
      ]),
      if(searched)...[for(final n in results)ListTile(title:Text('${n['name']}'),subtitle:Text('${n['id']} / ${n['version']}\n${n['description']}'),trailing:IconButton(tooltip:avsMessage822(context,'gui.eb37d07e95d7338b'),onPressed:enabled?()=>stage(n):null,icon:const Icon(Icons.download))),
      Wrap(children:[TextButton(onPressed:enabled&&page>1?()=>run('search',args:{'query':query.text,'page':page-1},targetPage:page-1):null,child: Text(avsMessage822(context,'gui.66473c1f68e166cb'))),TextButton(onPressed:enabled&&results.isNotEmpty?()=>run('search',args:{'query':query.text,'page':page+1},targetPage:page+1):null,child: Text(avsMessage822(context,'gui.f0222d825a3cfe91')))])],
      for(final n in u.registryNodes485)SwitchListTile(value:!u.registryDisabled517.contains(n['id'].toString().toLowerCase()),onChanged:enabled?(v)=>run('selection',args:{'id':n['id'],'version':n['version'],'sha256':n['sha256'],'enabled':v}):null,title:Text('${(n['github'] as Map?)?['repo']??n['id']} ${n['version']}'),subtitle:Text(avsFormat822(context,'format.5eb422225d1977ee',{'v1': (u.registryDisabled517.contains(n['id'].toString().toLowerCase())?avsMessage822(context,'gui.d3f1b330000e13f2'):avsMessage822(context,'gui.32b43d339f8ab880')).toString(), 'v2': ((n['requirements'] as List).length).toString()}))),
      Text(u.mobileRegistry512?avsMessage822(context,'gui.8aa5c89ca5ea9e70'):avsMessage822(context,'gui.944929db70152985')),
    ]);
  });
}
