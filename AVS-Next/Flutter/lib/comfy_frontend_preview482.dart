import 'avs_language822.dart';
import 'dart:async';
import 'dart:convert' show JsonEncoder;
import 'platform/native_library.dart' as platform;
import 'package:flutter/material.dart';
import 'comfy_webview491.dart';
import 'comfy_frontend_host482.dart';
import 'comfy_upstream_service479.dart';
import 'environment_embedded_python.dart';
import 'comfy_backend_probe483.dart';
import 'embedded_ai_runtime.dart';
import 'comfy_outputs510.dart';

// Temporary preview in the existing ComfyUI dock, never opens an external browser.
class ComfyFrontendPreview482 extends StatefulWidget {
  const ComfyFrontendPreview482({super.key,required this.height,this.fillWorkspace=false});
  final double height;
  final bool fillWorkspace;
  @override State<ComfyFrontendPreview482> createState()=>_ComfyFrontendPreview482State();
}
class _ComfyFrontendPreview482State extends State<ComfyFrontendPreview482> with WidgetsBindingObserver {
  ComfyFrontendHost482? _host;
  Uri? _view;
  PrivateComfyBackend483? _backend;
  MobileComfySession508? _mobile;
  bool _busy=false,_importing490=false,_managerView=false,_history557=false;
  String _status='公式GUI配信検査前（本家API・推論未接続）';
  int _generation=0;
  String _parkState522="active";
  bool get _webViewSupported=>platform.comfyWebViewSupported533;
  @override void initState(){super.initState();WidgetsBinding.instance.addObserver(this);}
  @override void didChangeAppLifecycleState(AppLifecycleState state){if(state==AppLifecycleState.detached||((platform.comfyMobileSession533)&&state==AppLifecycleState.paused))unawaited(_stop());}
  @override void dispose(){WidgetsBinding.instance.removeObserver(this);_generation++;final host=_host;_host=null;if(host!=null)unawaited(host.close());final backend=_backend;_backend=null;if(backend!=null)unawaited(backend.close());final mobile=_mobile;_mobile=null;if(mobile!=null)unawaited(mobile.close());super.dispose();}
  Future<void> _stop()async{
    if(_importing490)return;
    _generation++;_parkState522="active";final host=_host;_host=null;_view=null;_managerView=false;final backend=_backend;_backend=null;final mobile=_mobile;_mobile=null;
    final generation=_generation;
    if(mounted)setState((){_busy=mobile!=null;_status=mobile!=null?'公式バックエンド停止中':'公式GUI配信停止';});
    await host?.close();await backend?.close();await mobile?.close();
    if(mounted&&generation==_generation)setState((){_busy=false;_status='公式GUI配信停止';});
  }
  Future<void> _open()async{
    if(_busy||_host!=null||_backend!=null||_mobile!=null)return;
    final generation=++_generation;
    bool current()=>mounted&&generation==_generation;
    setState((){_busy=true;_status='公式GUI資産を再検査中';});
    ComfyFrontendHost482? host;
    try{
      host=await comfyUpstream479.openFrontendPreview482();
      if(!current()){await host.close();return;}
      _host=host;
      // Real HTTP requests to the app-owned host; never simulate a successful backend.
      await host.verifyPreview555();
      if(!current())return;
      if(!_webViewSupported)throw UnsupportedError('このOSには内蔵WebViewがありません');
      final uri=host.uri;
      setState((){_view=uri;_status='公式GUIページ読込中（API・推論未接続）';});
    }catch(e){if(host!=null)await host.close();if(current())setState((){_host=null;_view=null;_status='公式GUI配信検査失敗: $e';});}
    finally{if(current())setState(()=>_busy=false);}
  }
  Future<void> _openBackend({bool registry=false,bool manager=false})async{
    if(_busy||_host!=null||_backend!=null||_mobile!=null)return;
    final generation=++_generation;
    bool current()=>mounted&&generation==_generation;
    setState((){_busy=true;_status='公式バックエンド起動準備中';});
    PrivateComfyBackend483? backend;
    try{
      final service=comfyUpstream479,request={...await comfyUpstream479.backendApproval483(registry:registry,manager:manager),'gpu_device527':comfyUpstream479.gpuDevice527};
      if(!current())return;
      final withRegistry=request.containsKey('registry_nodes486');
      final nodeDescription=withRegistry?(request['registry_nodes486'] as List).map((n)=>"${(n['github'] as Map?)?['repo']??n['id']} ${n['version']}\nSHA-256: ${n['sha256']}").join('\n'):'';
      final approved=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.58a7f74baec6ee8b')),content:SingleChildScrollView(child:SelectableText('取得した公式PythonコードをAVS専用CPythonで実行します。OS権限を持つコードであり、セキュリティサンドボックスではありません。演算器: ${request['gpu_device527']}。GPU選択時はCPUへ自動変更しません。モデルごとの互換性は未検証です。${manager?'公式Managerの独立試験セッションです。共通モデル保管庫を追加検索先として使用します（複製なし）。通常のダウンロード先・ユーザー設定はセッション内に分離し、終了後に取り込みます。ただし承認コードには共通保管庫への書き込み権限もあります。承認済みノードがある場合は専用コピーを実行します。終了後に取得元・版を確認し、ノードの正規再取得とモデル取り込みを実行できます。Managerによる外部通信やコード実行の可能性があります。':registry?'次の第三者ノードを実行します。prestartup_script等も本家により実行される場合があります。':'第三者カスタムノードは無効です。'}${manager?'':'AVS標準Whisper GPUノードを追加します。モデル・演算器はAVSで検証済みの設定を利用し、未導入時は実行を拒否します。'}\nCommit: ${request['commit']}\nSource SHA-256: ${request['source_sha256']}\nFrontend SHA-256: ${request['wheel_sha256']}\nDependency set: ${request['dependency_id']}\n$nodeDescription')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.e2ee12619134109e')))]));
      if(!current())return;
      if(approved!=true){setState(()=>_status='公式バックエンド起動取消');return;}
      if(!service.beginBackend483(request))throw StateError('公式候補が変更されました');
      backend=PrivateComfyBackend483();_backend=backend;
      final active=backend;
      final ready=active.start({...request,'approved':true,if(withRegistry)'registry_approved486':true,if(manager)'manager_approved489':true});
      unawaited(active.done.then((_){service.endBackend483();if(current()&&_backend==active&&!_busy){setState((){_backend=null;_view=null;_status='公式バックエンド終了';});}}));
      final uri=await ready;if(!current()){await active.close();return;}
      await probeComfyBackend483(uri);if(manager)await probeComfyManager489(uri);if(!active.running)throw StateError('公式バックエンドが停止しました');if(!current()){await active.close();return;}
      if(!_webViewSupported)throw UnsupportedError('このOSには内蔵WebViewがありません');
      setState((){_view=uri;_managerView=manager;_status='公式GUI読込中・API/WS接続検査済み';});
    }catch(e){await backend?.close();if(current())setState((){_backend=null;_view=null;_status='公式バックエンド起動・接続失敗: $e';});}
    finally{if(current())setState(()=>_busy=false);}
  }
  Future<void> _openMobile508({bool registry=false,bool manager=false})async{
    if(_busy||_host!=null||_backend!=null||_mobile!=null)return;
    final generation=++_generation,service=comfyUpstream479;
    bool current()=>mounted&&generation==_generation;
    setState((){_busy=true;_status='モバイル公式実行環境を検査中';});
    MobileComfySession508? session;
    try{
      final identity={...await service.mobileSessionApproval508(registry:registry,manager:manager),'gpu_device527':service.gpuDevice527};
      registry=identity['registry513']==true;
      if(!current())return;
      final approved=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.58a7f74baec6ee8b')),content:SingleChildScrollView(child:SelectableText('${platform.comfyInProcessSession533?'iOS実験的起動: アプリと同じプロセスで実行します。異常終了時はアプリ自体が終了する可能性があります。停止時は既存ジョブの終了を待ちます。休止・再開は同じ実行環境で行えます（Manager試験起動を除く）。完全停止後は内蔵Pythonを再利用せず、アプリ再起動が必要です。':'公式Pythonコードをアプリ内の別プロセスで実行します。'} 演算器: ${identity['gpu_device527']}。GPU選択時はCPUへ自動変更しません。${manager?'公式Manager専用セッションです。共通モデル保管庫を追加検索先として参照します（複製なし）。ダウンロード先は分離し、有効ノードは承認済みコピーを使用します。承認済みコードは共通保管庫へ書き込み可能です。Managerは外部通信やインストール処理を行う可能性があります。pipのパッケージ照会・導入済み依存確認は内蔵CPythonで処理します。${platform.comfyInProcessSession533?'iOSでは追加依存は事前導入が必要です。取得済みノード・モデルの取り込みは未接続です。':'不足するpip依存は停止後に承認して一括取得できます。終了後に取得したノード・モデルを共通保管庫へ取り込めます。'}実行中の書き換えとGit操作は未対応です。':'共通モデル保管庫を使用します。'}${registry?'次の第三者ノードも実行します。公式のprestartup_script等も実行される場合があります。\n${const JsonEncoder.withIndent("  ").convert(service.registryEnabled517)}\n':'第三者カスタムノード無効。'}${!manager?'AVS標準のネイティブWhisper・画像生成・LLMノードは既存の検査済みGPU環境を使用します。モバイル公式セッション中は他のAI推論を排他制御します。':''}モデルは信頼できる配布元から取得してください。閉じるかバックグラウンドへ移動すると停止を要求します。${platform.comfyInProcessSession533?'実行中・待機中のジョブが完了するまで待機します（AVS標準GPUノードは停止要求に応じて中断）。':'未完了ジョブは中断されます。'}セキュリティサンドボックスではありません。\n${const JsonEncoder.withIndent("  ").convert(identity)}')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.e2ee12619134109e')))]));
      if(!current())return;
      if(approved!=true){setState(()=>_status='公式起動取消');return;}
      final root=service.beginMobileSession508(identity);
      final active=MobileComfySession508();session=active;_mobile=active;
      final ready=active.start(root,identity);
      unawaited(active.done.then((_){service.endBackend483();if(current()&&_mobile==active)setState((){_mobile=null;_view=null;_parkState522="active";_busy=false;_status='公式バックエンド終了: ${active.failure??"停止"}';});}));
      final uri=await ready;
      if(!current()){await active.close();return;}
      if(!active.running)throw StateError('公式バックエンド停止');
      setState((){_view=uri;_managerView=manager;_status=manager?'公式Manager専用API応答確認・GUI読込中':'公式GUI読込中・API/WS接続検査済み（演算器: ${comfyUpstream479.gpuDevice527}・実モデル未検証）';});
    }catch(e){await session?.close();if(current())setState((){_mobile=null;_view=null;_status='モバイル公式起動失敗: $e';});}
    finally{if(current())setState(()=>_busy=false);}
  }
  Future<void> _togglePark522()async{
    final active=_mobile,generation=_generation;
    if(!platform.comfyInProcessSession533||active==null||_busy||_view==null)return;
    final operation=_parkState522=='active'?'park':_parkState522=='parked'?'resume':null;
    setState((){_busy=true;_parkState522='pending';_status='休止・再開処理中（既存ジョブ完了待ち）';});
    bool current()=>mounted&&generation==_generation&&_mobile==active;
    try{
      final state=await active.togglePark522(operation);
      if(current())setState((){_parkState522=state;_status=state=='parked'?'休止中・モデル解放処理完了（CPythonは保持）':'同一セッションを再開（演算器: ${comfyUpstream479.gpuDevice527}・実モデル未検証）';});
    }catch(e){if(current())setState((){_parkState522='unknown';_status='休止状態未確認: $e';});}
    finally{if(current())setState(()=>_busy=false);}
  }
  Future<void> _importManager490()async{
    if(_busy||_backend!=null||_host!=null||_mobile!=null)return;
    final service=comfyUpstream479;
    setState((){_busy=true;_importing490=true;_status='Manager導入候補・モデルを検査中';});
    try{
      final plan=await service.registryJob485('manager_plan',{});
      if(!mounted)return;
      final nodes=(plan['nodes'] as List).where((n)=>n['state']=='missing').toList();
      final models=(plan['models'] as List).where((n)=>n['state']=='missing').toList();
      final blocked=[...(plan['nodes'] as List).where((n)=>n['state']!='missing'),...(plan['models'] as List).where((n)=>n['state']!='missing'),...(plan['skipped'] as List)];
      if(nodes.isEmpty&&models.isEmpty){setState(()=>_status='新規取り込み候補なし。既存・競合・対象外 ${blocked.length} 件: ${blocked.take(10).map((n)=>"${n['id']??n['path']}: ${n['state']??n['reason']}").join(' / ')}');return;}
      final approved=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.ba6dc930a39aeac5')),content:SingleChildScrollView(child:SelectableText('最新試験セッション ${plan['session']}\nノードは元の公開配布物を指定版で再取得します。Androidの未実行Git clone要求も含まれます。Manager内でのローカル変更・pip・install.pyは移行しません。モデルはSHA-256を照合してコピーしますが、配布元の真正性は未検証です。既存ファイルは上書きしません。\n\n${nodes.map((n)=>"${n['repo']??n['id']} ${n['version']}${n['deferred520']==true?' (Git取得要求)':''}").join('\n')}\n${models.map((n)=>"${n['path']} (${n['size']} bytes)\nSHA-256: ${n['sha256']}").join('\n')}\n\n既存・競合・対象外 ${blocked.length} 件（取り込まない）\n${blocked.map((n)=>"${n['id']??n['path']}: ${n['state']??n['reason']}").join('\n')}')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.0b7ad0e0aff5808d')))]));
      if(!mounted)return;
      if(approved!=true){setState(()=>_status='Manager取り込み取消');return;}
      setState(()=>_status='正規ノード再取得・モデル取り込み中');
      final result=await service.registryJob485('manager_stage',{'session':plan['session'],'nodes':nodes,'models':models,'approved':true});
      if(mounted)setState(()=>_status='Manager取り込み: ノード ${(result['acquired'] as List).length} 件、モデル ${(result['models'] as List).length} 件、保留 ${(result['errors'] as List).length} 件。${result['dependency_error']??''} ${result['errors']}（実行には別途承認が必要）');
    }catch(e){if(mounted)setState(()=>_status='Manager取り込み保留: $e');}
    finally{if(mounted)setState((){_busy=false;_importing490=false;});}
  }
  @override Widget build(BuildContext context)=>ListenableBuilder(listenable:comfyUpstream479,builder:(context,_){
    final service=comfyUpstream479;
    final viewUri=_view,viewGeneration=_generation;
    bool currentView()=>mounted&&_view==viewUri&&_generation==viewGeneration&&_parkState522=="active";
    final controls=<Widget>[
      Wrap(spacing:8,crossAxisAlignment:WrapCrossAlignment.center,children:[ Text(avsMessage822(context,'gui.f40a3bbf9a4449ab')),DropdownButton<String>(value:service.gpuDevice527,items:service.gpuChoices527.map((v)=>DropdownMenuItem(value:v,child:Text(v=='mps'?'Metal (MPS)':v=='vulkan'?'Vulkan（上流対応時のみ）':v.toUpperCase()))).toList(),onChanged:_busy||_view!=null||service.busy||service.backendRunning483?null:(v){if(v!=null)unawaited(service.selectGpu527(v,context));})]),
      Wrap(spacing:8,crossAxisAlignment:WrapCrossAlignment.center,children:[
        TextButton.icon(onPressed:!_busy&&_host==null&&_backend==null&&_mobile==null&&!service.busy&&!service.backendRunning483&&service.frontend!=null?()=>unawaited(_open()):null,icon:const Icon(Icons.web),label:Text(_webViewSupported?'公式GUIプレビュー':'公式GUI配信検査')),
        if(platform.comfyMobileSession533)TextButton.icon(onPressed:!_busy&&_host==null&&_backend==null&&_mobile==null&&!service.busy&&!service.backendRunning483&&service.frontend!=null&&bundledWorkflowAvailable?()=>unawaited(_openMobile508()):null,icon:const Icon(Icons.play_arrow),label:Text(platform.comfyInProcessSession533?'公式ComfyUIを起動（実験的）':'公式ComfyUIを起動')),
        if(platform.comfyInProcessSession533&&iosSessionConsumed521&&_mobile==null) Text(avsMessage822(context,'gui.be1713880f732365')),
        if(platform.comfyInProcessSession533&&_mobile!=null&&_view!=null&&!_managerView)TextButton.icon(onPressed:_busy?null:()=>unawaited(_togglePark522()),icon:Icon(_parkState522=='parked'?Icons.play_arrow:Icons.pause),label:Text(_parkState522=='parked'?'再開':_parkState522=='active'?'休止（モデル解放）':'休止状態を確認')),
        if(platform.comfyMobileSession533)TextButton.icon(onPressed:bundledWorkflowAvailable&&!_busy&&_host==null&&_backend==null&&_mobile==null&&!service.busy&&!service.backendRunning483&&service.frontend!=null&&service.registryEnabled517.isNotEmpty&&service.registryDependencies485?['registry_sha513']!=null?()=>unawaited(_openMobile508(registry:true)):null,icon:const Icon(Icons.extension),label: Text(avsMessage822(context,'gui.eadb717d265b0dd8'))),
        if(platform.comfyMobileSession533)TextButton.icon(onPressed:bundledWorkflowAvailable&&!_busy&&_host==null&&_backend==null&&_mobile==null&&!service.busy&&!service.backendRunning483&&service.frontend!=null&&service.managerDependencies489?['manager515']==true?()=>unawaited(_openMobile508(manager:true)):null,icon:const Icon(Icons.settings),label:Text(service.managerDependencies489?['registry_sha513']!=null?'公式Manager＋有効ノード試験起動':'公式Manager試験起動')),
        if(privateWorkflowSupported)TextButton.icon(onPressed:!_busy&&_host==null&&_backend==null&&_mobile==null&&!service.busy&&!service.backendRunning483&&service.frontend!=null&&service.dependencies484!=null?()=>unawaited(_openBackend()):null,icon:const Icon(Icons.play_arrow),label: Text(avsMessage822(context,'gui.e8bfb30ed21d2a68'))),
        if(privateWorkflowSupported)TextButton.icon(onPressed:!_busy&&_host==null&&_backend==null&&_mobile==null&&!service.busy&&!service.backendRunning483&&service.frontend!=null&&service.registryDependencies485!=null&&service.registryEnabled517.isNotEmpty?()=>unawaited(_openBackend(registry:true)):null,icon:const Icon(Icons.extension),label: Text(avsMessage822(context,'gui.eadb717d265b0dd8'))),
        if(privateWorkflowSupported)TextButton.icon(onPressed:!_busy&&_host==null&&_backend==null&&_mobile==null&&!service.busy&&!service.backendRunning483&&service.managerDependencies489!=null?()=>unawaited(_openBackend(manager:true)):null,icon:const Icon(Icons.settings),label:Text(service.managerDependencies489?['manager_registry525']==true?'公式Manager＋ノード試験起動':'公式Manager試験起動')),
        if(privateWorkflowSupported||(platform.comfyMobileManagerImport533&&service.mobileRegistry512))TextButton.icon(onPressed:!_busy&&_host==null&&_backend==null&&_mobile==null&&!service.busy&&!service.backendRunning483?()=>unawaited(_importManager490()):null,icon:const Icon(Icons.move_to_inbox),label: Text(avsMessage822(context,'gui.0a0500624be2de9e'))),
        if((_busy&&!_importing490)||_host!=null||_backend!=null||_mobile!=null)TextButton.icon(onPressed:()=>unawaited(_stop()),icon:const Icon(Icons.close),label: Text(avsMessage822(context,'gui.603bc62f3f34e958'))),
      ]),
      if(_busy)const LinearProgressIndicator(),
      Text(_status),
      if((platform.comfyMobileSession533)&&!_busy&&_mobile==null&&!service.backendRunning483)const ComfyArchivePanel511(),
    ];
    final history=<Widget>[
      if(_view!=null&&_mobile!=null)ComfyOutputPanel510(key:ValueKey(_generation),running:()=>_mobile?.running==true&&_parkState522=="active",outputRoot:()=>_mobile?.outputRoot510,uri:_view!),
      if(_view!=null&&_backend?.outputUri528!=null)ComfyOutputPanel510(key:ValueKey(_generation),running:()=>_backend?.running==true,outputRoot:()=>_backend?.outputRoot528,uri:_backend!.outputUri528!),
    ];
    final webview=_view==null?null:IgnorePointer(ignoring:platform.comfyInProcessSession533&&_parkState522!='active',child:ComfyWebView491(
        key:ValueKey('$_generation:${_view!}'),uri:_view!,
        onLoaded:(){if(currentView())setState(()=>_status=_mobile!=null?(_managerView?'公式Manager専用API応答確認・ページ読込完了（導入・推論未検証）':'公式GUIページ読込完了・API/WS接続検査済み（演算器: ${comfyUpstream479.gpuDevice527}・実モデル未検証）'):_backend==null?'公式GUIページ読込完了（API・推論未接続。初期化は未保証）':_managerView?'公式Managerページ読込完了・専用API応答確認（導入・推論未検証）':'公式GUIページ読込完了・API/WS接続検査済み（推論未検証）');},
        onError:(error){if(currentView())setState(()=>_status='内蔵WebViewエラー: $error');},
      ));
    if(!widget.fillWorkspace)return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[...controls,...history,if(webview!=null)SizedBox(height:widget.height,child:webview)]);
    if(webview==null)return ListView(padding:const EdgeInsets.all(12),children:[
      Text(avsMessage822(context,'gui.5462af2b3925deb8'),style:Theme.of(context).textTheme.titleLarge),
       Text(avsMessage822(context,'gui.da833aef64bb4014')),
      ...controls,
    ]);
    // The official application draws its own graph, menus, Run and queue.
    // Keep the native WebView in the same keyed subtree while history opens.
    return Column(children:[
      Material(color:Theme.of(context).colorScheme.surfaceContainer,child:SizedBox(height:44,child:Row(children:[
        const SizedBox(width:8),Expanded(child:Tooltip(message:_status,child:Text(_status,maxLines:1,overflow:TextOverflow.ellipsis))),
        if(platform.comfyInProcessSession533&&_mobile!=null&&!_managerView)IconButton(tooltip:_parkState522=='parked'?'再開':'休止 / 状態確認',onPressed:_busy?null:()=>unawaited(_togglePark522()),icon:Icon(_parkState522=='parked'?Icons.play_arrow:Icons.pause)),
        if(history.isNotEmpty)IconButton(tooltip:avsMessage822(context,'gui.e6f1cdd15d80a9d5'),isSelected:_history557,onPressed:()=>setState(()=>_history557=!_history557),icon:const Icon(Icons.photo_library_outlined)),
        IconButton(tooltip:avsMessage822(context,'gui.ace4e9a697062239'),onPressed:_importing490?null:()=>unawaited(_stop()),icon:const Icon(Icons.close)),
      ]))),
      if(_busy)const LinearProgressIndicator(minHeight:2),
      Expanded(child:LayoutBuilder(builder:(context,bounds)=>Row(children:[
        Expanded(child:webview),
        if(history.isNotEmpty)Visibility(visible:_history557,maintainState:true,child:SizedBox(width:(bounds.maxWidth*.44).clamp(0.0,320.0).toDouble(),child:Material(color:Theme.of(context).colorScheme.surfaceContainer,child:ListView(padding:const EdgeInsets.all(6),children:history)))),
      ]))),
    ]);
  });
}
