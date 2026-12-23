import 'avs_language822.dart';
import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'platform/native_library.dart' as platform;
import 'comfy_upstream479.dart';
import 'environment_tasks.dart';
import 'comfy_frontend481.dart';
import 'comfy_frontend_host482.dart';
import 'embedded_ai_runtime.dart';
import 'environment_embedded_python.dart';

// One coordinator for every workspace/dock, independent of project lifetime.
final comfyUpstream479=ComfyUpstreamService479();
class ComfyUpstreamService479 extends ChangeNotifier with WidgetsBindingObserver {
  bool backendRunning483=false;
  String gpuDevice527='cpu';
  bool get cuda527=>gpuDevice527=='cuda';
  List<String> get gpuChoices527=>platform.comfyGpuChoices543;
  Future<void> selectGpu527(String value,BuildContext context)async{
    if(!initialized||_root==null||busy||backendRunning483||!gpuChoices527.contains(value)||value==gpuDevice527)return;
    final previous=gpuDevice527,oldBase=dependencies484,oldRegistry=registryDependencies485,oldManager=managerDependencies489;
    busy=true;notifyListeners();
    try{
      if(value=='cuda'){
        if(!await privateWorkflowPresent()&&(!context.mounted||!await setupPrivateWorkflow(context)))return;
        if(await privateTorchLock(cuda527:true)==null&&(!context.mounted||!await setupPrivateTorch(context,cuda527:true)))return;
      }
      if(!context.mounted)return;
      gpuDevice527=value;
      if((previous=='cuda')!=cuda527){
        dependencies484=null;registryDependencies485=null;managerDependencies489=null;
        await _prepareDependencies484();
        if(dependencies484==null)throw StateError('GPU依存候補未準備');
        await _restoreRegistryDependencies486();
        if(registryEnabled517.isNotEmpty&&registryDependencies485==null)await _prepareDesktopRegistry526();
        if(managerAutomatic489){await _prepareManager489();if(managerDependencies489==null)throw StateError('Manager依存候補未準備');}
      }
      await _saveGpu528(value);
    }catch(e){gpuDevice527=previous;dependencies484=oldBase;registryDependencies485=oldRegistry;managerDependencies489=oldManager;dependencyStatus484='演算器切替失敗・旧候補を復元: $e';}
    finally{busy=false;notifyListeners();}
  }
  Future<void> _saveGpu528(String value)async{
    final target=File('${_root!.path}/gpu-device528.json');
    final temp=File('${target.path}.${DateTime.now().microsecondsSinceEpoch}.tmp');
    try{await temp.writeAsString(jsonEncode({'schema':1,'device':value}),flush:true);await temp.rename(target.path);}
    finally{if(await temp.exists())await temp.delete();}
  }
  Future<void> _restoreGpu528()async{
    try{
      final file=File('${_root!.path}/gpu-device528.json');
      if(await FileSystemEntity.type(file.path,followLinks:false)!=FileSystemEntityType.file||await file.length()>256)return;
      final value=jsonDecode(await file.readAsString());
      if(value is! Map||value['schema']!=1||value['device'] is! String||!gpuChoices527.contains(value['device']))return;
      final device=value['device'] as String;
      gpuDevice527=device;
      if(device=='cuda'&&await privateTorchLock(cuda527:true)==null)dependencyStatus484='保存されたCUDA環境を再検査できません。一括導入・更新が必要です';
    }catch(e){dependencyStatus484='保存演算器の復元失敗（CPU初期設定・起動承認が必要）: $e';}
  }
  bool automatic=true,busy=false,initialized=false,_started=false,_foreground=true;
  String status='公式ソースの更新確認前';
  ComfyRelease479? staged;
  Map<String,dynamic>? prepared;
  String preparationStatus='展開・検査前';
  Map<String,dynamic>? dependencyPlan,frontend;
  String frontendStatus='公式GUI資産取得前';
  String dependencyStatus484='公式依存環境準備前';
  Map<String,dynamic>? dependencies484,managerDependencies489,mobileDependencies492,mobileStaged493,mobileNative494;
  String nativeStatus494='モバイルネイティブ依存候補未確認';
  Map<String,dynamic>? mobileProbe496;
  String mobileProbeStatus496='ネイティブimport・Tensor演算未検査';
  String mobileBackendStatus507='モバイル公式バックエンド未検査';
  String mobileTransport492='アプリ内CPython通信未検査';
  bool managerAutomatic489=false;
  String managerStatus489='公式Manager試験環境未準備';
  String registryStatus485='Registry 取得候補未確認';
  List<Map<String,dynamic>> registryNodes485=[];
  Set<String> registryDisabled517={};
  List<Map<String,dynamic>> get registryEnabled517=>registryNodes485.where((n)=>!registryDisabled517.contains(n['id'].toString().toLowerCase())).toList();
  Map<String,dynamic>? registryDependencies485;
  Timer? _timer;
  DateTime? _lastAttempt;
  Directory? _root;
  Future<void> start()async{
    if(_started)return;_started=true;
    WidgetsBinding.instance.addObserver(this);
    try{
      _root=Directory('${(await platform.applicationDataRoot()).path}/ai-runtime/comfy-upstream-v1');
      await _root!.create(recursive:true);
      await _restoreGpu528();
      automatic=!await File('${_root!.path}/auto-disabled').exists();
      managerAutomatic489=await File('${_root!.path}/manager-auto489').exists();
      final transport=GithubComfyTransport479();
      try{staged=await ComfySourceStore479(_root!,transport).cached();}finally{transport.close();}
      if(staged!=null)status='取得済み ${staged!.tag}（実行環境未接続）';
      initialized=true;notifyListeners();
      _timer=Timer.periodic(const Duration(minutes:30),(_)=>unawaited(check()));
      unawaited(check());
    }catch(e){status='更新管理の初期化失敗: $e';notifyListeners();}
  }
  @override void didChangeAppLifecycleState(AppLifecycleState state){
    _foreground=state==AppLifecycleState.resumed;
    if(_foreground)unawaited(check());
  }
  Future<void> setAutomatic(bool value)async{
    if(!initialized||busy||backendRunning483)return;
    try{
      final marker=File('${_root!.path}/auto-disabled');
      if(value){if(await marker.exists())await marker.delete();}else{await marker.writeAsString('disabled',flush:true);}
      automatic=value;notifyListeners();if(value)unawaited(check(force:true));
    }catch(e){status='自動更新設定の保存失敗: $e';notifyListeners();}
  }
  Future<void> check({bool force=false})async{
    if(!initialized||busy||backendRunning483||(!force&&(!automatic||!_foreground)))return;
    final now=DateTime.now();
    if(!force&&_lastAttempt!=null&&now.difference(_lastAttempt!)<const Duration(minutes:30))return;
    _lastAttempt=now;busy=true;notifyListeners();
    final transport=GithubComfyTransport479();
    try{
      staged=await ComfySourceStore479(_root!,transport).refresh((s){status=s;notifyListeners();});
      if(mobileDependencies492?['commit']!=staged!.commit){mobileDependencies492=null;mobileStaged493=null;mobileNative494=null;mobileProbe496=null;}
      if(registryDependencies485?['commit']!=staged!.commit)registryDependencies485=null;
      if(managerDependencies489?['commit']!=staged!.commit)managerDependencies489=null;
      status='取得済み ${staged!.tag}（実行環境未接続）';
    }catch(e){status='更新確認失敗（旧ソース保持）: $e';}
    finally{transport.close();}
    try{await _prepare();await _prepareFrontend();await _prepareDependencies484();if(automatic)await _refreshRegistry485();if(managerAutomatic489)await _prepareManager489();}finally{busy=false;notifyListeners();}
  }
  Future<void> prepareCurrent({bool forceDependencies=false})async{
    if(!initialized||busy||backendRunning483||staged==null)return;
    busy=true;notifyListeners();
    try{await _prepare(force:true);await _prepareFrontend();await _prepareDependencies484(force:forceDependencies);}finally{busy=false;notifyListeners();}
  }
  Future<void> _prepare({bool force=false})async{
    final release=staged;if(release==null)return;
    if(!force&&prepared?['commit']==release.commit)return;
    preparationStatus='公式ソースの展開・構文検査中';notifyListeners();
    try{
      final Map<String,dynamic> result;
      if(privateWorkflowSupported){
        if(!await privateWorkflowPresent())throw StateError('内蔵CPythonの導入・再構築が必要です');
        result=await PrivateWorkflowJob().run({'op':'comfy_source_prepare480','commit':release.commit});
      }else if(bundledWorkflowAvailable){
        result=await prepareBundledComfySource480(_root!,release.commit);
      }else{throw StateError('同梱CPython未接続');}
      if(result['commit']!=release.commit||result['syntax_checked']!=true||result['executed']!=false||result['runtime_ready']!=false||result['requirements'] is! List||result['frontend'] is! List||result['files'] is! int)throw StateError('展開検査結果不一致');
      prepared=result;
      preparationStatus='${release.tag} 展開・構文検査済み（推論未接続）';
    }catch(e){preparationStatus='展開・検査保留（旧ソース保持）: $e';}
    notifyListeners();
  }
  Future<Map<String,dynamic>> _frontendJob(Map<String,dynamic> request)async{
    if(privateWorkflowSupported)return PrivateWorkflowJob().run(request);
    if(bundledWorkflowAvailable)return runBundledComfyFrontend481(_root!,request);
    throw StateError('内蔵CPython未接続');
  }
  // Revalidate the exact displayed candidate before opening a short-lived local host.
  Future<ComfyFrontendHost482> openFrontendPreview482()async{
    final root=_root,release=staged,selected=frontend;
    if(root==null||release==null||selected==null||busy||prepared?['commit']!=release.commit)throw StateError('公式GUI資産の準備が必要です');
    busy=true;notifyListeners();
    try{
      final receipt=await _frontendJob({'op':'comfy_frontend_serve482','commit':release.commit});
      if(receipt['commit']!=release.commit||receipt['version']!=selected['version']||receipt['wheel_sha256']!=selected['wheel_sha256'])throw StateError('公式GUI配信対象不一致');
      return await ComfyFrontendHost482.start(root,receipt);
    }finally{busy=false;notifyListeners();}
  }
  Future<Map<String,dynamic>> _assetIdentity484({bool whileBusy=false,bool mobile492=false})async{
    final root=_root,release=staged,selected=frontend;
    if((!privateWorkflowSupported&&!(mobile492&&bundledWorkflowAvailable))||root==null||release==null||selected==null||(!whileBusy&&busy)||backendRunning483||prepared?['commit']!=release.commit)throw StateError('公式ソース・GUIの準備が必要です');
    final receipt=File('${root.path}/${release.commit}/receipt.json');
    if(await FileSystemEntity.type(receipt.path,followLinks:false)!=FileSystemEntityType.file||await receipt.length()>8192)throw StateError('公式ソース記録不正');
    final record=jsonDecode(await receipt.readAsString());
    final hash=record['sha256'],wheel=selected['wheel_sha256'];
    if(record['commit']!=release.commit||hash is! String||wheel is! String||!RegExp(r'^[a-f0-9]{64}$').hasMatch(hash)||!RegExp(r'^[a-f0-9]{64}$').hasMatch(wheel))throw StateError('公式ソース記録不一致');
    return {'commit':release.commit,'source_sha256':hash,'wheel_sha256':wheel,if(cuda527&&!mobile492)'torch_profile527':'cu128'};
  }
  Future<Map<String,dynamic>> backendApproval483({bool registry=false,bool manager=false})async{
    final request=await _assetIdentity484();
    final dependency=manager?managerDependencies489:registry?registryDependencies485:dependencies484;
    if(dependency==null||dependency['commit']!=request['commit']||dependency['dependency_id'] is! String)throw StateError('公式依存環境の一括導入が必要です');
    final combined=manager&&dependency['manager_registry525']==true;
    if(manager&&(combined!=registryEnabled517.isNotEmpty||registry&&!combined))throw StateError('Manager統合依存セットの更新が必要です');
    if(registry||combined){
      if(registryEnabled517.isEmpty||jsonEncode(dependency['nodes'])!=jsonEncode(registryEnabled517))throw StateError('カスタムノード依存セットの更新が必要です');
      return {...request,'dependency_id':dependency['dependency_id'],'registry_nodes486':registryEnabled517.map((n)=>Map<String,dynamic>.from(n)).toList(),if(combined)'manager489':true,if(combined)'manager_registry525':true,if(manager)'manager_shared_models526':true};
    }
    return {...request,'dependency_id':dependency['dependency_id'],if(manager)'manager489':true,if(manager)'manager_shared_models526':true};
  }
  Future<void> reviewManagerPip519(BuildContext context)async{
    if(!platform.embeddedWorkflowAndroid537||!initialized||busy||backendRunning483||_root==null||frontend==null)return;
    busy=true;notifyListeners();
    try{
      final identity=await _assetIdentity484(whileBusy:true,mobile492:true);
      final plan=await runMobileRegistry512(_root!,{...identity,'op':'comfy_registry_manager_pip_plan519'});
      final pending=List<String>.from(plan['requirements'] as List),existing=List<String>.from(plan['existing'] as List);
      if(!context.mounted)return;
      final action=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(
        title: Text(avsMessage822(context,'gui.d7a1511ad533d0b8')),
        content:SingleChildScrollView(child:SelectableText(avsFormat822(context,'format.978c991fd80a05ae',{'v1': (pending.isEmpty?avsMessage822(context,'gui.bedc69ee35839f3c'):pending.join("\n")).toString(), 'v2': (existing.isEmpty?avsMessage822(context,'gui.bedc69ee35839f3c'):existing.join("\n")).toString()}))),
        actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.603bc62f3f34e958'))),
          if(existing.isNotEmpty)TextButton(onPressed:()=>Navigator.pop(ctx,'reset'),child: Text(avsMessage822(context,'gui.be9f63f3cd061cce'))),
          if(pending.isNotEmpty)FilledButton(onPressed:()=>Navigator.pop(ctx,'apply'),child: Text(avsMessage822(context,'gui.6f6c3de838b2df75')))]));
      if(action==null)return;
      final result=await runMobileRegistry512(_root!,{...identity,'op':action=='reset'?'comfy_registry_manager_pip_reset519':'comfy_registry_manager_pip_apply519','approved':true,'session':plan['session'],'requirements':action=='reset'?existing:pending});
      if(result['executed']!=false||result['runtime_ready']!=false)throw StateError('Manager追加依存応答不一致');
      await _prepareManager489(force:true);
    }catch(e){managerStatus489='Manager追加依存の準備保留: $e';}
    finally{busy=false;notifyListeners();}
  }
  Future<void> setupManager489()async{
    if(!initialized||busy||backendRunning483||(!privateTorchSupported&&!bundledWorkflowAvailable)||staged==null)return;
    busy=true;notifyListeners();
    try{
      await File('${_root!.path}/manager-auto489').writeAsString('enabled',flush:true);
      managerAutomatic489=true;
      await _prepareManager489(force:true);
    }catch(e){managerStatus489='公式Manager準備保留: $e';}
    finally{busy=false;notifyListeners();}
  }
  Future<void> _prepareManager489({bool force=false})async{
    managerDependencies489=null;
    if(!privateTorchSupported){
      if(!bundledWorkflowAvailable||staged==null||frontend==null)return;
      managerStatus489='モバイル公式Manager依存の取得・検査中';notifyListeners();
      try{
        _registryList485(await runMobileRegistry512(_root!,{'op':'comfy_registry_list485'}));
        await _stageMobileNative494(await _assetIdentity484(whileBusy:true,mobile492:true),force:force,manager:true,registry:registryEnabled517.isNotEmpty);
        final row=managerDependencies489;
        managerStatus489='公式Manager${row?['registry_sha513']!=null?"＋有効ノード":"単独"}候補 ${row?['packages']} 件 / 未解決 ${(row?['blockers'] as List?)?.length??0} 件（実機未検証）';
      }catch(e){managerStatus489='モバイル公式Manager準備保留: $e';}
      notifyListeners();return;
    }
    managerStatus489='公式Manager依存の取得・検査中';notifyListeners();
    try{
      final request=await _assetIdentity484(whileBusy:true);
      _registryList485(await PrivateWorkflowJob().run({'op':'comfy_registry_list485'}));
      final combined=registryEnabled517.isNotEmpty;
      final result=await PrivateWorkflowJob().run({...request,'op':combined?'comfy_registry_dependencies485':'comfy_dependencies_stage484','manager489':true,'force':force});
      if(combined&&(result['manager_registry525']!=true||jsonEncode(result['nodes'])!=jsonEncode(registryEnabled517)))throw StateError('Manager＋ノード依存結果不一致');
      if(result['commit']!=request['commit']||result['dependency_id'] is! String||!RegExp(r'^[a-f0-9]{64}$').hasMatch(result['dependency_id'])||result['packages'] is! int||result['executed']!=false||result['runtime_ready']!=false)throw StateError('Manager依存結果不一致');
      managerDependencies489=result;
      managerStatus489='公式Manager${combined?"＋ノード":"単独"}依存 ${result['packages']} 件検査済み（試験起動前）';
    }catch(e){
      managerStatus489='公式Manager準備保留（旧キャッシュ保持）: $e';
      try{
        final request=await _assetIdentity484(whileBusy:true);
        final combined=registryEnabled517.isNotEmpty;
        final previous=await PrivateWorkflowJob().run({...request,'op':combined?'comfy_registry_status486':'comfy_dependencies_status484','manager489':true});
        if(combined&&(previous['manager_registry525']!=true||jsonEncode(previous['nodes'])!=jsonEncode(registryEnabled517)))throw StateError('Manager統合依存候補不一致');
        if(previous['commit']==request['commit']&&previous['dependency_id'] is String&&RegExp(r'^[a-f0-9]{64}$').hasMatch(previous['dependency_id'])&&previous['executed']==false&&previous['runtime_ready']==false){managerDependencies489=previous;managerStatus489+=' / 既存依存セットを再利用可能';}
      }catch(_){}
    }
    notifyListeners();
  }
  Future<void> stopManagerAuto489()async{
    if(busy||backendRunning483||_root==null)return;
    try{final marker=File('${_root!.path}/manager-auto489');if(await marker.exists())await marker.delete();managerAutomatic489=false;notifyListeners();}catch(e){managerStatus489='設定保存失敗: $e';notifyListeners();}
  }
  Future<void> setupOfficialEnvironment484(BuildContext context)async{
    if(!initialized||busy||backendRunning483||!privateTorchSupported||staged==null)return;
    busy=true;notifyListeners();
    try{
      // A changed bundled worker requires repair, not a needless replacement of
      // the already verified fixed PyTorch bundle or Registry/model stores.
      if(!await privateWorkflowPresent()){
        if(!context.mounted||!await setupPrivateWorkflow(context)){dependencyStatus484='内蔵Python更新保留';return;}
      }
      if(await privateTorchLock(cuda527:cuda527)==null){
        if(!context.mounted||!await setupPrivateTorch(context,cuda527:cuda527)){dependencyStatus484='内蔵Python・PyTorch導入保留';return;}
      }
      await _prepare(force:true);await _prepareFrontend();await _prepareDependencies484(force:true);
      _registryList485(await PrivateWorkflowJob().run({'op':'comfy_registry_list485'}));
      await _restoreRegistryDependencies486();
      if(registryEnabled517.isNotEmpty&&dependencies484!=null&&registryDependencies485==null){
        try{await _prepareDesktopRegistry526();}catch(e){registryStatus485='統合依存取得保留: $e';}
      }
      if(managerAutomatic489&&frontend!=null)await _prepareManager489();
    }catch(e){dependencyStatus484='公式実行環境更新保留: $e';}
    finally{busy=false;notifyListeners();}
  }
  Future<void> _stageMobileDependencies493(Map<String,dynamic> identity,{bool force=false,bool registry=false})async{
    final root=_root!;
    Future<Map<String,dynamic>> call(Map<String,dynamic> r)=>runBundledComfyDependencies493(root,{...identity,if(registry)'registry513':true,...r});
    void publish(Map<String,dynamic>? value){if(registry){registryDependencies485=value;}else{mobileStaged493=value;}}
    publish(null);
    try{
      final prior=await call({'op':'mobile_status493'});
      if(prior['id'] is String&&prior['commit']==identity['commit']&&prior['executed']==false&&prior['runtime_ready']==false&&prior['code_policy']=='data-only'){
        publish(prior);
        if(!force){dependencyStatus484='モバイル依存候補 ${prior['packages']} 件を再利用（コード未実行・公式推論未接続）';return;}
      }
    }catch(_){/* do not publish a changed cache */}
    final transport=ComfyFrontendTransport481();Directory? download;
    try{
      final snapshot=await call({'op':'mobile_context493'});
      final catalog=<String,dynamic>{},releases=<String,dynamic>{};Map<String,dynamic>? draft;
      for(var step=0;step<=128;step++){
        final result=await call({'op':'mobile_plan493','snapshot':snapshot,'catalog':catalog,'releases':releases});
        if(result['state']=='draft'){draft=result;break;}
        if(result['state']!='metadata'||step==128)throw StateError('モバイル依存探索上限');
        final name=result['name'] as String,version=result['version'] as String?;
        dependencyStatus484='モバイル依存探索: $name ${version??""}';notifyListeners();
        final raw=await transport.dependencyMetadata493(name,version);
        final parsed=await call({'op':'mobile_metadata493','name':name,'version':version,'raw':raw});
        if(version==null){if(catalog.containsKey(name))throw StateError('依存探索重複');catalog[name]=parsed['versions'];}
        else{final key='$name==$version';if(releases.containsKey(key))throw StateError('依存探索重複');releases[key]=parsed['release'];}
        if(utf8.encode(jsonEncode([catalog,releases])).length>4*1024*1024)throw StateError('依存情報容量上限');
      }
      if(draft==null)throw StateError('モバイル依存候補未確定');
      final plan=draft['plan'] as Map;
      download=await Directory('${root.path}/${identity['commit']}').createTemp('.mobile-download-');
      for(final item in plan['wheels'] as List){dependencyStatus484='モバイル依存取得: ${item['name']} ${item['version']}';notifyListeners();await transport.dependencyWheel493(item as Map,download);}
      final result=await call({'op':'mobile_stage493','id':draft['id'],'plan':plan,'catalog':catalog,'releases':releases,'stage':download.path.split(Platform.pathSeparator).last});
      if(result['id']!=draft['id']||result['commit']!=identity['commit']||result['executed']!=false||result['runtime_ready']!=false||result['code_policy']!='data-only')throw StateError('モバイル依存候補不一致');
      publish(result);
      dependencyStatus484='モバイル純Python候補 ${result['packages']} 件取得・展開検査済み（コード未実行・公式推論未接続）';
    }finally{transport.close();if(download!=null&&await download.exists())await download.delete(recursive:true);}
  }
  Future<void> _stageMobileNative494(Map<String,dynamic> identity,{bool force=false,bool registry=false,bool manager=false})async{
    final root=_root!;
    Future<Map<String,dynamic>> call(Map<String,dynamic> r)=>runBundledComfyClosure495(root,{...identity,if(registry)'registry513':true,if(manager)'manager515':true,if(manager&&registry)'manager_registry524':true,...r});
    void publish(Map<String,dynamic>? value){if(manager){managerDependencies489=value;}else if(registry){registryDependencies485=value;}else{mobileNative494=value;}}
    publish(null);if(!registry&&!manager)mobileProbe496=null;
    final transport=ComfyFrontendTransport481();Directory? download;
    try{
      final prior=await call({'op':'mobile_closure_status495'});
      if(prior['id'] is String&&prior['commit']==identity['commit']&&prior['executed']==false&&prior['runtime_ready']==false){
        publish(prior);
        if(!force&&(prior['blockers'] as List).isEmpty){nativeStatus494='モバイル統合依存候補を再利用（実行未接続）';return;}
      }
      final catalog=<String,dynamic>{},releases=<String,dynamic>{};Map<String,dynamic>? draft;
      for(var step=0;step<=512;step++){
        final result=await call({'op':'mobile_closure_plan495','catalog':catalog,'releases':releases});
        if(result['state']=='draft'){draft=result;break;}
        if(result['state']!='metadata'||step==512)throw StateError('モバイル統合依存探索上限');
        final name=result['name'] as String,version=result['version'] as String?;
        final key=version==null?name:'$name==$version';
        if((version==null?catalog:releases).containsKey(key))throw StateError('モバイル統合依存探索重複');
        nativeStatus494='モバイル統合依存探索: $key';if(registry)registryStatus485=nativeStatus494;notifyListeners();
        final raw=version==null?await transport.nativeMetadata494(name):await transport.dependencyMetadata493(name,version);
        final parsed=await call({'op':'mobile_closure_metadata495','name':name,'version':version,'raw':raw});
        if(version==null){catalog[key]=parsed['versions'];}else{releases[key]=parsed['release'];}
        if(utf8.encode(jsonEncode([catalog,releases])).length>8*1024*1024)throw StateError('モバイル統合依存情報容量上限');
      }
      if(draft==null)throw StateError('モバイル統合依存候補未確定');
      final plan=draft['plan'] as Map;
      download=await Directory('${root.path}/${identity['commit']}').createTemp('.native-download-');
      for(final row in plan['rows'] as List){if(row['state']=='signed-build-required')continue;final w=row['wheel'] as Map;nativeStatus494='モバイル依存取得: ${w['name']} ${w['version']}';if(registry)registryStatus485=nativeStatus494;notifyListeners();await transport.dependencyWheel493(w,download);}
      final result=await call({'op':'mobile_closure_stage495','id':draft['id'],'plan':plan,'catalog':catalog,'releases':releases,'stage':download.path.split(Platform.pathSeparator).last});
      if(result['id']!=draft['id']||result['commit']!=identity['commit']||result['executed']!=false||result['runtime_ready']!=false)throw StateError('モバイル統合依存候補不一致');
      publish(result);
      nativeStatus494='統合依存候補を検査・保存済み（未解決 ${(result['blockers'] as List).length} 件・実行未接続）';
    }catch(e){nativeStatus494='モバイル統合依存候補の取得・検査保留（旧候補保持）: $e';if(registry||manager)rethrow;}
    finally{transport.close();if(download!=null&&await download.exists())await download.delete(recursive:true);notifyListeners();}
  }
  Future<void> _prepareDependencies484({bool force=false})async{
    if(!privateTorchSupported){
      mobileDependencies492=null;
      if(!bundledWorkflowAvailable){dependencyStatus484='このOSの公式依存ライブラリ導入は未接続';return;}
      if(staged==null||frontend==null||prepared?['commit']!=staged?.commit){dependencyStatus484='モバイル公式ソース・GUIの準備待ち';return;}
      dependencyStatus484='同梱CPythonの公式依存を照合中';notifyListeners();
      try{
        final identity=await _assetIdentity484(whileBusy:true,mobile492:true);
        final result=await preflightBundledComfy492(_root!,identity);
        if(result['commit']!=identity['commit']||result['source_sha256']!=identity['source_sha256']||result['wheel_sha256']!=identity['wheel_sha256']||result['issues'] is! List||result['modules'] is! Map||result['executed']!=false||result['runtime_ready']!=false||result['code_policy']!='app-bundled-only')throw StateError('モバイル依存検査結果不一致');
        mobileDependencies492=result;
        dependencyStatus484='同梱依存照合: ${(result['issues'] as List).length} 件の不足・不一致';
        await _stageMobileDependencies493(identity,force:force);
        await _stageMobileNative494(identity,force:force);
      }catch(e){dependencyStatus484='モバイル依存取得・検査保留（旧候補保持）: $e';}
      notifyListeners();return;
    }
    final release=staged;
    if(release==null||prepared?['commit']!=release.commit||frontend==null){dependencies484=null;return;}
    if(dependencies484?['commit']!=release.commit)dependencies484=null;
    dependencyStatus484='公式依存環境の解決・取得・検査中';notifyListeners();
    try{
      final request=await _assetIdentity484(whileBusy:true);
      final result=await PrivateWorkflowJob().run({...request,'op':'comfy_dependencies_stage484','force':force});
      if(result['commit']!=release.commit||result['dependency_id'] is! String||!RegExp(r'^[a-f0-9]{64}$').hasMatch(result['dependency_id'])||result['packages'] is! int||result['executed']!=false||result['runtime_ready']!=false)throw StateError('公式依存検査結果不一致');
      dependencies484=result;
      dependencyStatus484='公式依存 ${result['packages']} パッケージ取得・メタデータ検査済み（推論未検証）';
    }catch(e){
      dependencyStatus484='公式依存導入保留（旧キャッシュ保持）: $e';dependencies484=null;
      // A failed re-resolution of the same release must not hide a still-valid old set.
      try{
        final request=await _assetIdentity484(whileBusy:true);
        final previous=await PrivateWorkflowJob().run({...request,'op':'comfy_dependencies_status484'});
        if(previous['commit']==release.commit&&previous['dependency_id'] is String&&previous['executed']==false&&previous['runtime_ready']==false){dependencies484=previous;dependencyStatus484+=' / 既存依存セットを再利用可能';}
      }catch(_){/* No valid old set for this release. */}
    }
    notifyListeners();
  }
  Future<void> nativeProbe496(BuildContext context)async{
    if(!initialized||busy||backendRunning483||!bundledWorkflowAvailable||mobileNative494==null)return;
    busy=true;mobileProbe496=null;mobileProbeStatus496='取得候補の再検査中';notifyListeners();
    try{
      final identity=await _assetIdentity484(whileBusy:true,mobile492:true);
      final plan=await planBundledComfyProbe496(_root!,identity);
      final approval=Map<String,dynamic>.from(plan['approval'] as Map);
      if(approval['id']!=mobileNative494?['id']||plan['executed']!=false)throw StateError('取得候補が変更されました');
      if(platform.embeddedWorkflowIos537){
        final lock=plan['ios_lock'];if(lock is! Map)throw StateError('iOS署名ビルド入力不正');
        await Clipboard.setData(ClipboardData(text:const JsonEncoder.withIndent('  ').convert(lock)));
        mobileProbeStatus496='iOS署名ビルド用lock JSONをコピーしました（実行コードは未導入）';return;
      }
      final modules=List<String>.from(approval['modules'] as List);
      if(modules.isEmpty)throw StateError('import可能なネイティブパッケージ候補なし');
      if(!context.mounted)return;
      final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
        title: Text(avsMessage822(context,'gui.0862446d08f4cb7f')),
        content:SingleChildScrollView(child:Text(avsFormat822(context,'format.69fc1e140f172de3',{'v1': (approval['id']).toString(), 'v2': (modules.join(', ')).toString(), 'v3': ((approval['blockers'] as List).length).toString()}))),
        actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.a2ec9c59d324d072')))]));
      if(yes!=true){mobileProbeStatus496='検査をキャンセル';return;}
      mobileProbeStatus496='別アプリプロセスでネイティブimport・Tensor演算検査中';notifyListeners();
      final result=await runBundledComfyProbe496(_root!,identity,approval);
      if(result['id']!=approval['id']||result['commit']!=identity['commit']||result['executed']!=true||result['runtime_ready']!=false||result['official_backend']!=false)throw StateError('ネイティブ検査結果不一致');
      final tensor=result['tensor497'];if(tensor is! Map||tensor['cpu_ok'] is! bool||tensor['devices'] is! List)throw StateError('Tensor検査結果不一致');
      mobileProbe496=result;
      mobileProbeStatus496='import検査終了: ${(result['imports'] as List).where((r)=>r['import_ok']==true).length}/${modules.length} / ネイティブ拡張 ${result['native_count']} 件 / CPU Tensor: ${tensor['cpu_ok']==true?'成功':'未成功'}（公式推論未検証）';
    }catch(e){mobileProbeStatus496='ネイティブ検査保留・失敗: $e';}
    finally{busy=false;notifyListeners();}
  }
  Future<void> probeApkTorch498(BuildContext context)async{
    if(!platform.embeddedWorkflowAndroid537||!initialized||busy||backendRunning483||!bundledWorkflowAvailable||_root==null)return;
    busy=true;mobileProbe496=null;mobileProbeStatus496='APK同梱PyTorchを確認中';notifyListeners();
    try{
      final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.7e850545f78d38bf')),content: Text(avsMessage822(context,'gui.d3537d5ec89bba38')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.856aa4f7581b7769')))]));
      if(yes!=true){mobileProbeStatus496='検査をキャンセル';return;}
      final result=await runBundledComfyProbe496(_root!,{}, {},apkTorch498:true);
      if(result['source']!='apk-wheelhouse498'||result['executed']!=true||result['runtime_ready']!=false||result['official_backend']!=false)throw StateError('APK検査結果不一致');
      mobileProbe496=result;mobileProbeStatus496='APK同梱PyTorch CPU Tensor: ${result['tensor497']?['cpu_ok']==true?'成功':'未成功'}（公式推論未検証）';
    }catch(e){mobileProbeStatus496='APK同梱PyTorch検査保留・失敗: $e';}
    finally{busy=false;notifyListeners();}
  }
  Future<void> probeIosTorch506Session(BuildContext context)async{
    if(!platform.embeddedWorkflowIos537||!initialized||busy||backendRunning483||!bundledWorkflowAvailable)return;
    busy=true;mobileProbe496=null;mobileProbeStatus496='iOS同梱PyTorchを確認中';notifyListeners();
    try{
      final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.939041a8622f004b')),content: Text(avsMessage822(context,'gui.358c6ad21d19607d')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.856aa4f7581b7769')))]));
      if(yes!=true){mobileProbeStatus496='検査をキャンセル';return;}
      final result=await probeIosTorch506();
      final tensor=result['tensor497'];
      if(result['source']!='ios-signed-wheelhouse506'||result['executed']!=true||result['runtime_ready']!=false||result['official_backend']!=false||tensor is! Map||tensor['cpu_ok'] is! bool||tensor['devices'] is! List)throw StateError('iOS検査結果不一致');
      mobileProbe496=result;mobileProbeStatus496='iOS同梱PyTorch CPU Tensor: ${tensor['cpu_ok']==true?'成功':'未成功'}（公式推論未検証）';
    }catch(e){mobileProbeStatus496='iOS同梱PyTorch検査保留・失敗: $e';}
    finally{busy=false;notifyListeners();}
  }
  Future<Map<String,dynamic>> mobileSessionApproval508({bool registry=false,bool manager=false})async{
    if(!(platform.embeddedWorkflowAndroid537||platform.embeddedWorkflowIos537)||!initialized||busy||backendRunning483||_root==null||!bundledWorkflowAvailable)throw StateError('モバイル公式実行環境が準備されていません');
    busy=true;notifyListeners();
    try{
      final managerRow=managerDependencies489;
      if(manager){registry=registryEnabled517.isNotEmpty;if(registry!=(managerRow?['registry_sha513']!=null))throw StateError('Manager＋有効ノード依存セットの再取得が必要です');}
      final managerRegistry=manager&&registry;
      if(manager&&(managerRow?['manager515']!=true||managerRow?['closure_receipt514'] is! String))throw StateError('公式Manager依存候補の準備が必要です');
      final combined=manager?managerRow:registryDependencies485;
      if(registry&&(combined==null||combined['registry_sha513'] is! String||registryEnabled517.isEmpty))throw StateError('公式＋ノード依存セットの準備が必要です');
      final mixed=registry&&combined?['registry_native514']==true;
      final identity={...await _assetIdentity484(whileBusy:true,mobile492:true),'pure_id':manager?null:registry?(mixed?null:combined!['id']):mobileStaged493?['id'],'shared_models509':!manager,'gpu_device527':gpuDevice527,if(manager)'manager_shared_models527':true,if(platform.embeddedWorkflowIos537)'ios_session521':true,if(manager)'manager515':true,if(managerRegistry)'manager_registry524':true,if(manager)'closure_id514':managerRow!['id'],if(manager)'closure_receipt514':managerRow!['closure_receipt514'],if(registry)'registry513':true,if(registry)'registry_sha513':combined!['registry_sha513'],if(mixed&&!manager)'closure_id514':combined!['id'],if(mixed&&!manager)'closure_receipt514':combined!['closure_receipt514']};
      final preflight=await preflightMobileBackend507(_root!,identity);
      final issues=preflight['issues'];
      if(issues is! List||preflight['executed']!=false)throw StateError('起動前検査応答不一致');
      if(issues.isNotEmpty)throw StateError('不足依存: ${issues.join(" / ")}');
      if(manager&&preflight['manager515']!=true)throw StateError('公式Manager起動前検査不一致');
      if(registry&&jsonEncode(preflight['registry_nodes513'])!=jsonEncode(registryEnabled517))throw StateError('取得済みノードが変更されました');
      return identity;
    }finally{busy=false;notifyListeners();}
  }
  Directory beginMobileSession508(Map<String,dynamic> identity){
    if(environmentTasks.active=='ai.comfy.library559'||environmentTasks.active==comfyModelsEnvironment478)throw StateError('モデル保管庫操作の終了後に起動してください');
    if(identity['gpu_device527']!=gpuDevice527||!(platform.embeddedWorkflowAndroid537||platform.embeddedWorkflowIos537)||!bundledWorkflowAvailable||busy||backendRunning483||_root==null||staged?.commit!=identity['commit']||frontend?['wheel_sha256']!=identity['wheel_sha256']||(identity['manager515']==true?(managerDependencies489?['manager515']!=true||managerDependencies489?['id']!=identity['closure_id514']||managerDependencies489?['closure_receipt514']!=identity['closure_receipt514']||managerDependencies489?['registry_sha513']!=identity['registry_sha513']):identity['registry513']==true?(registryDependencies485?['id']!=(identity['closure_id514']??identity['pure_id'])||registryDependencies485?['registry_sha513']!=identity['registry_sha513']||registryDependencies485?['closure_receipt514']!=identity['closure_receipt514']):mobileStaged493?['id']!=identity['pure_id']))throw StateError('公式候補が変更されました');
    backendRunning483=true;notifyListeners();return _root!;
  }
  Future<void> probeOfficialMobile507(BuildContext context)async{
    if(!initialized||busy||backendRunning483||!bundledWorkflowAvailable||_root==null)return;
    busy=true;mobileBackendStatus507='公式バックエンド起動前検査中';notifyListeners();
    try{
      final identity={...await _assetIdentity484(whileBusy:true,mobile492:true),'pure_id':mobileStaged493?['id']};
      final preflight=await preflightMobileBackend507(_root!,identity);
      final issues=preflight['issues'];
      if(issues is! List||preflight['executed']!=false)throw StateError('起動前検査応答不一致');
      if(issues.isNotEmpty){mobileBackendStatus507='不足依存: ${issues.join(" / ")}';return;}
      if(!platform.embeddedWorkflowAndroid537){mobileBackendStatus507='署名済み依存メタデータ検査成功（iOS公式起動未接続）';return;}
      if(!context.mounted)return;
      final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.aa177f131f4b3ada')),content:SelectableText(avsFormat822(context,'format.36a45bb79d9ca1cf',{'v1': (const JsonEncoder.withIndent("  ").convert(identity)).toString()})),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.856aa4f7581b7769')))]));
      if(yes!=true){mobileBackendStatus507='検査をキャンセル';return;}
      mobileBackendStatus507='公式バックエンド起動・HTTP/WebSocket検査中';notifyListeners();
      final value=await probeMobileBackend507(_root!,identity);
      mobileBackendStatus507='公式API・WebSocket試験成功（${value['nodes']} ノード、モデル推論未検証）';
    }catch(e){mobileBackendStatus507='公式バックエンド検査保留・失敗: $e';}
    finally{busy=false;notifyListeners();}
  }
  Future<void> probeMobileTransport492()async{
    if(!initialized||busy||backendRunning483||!bundledWorkflowAvailable)return;
    busy=true;mobileTransport492='同梱CPythonの内部HTTP開始・停止を検査中';notifyListeners();
    try{
      final result=await probeBundledComfyTransport492();
      if(result['http_verified']!=true||result['listener_closed']!=true||result['runtime_ready']!=false)throw StateError('内部通信検査不一致');
      mobileTransport492='同梱CPython内部HTTP通信・停止成功（公式API・推論未接続）';
    }catch(e){mobileTransport492='同梱CPython内部通信検査失敗: $e';}
    finally{busy=false;notifyListeners();}
  }
  bool get mobileRegistry512=>!privateWorkflowSupported&&bundledWorkflowAvailable&&(platform.embeddedWorkflowAndroid537||platform.embeddedWorkflowIos537);
  Future<void> _refreshRegistry485()async{
    if(mobileRegistry512&&_root!=null){
      try{
        final list=await runMobileRegistry512(_root!,{'op':'comfy_registry_list485'});_registryList485(list);
        if(registryNodes485.isNotEmpty){
          final result=await runMobileRegistry512(_root!,{'op':'comfy_registry_refresh485'});
          _registryList485(await runMobileRegistry512(_root!,{'op':'comfy_registry_list485'}));
          registryStatus485='取得候補 ${registryNodes485.length} 件（未実行） / 更新保留 ${(result['errors'] as List).length} 件';
          if(automatic&&frontend!=null&&registryEnabled517.isNotEmpty&&registryDependencies485==null){
            await _stageMobileNative494(await _assetIdentity484(whileBusy:true,mobile492:true),registry:true);
            registryStatus485+=' / 公式＋ノード依存 ${registryDependencies485?['packages']} 件・未実行';
          }
        }else{registryStatus485='取得候補 0 件';}
      }catch(e){registryStatus485='Registry更新保留（旧候補保持）: $e';}
      return;
    }
    if(!privateWorkflowSupported||!await privateWorkflowPresent())return;
    try{
      final result=await PrivateWorkflowJob().run({'op':'comfy_registry_refresh485'});
      if(result['executed']!=false)throw StateError('Registry更新結果不一致');
      final list=await PrivateWorkflowJob().run({'op':'comfy_registry_list485'});
      _registryList485(list);
      await _restoreRegistryDependencies486();
      final errors=result['errors'] as List;
      if(automatic&&registryEnabled517.isNotEmpty&&dependencies484!=null&&registryDependencies485==null){
        registryStatus485='更新候補の統合依存環境を自動取得中';notifyListeners();
        try{
          await _prepareDesktopRegistry526();
        }catch(e){errors.add({'id':'依存セット','error':'$e'});}
      }
      registryStatus485='取得候補 ${registryNodes485.length} 件 / 有効 ${registryEnabled517.length} 件 / 統合依存 ${registryDependencies485!=null?"準備済み":"未準備"} / 更新保留 ${errors.length} 件';
      if(errors.isNotEmpty)registryStatus485+=': ${errors.map((e)=>"${e['id']}: ${e['error']}").join(' / ')}';
    }catch(e){registryStatus485='Registry更新保留: $e';}
    notifyListeners();
  }
  Future<Map<String,dynamic>> _prepareDesktopRegistry526()async{
    if(registryEnabled517.isEmpty)throw StateError('有効なカスタムノードがありません');
    final identity=await _assetIdentity484(whileBusy:true);
    final ready=await PrivateWorkflowJob().run({...identity,'op':'comfy_registry_dependencies485'});
    if(ready['executed']!=false||ready['runtime_ready']!=false||ready['commit']!=identity['commit']||ready['dependency_id'] is! String||ready['packages'] is! int||jsonEncode(ready['nodes'])!=jsonEncode(registryEnabled517))throw StateError('Registry依存結果不一致');
    registryDependencies485=ready;
    registryStatus485='公式＋有効ノード依存 ${ready['packages']} 件検査済み（未実行）';
    return ready;
  }
  Future<void> _restoreRegistryDependencies486()async{
    registryDependencies485=null;
    if(registryEnabled517.isEmpty||dependencies484==null)return;
    try{
      final result=await PrivateWorkflowJob().run({...await _assetIdentity484(whileBusy:true),'op':'comfy_registry_status486'});
      if(result['commit']==staged?.commit&&result['executed']==false&&result['runtime_ready']==false&&result['dependency_id'] is String&&jsonEncode(result['nodes'])==jsonEncode(registryEnabled517))registryDependencies485=result;
    }catch(_){/* Changed/corrupt candidates require a fresh dependency acquisition. */}
  }
  void _registryList485(Map<String,dynamic> result){
    if(result['executed']!=false||result['nodes'] is! List)throw StateError('Registry一覧不一致');
    final next=(result['nodes'] as List).map((n)=>Map<String,dynamic>.from(n as Map)).toList();
    if(next.any((n)=>n['executed']!=false||n['runtime_ready']!=false||n['requirements'] is! List))throw StateError('Registry候補不一致');
    final raw=result['disabled517'];
    if(raw is! List||raw.any((v)=>v is! String))throw StateError('Registry選択状態不一致');
    final prior=jsonEncode(registryEnabled517);
    registryDisabled517=raw.cast<String>().toSet();
    registryNodes485=next;
    if(jsonEncode(registryEnabled517)!=prior){registryDependencies485=null;managerDependencies489=null;managerStatus489='有効ノード変更: Manager依存セットの再取得が必要です';}
  }
  Future<Map<String,dynamic>> registryJob485(String action,Map<String,dynamic> args)async{
    if(environmentTasks.active=='ai.comfy.library559'||environmentTasks.active==comfyModelsEnvironment478)throw StateError('モデル保管庫操作中');
    if(!initialized||busy||backendRunning483||(!privateWorkflowSupported&&!mobileRegistry512))throw StateError('内蔵CPython・更新状態を確認してください');
    if(!const ['search','stage','list','refresh','dependencies','workflow_plan','workflow_stage','github_plan','github_stage','manager_plan','manager_stage','selection'].contains(action))throw StateError('Registry操作不正');
    busy=true;notifyListeners();
    try{
      final request=<String,dynamic>{...args,'op':action=='selection'?'comfy_registry_selection517':action.startsWith('manager_')?'comfy_registry_${action}490':action.startsWith('github_')?'comfy_registry_${action}488':action.startsWith('workflow_')?'comfy_registry_${action}487':'comfy_registry_${action}485'};
      if(mobileRegistry512){
        if(_root==null)throw StateError('モバイル公式候補未準備');
        if(action.startsWith('manager_')&&!platform.embeddedWorkflowAndroid537)throw StateError('iOS公式Manager実行は未接続です');
        if(action=='dependencies'){
          if(registryEnabled517.isEmpty)throw StateError('有効なカスタムノードがありません');
          await _stageMobileNative494(await _assetIdentity484(whileBusy:true,mobile492:true),registry:true,force:true);
          final ready=registryDependencies485;if(ready==null)throw StateError('統合依存の準備失敗');
          registryStatus485='公式＋ノード依存 ${ready['packages']} 件 / 未解決 ${(ready['blockers'] as List).length} 件（未実行）';return ready;
        }
        Map<String,dynamic> result;
        if(action=='selection'){
          result=await runMobileRegistry512(_root!,{...args,'op':'comfy_registry_selection517'});
        }else if(action=='manager_plan'){
          result=await runMobileRegistry512(_root!,{...args,'op':'comfy_registry_manager_plan516'});
        }else if(action=='manager_stage'){
          if(args['approved']!=true||args['session'] is! String||args['nodes'] is! List||args['models'] is! List)throw StateError('Manager取り込み承認不正');
          final acquired=<dynamic>[],models=<dynamic>[],errors=<dynamic>[];
          for(final kind in ['node','model']){
            for(final row in args[kind=='node'?'nodes':'models'] as List){
              try{
                final value=await runMobileRegistry512(_root!,{'op':'comfy_registry_manager_item516','session':args['session'],'approved':true,'kind':kind,'item':row});
                if(value['kind']!=kind||value['executed']!=false||value['item'] is! Map)throw StateError('Manager取り込み応答不一致');
                (kind=='node'?acquired:models).add(value['item']);
              }catch(e){errors.add({'path':row is Map?(row['folder']??row['path']):'不正な候補','error':e.toString()});}
            }
          }
          result={'acquired':acquired,'models':models,'errors':errors,'executed':false,'runtime_ready':false};
        }else{result=await runMobileRegistry512(_root!,request);}
        if(result['executed']!=false)throw StateError('Registry応答不一致');
        if(const ['stage','refresh','list','workflow_stage','github_stage','manager_stage','selection'].contains(action)){
          _registryList485((action=='list'||action=='selection')?result:await runMobileRegistry512(_root!,{'op':'comfy_registry_list485'}));
          registryStatus485='取得候補 ${registryNodes485.length} 件 / 有効 ${registryEnabled517.length} 件（未実行）';
          if((const ['stage','refresh','workflow_stage','github_stage','selection'].contains(action)||(action=='manager_stage'&&(result['acquired'] as List).isNotEmpty))&&registryEnabled517.isNotEmpty&&frontend!=null){
            try{await _stageMobileNative494(await _assetIdentity484(whileBusy:true,mobile492:true),registry:true);result['dependency']=registryDependencies485;}
            catch(e){result['dependency_error']=e.toString();registryStatus485+=' / 依存取得保留: $e';}
          }
          if(managerAutomatic489&&managerDependencies489==null&&frontend!=null&&action!='list')await _prepareManager489();
          if(result['errors'] is List&&(result['errors'] as List).isNotEmpty)registryStatus485+=' / 更新・取得保留: ${result['errors']}';
        }
        return result;
      }
      if(action=='dependencies'){
        if(registryEnabled517.isEmpty)throw StateError('有効なカスタムノードがありません');
        request.addAll(await _assetIdentity484(whileBusy:true));
      }
      if((action=='workflow_stage'||action=='github_stage'||action=='manager_stage')&&dependencies484!=null){request.addAll(await _assetIdentity484(whileBusy:true));request['prepare_dependencies']=true;}
      final result=await PrivateWorkflowJob().run(request);
      if(result['executed']!=false)throw StateError('Registry応答不一致');
      if(action=='dependencies'){
        if(result['runtime_ready']!=false||result['dependency_id'] is! String||result['packages'] is! int||jsonEncode(result['nodes'])!=jsonEncode(registryEnabled517))throw StateError('Registry依存結果不一致');
        registryDependencies485=result;
      }
      if(action=='stage'||action=='refresh'||action=='list'||action=='workflow_stage'||action=='github_stage'||action=='manager_stage'||action=='selection'){
        _registryList485((action=='list'||action=='selection')?result:await PrivateWorkflowJob().run({'op':'comfy_registry_list485'}));
        await _restoreRegistryDependencies486();
        if(action=='selection'&&registryEnabled517.isNotEmpty&&dependencies484!=null&&registryDependencies485==null){
          try{
            await _prepareDesktopRegistry526();
          }catch(e){result['dependency_error']=e.toString();}
        }
        if(managerAutomatic489&&managerDependencies489==null&&frontend!=null&&action!='list')await _prepareManager489();
        registryStatus485='取得候補 ${registryNodes485.length} 件 / 有効 ${registryEnabled517.length} 件 / 統合依存 ${registryDependencies485!=null?'準備済み':'未準備'}';
        if(action=='refresh'&&(result['errors'] as List).isNotEmpty)registryStatus485+=' / 更新保留: ${result['errors']}';
        if((action=='workflow_stage'||action=='github_stage'||action=='manager_stage'||action=='selection')&&result['dependency_error']!=null)registryStatus485+=' / 依存取得保留: ${result['dependency_error']}';
      }
      return result;
    }catch(e){registryStatus485='Registry処理保留: $e';rethrow;}
    finally{busy=false;notifyListeners();}
  }
  bool beginBackend483(Map<String,dynamic> request){
    if(environmentTasks.active=='ai.comfy.library559'||environmentTasks.active==comfyModelsEnvironment478)return false;
    final registry=request.containsKey('registry_nodes486'),manager=request['manager489']==true;
    final dependency=manager?managerDependencies489:registry?registryDependencies485:dependencies484;
    if(manager&&(registry!=registryEnabled517.isNotEmpty||registry!=(dependency?['manager_registry525']==true)))return false;
    if(request['gpu_device527']!=gpuDevice527||(request['torch_profile527']=='cu128')!=cuda527||busy||backendRunning483||staged?.commit!=request['commit']||frontend?['wheel_sha256']!=request['wheel_sha256']||dependency?['dependency_id']!=request['dependency_id']|| (registry&&jsonEncode(request['registry_nodes486'])!=jsonEncode(registryEnabled517)))return false;
    backendRunning483=true;notifyListeners();return true;
  }
  void endBackend483(){backendRunning483=false;notifyListeners();}
  Future<void> _prepareFrontend()async{
    final release=staged;if(release==null||prepared?['commit']!=release.commit)return;
    frontendStatus='公式依存要求をOS・Python環境別に分類中';notifyListeners();
    Directory? stage;ComfyFrontendTransport481? transport;
    try{
      final plan=await _frontendJob({'op':'comfy_frontend_plan481','commit':release.commit});
      if(plan['commit']!=release.commit||plan['executed']!=false||plan['runtime_ready']!=false||plan['requirements'] is! List||plan['environment'] is! Map)throw StateError('公式依存計画不一致');
      dependencyPlan=plan;frontend=null;
      final version=plan['frontend_version'];
      if(version is! String){frontendStatus='公式GUIの固定版指定を解決できません';return;}
      if(plan['frontend'] is Map){frontend=Map<String,dynamic>.from(plan['frontend'] as Map);}
      else{
        frontendStatus='公式GUI $version を自動取得中';notifyListeners();
        final candidate=Directory('${_root!.path}/${release.commit}');
        stage=await candidate.createTemp('.frontend-download-');
        transport=ComfyFrontendTransport481();
        final file=await transport.download(version,stage);
        final result=await _frontendJob({'op':'comfy_frontend_stage481','commit':release.commit,'stage':stage.path.split(Platform.pathSeparator).last,...file});
        if(result['commit']!=release.commit||result['version']!=version||result['executed']!=false||result['wheel_sha256']!=file['sha256']||result['files'] is! int)throw StateError('公式GUI検査結果不一致');
        frontend=result;
      }
      frontendStatus='公式GUI $version 資産 ${frontend!['files']} ファイル検査済み（表示・推論未接続）';
    }catch(e){frontendStatus='公式GUI取得・検査保留（既存資産保持）: $e';}
    finally{transport?.close();try{if(stage!=null&&await stage.exists())await stage.delete(recursive:true);}catch(e){frontendStatus+=' / 一時ファイル削除失敗: $e';}notifyListeners();}
  }
  @override void dispose(){_timer?.cancel();if(_started)WidgetsBinding.instance.removeObserver(this);super.dispose();}
}
class ComfyUpstreamControl479 extends StatelessWidget {
  const ComfyUpstreamControl479({super.key});
  @override Widget build(BuildContext context)=>ListenableBuilder(listenable:comfyUpstream479,builder:(context,_){
    final u=comfyUpstream479;
    return ExpansionTile(title: Text(avsMessage822(context,'gui.b21709db755e90f0')),subtitle:Text(u.staged==null?avsMessage822(context,'gui.878d5ff88f90988a'): avsFormat822(context,'format.47fb3dc23ab30345',{'v1': (u.staged!.tag).toString()})),children:[
      SwitchListTile(title: Text(avsMessage822(context,'gui.0c88a96a0258c6a2')),subtitle: Text(avsMessage822(context,'gui.d187c23e88b95b79')),value:u.automatic,onChanged:u.initialized&&!u.busy&&!u.backendRunning483?(v)=>unawaited(u.setAutomatic(v)):null),
      if(u.busy)const LinearProgressIndicator(),
      Text(u.status),
      TextButton.icon(onPressed:u.initialized&&!u.busy&&!u.backendRunning483?()=>unawaited(u.check(force:true)):null,icon:const Icon(Icons.refresh),label: Text(avsMessage822(context,'gui.6bb3225eb6d3809f'))),
      Text(u.preparationStatus),
      if(u.prepared!=null)...[
        Text(avsFormat822(context,'format.f6b2f3b355ec532c',{'v1': (u.prepared!['commit']).toString()})),
        Text(avsFormat822(context,'format.2cfd32c7021d7b86',{'v1': (u.prepared!['files']).toString(), 'v2': ((u.prepared!['requirements'] as List).length).toString()})),
        for(final frontend in u.prepared!['frontend'] as List)Text('$frontend'),
        ExpansionTile(title: Text(avsMessage822(context,'gui.5f46a0f1dfb2c9c6')),children:[SelectableText((u.prepared!['requirements'] as List).join('\n'))]),
      ],
      TextButton.icon(onPressed:u.initialized&&!u.busy&&!u.backendRunning483&&u.staged!=null?()=>unawaited(u.prepareCurrent()):null,icon:const Icon(Icons.fact_check),label: Text(avsMessage822(context,'gui.648c70fe033526c5'))),
      Text(u.frontendStatus),
      if(u.dependencyPlan!=null)...[
        Text(avsFormat822(context,'format.c682c878472d622c',{'v1': (u.dependencyPlan!['commit']).toString(), 'v2': (u.dependencyPlan!['environment']['sys_platform']).toString(), 'v3': (u.dependencyPlan!['environment']['python_full_version']).toString()})),
        ExpansionTile(title: Text(avsMessage822(context,'gui.f9fccce6dd8ee67d')),children:[SelectableText((u.dependencyPlan!['requirements'] as List).map((r)=>"${r['state']}: ${r['raw']}").join('\n'))]),
      ],
      Text(u.dependencyStatus484),
      if(bundledWorkflowAvailable)...[
        Text(u.mobileTransport492),
        Text(u.mobileBackendStatus507),
        TextButton.icon(onPressed:u.initialized&&!u.busy&&!u.backendRunning483&&u.frontend!=null?()=>unawaited(u.probeOfficialMobile507(context)):null,icon:const Icon(Icons.fact_check),label:Text(platform.embeddedWorkflowIos537?avsMessage822(context,'gui.7f7da159c9e52a74'):avsMessage822(context,'gui.ddfdc66092f47455'))),
        TextButton.icon(onPressed:u.initialized&&!u.busy&&!u.backendRunning483&&u.staged!=null?()=>unawaited(u.prepareCurrent(forceDependencies:true)):null,icon:const Icon(Icons.download),label: Text(avsMessage822(context,'gui.3ead1071b078b093'))),
        if(u.mobileStaged493!=null)ExpansionTile(title:Text(avsFormat822(context,'format.1a44fe58ab5ee834',{'v1': (u.mobileStaged493!['packages']).toString()})),children:[
           Text(avsMessage822(context,'gui.390e071925144d97')),
          SelectableText((u.mobileStaged493!['blockers'] as List).join('\n')),
          SelectableText((u.mobileStaged493!['issues'] as List).join('\n')),
        ]),
        Text(u.nativeStatus494),
        if(u.mobileNative494!=null)ExpansionTile(title: Text(avsMessage822(context,'gui.2fe962b01be1ed66')),children:[
          SelectableText(jsonEncode(u.mobileNative494!['target'])),
          SelectableText((u.mobileNative494!['rows'] as List).map((r)=>"${r['name']}: ${r['state']} ${r['wheel']?['filename']??''}").join('\n')),
          SelectableText((u.mobileNative494!['blockers'] as List).join('\n')),
          SelectableText(avsFormat822(context,'format.e8ed0966f4a5bd2d',{'v1': (jsonEncode(u.mobileNative494!['link_report'])).toString()})),
          SelectableText(avsFormat822(context,'format.494744217e41332e',{'v1': (jsonEncode(u.mobileNative494!['signed_build_inputs'])).toString()})),
          SelectableText((u.mobileNative494!['audits'] as Map).entries.map((e)=>"${e.key}: ${(e.value['binaries'] as Map).length} ELF / 追加依存 ${e.value['metadata']['requires_dist']}").join('\n')),
           Text(avsMessage822(context,'gui.169788c54f3b0e76')),
          TextButton.icon(onPressed:!u.busy&&!u.backendRunning483?()=>unawaited(u.nativeProbe496(context)):null,icon:Icon(platform.embeddedWorkflowIos537?Icons.copy:Icons.fact_check),label:Text(platform.embeddedWorkflowIos537?avsMessage822(context,'gui.1c983ccab72f04e4'):avsMessage822(context,'gui.aff7f82d0ab11910'))),
          Text(u.mobileProbeStatus496),
          if(u.mobileProbe496!=null)...[SelectableText(jsonEncode(u.mobileProbe496!['imports'])),SelectableText(avsFormat822(context,'format.81f9e77d164cdc7a',{'v1': (u.mobileProbe496!['native_extensions']).toString()})),SelectableText(avsFormat822(context,'format.8b3bebd881364090',{'v1': (const JsonEncoder.withIndent('  ').convert(u.mobileProbe496!['tensor497'])).toString()}))],
        ]),
        if(platform.embeddedWorkflowAndroid537)...[
          TextButton.icon(onPressed:u.initialized&&!u.busy&&!u.backendRunning483?()=>unawaited(u.probeApkTorch498(context)):null,icon:const Icon(Icons.fact_check),label: Text(avsMessage822(context,'gui.0e1fe6e92ff7af4c'))),
          Text(u.mobileProbeStatus496),
          if(u.mobileProbe496?['source']=='apk-wheelhouse498')SelectableText(const JsonEncoder.withIndent('  ').convert(u.mobileProbe496!['tensor497'])),
        ],
        if(platform.embeddedWorkflowIos537)...[
          TextButton.icon(onPressed:u.initialized&&!u.busy&&!u.backendRunning483?()=>unawaited(u.probeIosTorch506Session(context)):null,icon:const Icon(Icons.fact_check),label: Text(avsMessage822(context,'gui.ff43b0e06a5edf71'))),
          Text(u.mobileProbeStatus496),
          if(u.mobileProbe496?['source']=='ios-signed-wheelhouse506')SelectableText(const JsonEncoder.withIndent('  ').convert(u.mobileProbe496!['tensor497'])),
        ],
        TextButton.icon(onPressed:u.initialized&&!u.busy&&!u.backendRunning483?()=>unawaited(u.probeMobileTransport492()):null,icon:const Icon(Icons.network_check),label: Text(avsMessage822(context,'gui.74bd93ab05e10505'))),
        if(u.mobileDependencies492!=null)ExpansionTile(title: Text(avsMessage822(context,'gui.8ec8524347000243')),children:[
          Text('${u.mobileDependencies492!['platform']} / Python ${u.mobileDependencies492!['python']}'),
          SelectableText((u.mobileDependencies492!['issues'] as List).join('\n')),
          SelectableText((u.mobileDependencies492!['modules'] as Map).entries.map((e)=>'${e.key}: ${e.value==true?"検出":"未検出"}').join('\n')),
           Text(avsMessage822(context,'gui.352ab13e2efcce12')),
        ]),
      ],
      if(privateTorchSupported)TextButton.icon(onPressed:u.initialized&&!u.busy&&!u.backendRunning483&&u.staged!=null?()=>unawaited(u.setupOfficialEnvironment484(context)):null,icon:const Icon(Icons.download),label: Text(avsMessage822(context,'gui.a2f2d1acc370ec2c'))),
      if(privateTorchSupported||bundledWorkflowAvailable)...[Text(u.managerStatus489),if(u.managerDependencies489?['manager515']==true)ExpansionTile(title: Text(avsMessage822(context,'gui.c40256e2a06e5eb0')),children:[SelectableText((u.managerDependencies489!['blockers'] as List).join('\n')),SelectableText((u.managerDependencies489!['issues'] as List).join('\n')),if(u.managerDependencies489!['ios_lock'] is Map)TextButton.icon(onPressed:()=>Clipboard.setData(ClipboardData(text:const JsonEncoder.withIndent('  ').convert(u.managerDependencies489!['ios_lock']))),icon:const Icon(Icons.copy),label: Text(avsMessage822(context,'gui.2f5e2989e483847e')))]),TextButton.icon(onPressed:u.initialized&&!u.busy&&!u.backendRunning483&&u.frontend!=null?()=>unawaited(u.setupManager489()):null,icon:const Icon(Icons.extension),label: Text(avsMessage822(context,'gui.febfb320068c82e8'))),if(u.managerAutomatic489)TextButton(onPressed:!u.busy&&!u.backendRunning483?()=>unawaited(u.stopManagerAuto489()):null,child: Text(avsMessage822(context,'gui.34c5b318ddfde879')))],
      if(platform.embeddedWorkflowAndroid537&&bundledWorkflowAvailable)TextButton.icon(onPressed:u.initialized&&!u.busy&&!u.backendRunning483&&u.frontend!=null?()=>unawaited(u.reviewManagerPip519(context)):null,icon:const Icon(Icons.pending_actions),label: Text(avsMessage822(context,'gui.43bde770a1d21da0'))),
       Text(avsMessage822(context,'gui.78d7bdd332f761fa')),
    ]);
  });
}
