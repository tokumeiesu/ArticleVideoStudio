import 'environment_voice_execution.dart' show voicevoxInstallPresent;
import 'openutau_admission.dart' show officialTetoBundle948;
import 'avs_language822.dart';
import 'environment_niji_tracker697.dart';
import 'mobile_teto_speech314.dart';
import 'bundled_wheels.dart';
import 'inference_memory.dart';
import 'package:flutter/material.dart';
import 'environment_tasks.dart';
import 'environment_python.dart';
import 'environment_llama.dart';
import 'environment_diffusion.dart';
import 'environment_llama_model.dart';
import 'environment_speech.dart';
import 'environment_whisper.dart';
import 'environment_build_tools.dart';
import 'environment_aivis.dart';
import 'bundled_aivis_frontend.dart';
import 'environment_openutau.dart';
import 'mobile_openutau312.dart';
import 'environment_teto_speech.dart';
import 'bundled_teto_preparation.dart';
import 'environment_media.dart';
import 'embedded_ai_runtime.dart';
import 'environment_embedded_python.dart';
import 'daw_runtime.dart';
import 'daw_soundfont_setup.dart';
import 'production_jobs.dart';
import 'platform/native_library.dart' as platform;

// Settings is the sole entry to the central environment catalogue. Feature
// actions may still request only the missing dependency and resume afterward.
Future<void> showEnvironmentSetup(BuildContext context,{required ProductionJobs jobs})async{
  await showDialog<void>(context:context,barrierDismissible:false,builder:(ctx)=>_EnvironmentDialog(jobs:jobs));
}
class _EnvironmentDialog extends StatefulWidget {
  const _EnvironmentDialog({required this.jobs});final ProductionJobs jobs;
  @override State<_EnvironmentDialog> createState()=>_EnvironmentDialogState();
}
class _EnvironmentDialogState extends State<_EnvironmentDialog> {
  bool _batch=false,_stop=false;String _progress="";
  final _outcomes=<String,String>{};
  Map<String,bool>? _voiceEvidence949;
  bool _voiceChecking949=false;
  Future<void> _checkVoice949()async{
    if(_voiceChecking949)return;
    setState(()=>_voiceChecking949=true);
    final answers=<String,bool>{};
    Future<void> check(String id,Future<bool> Function() probe)async{
      try{answers[id]=await probe();}catch(_){answers[id]=false;}
    }
    final rid=platform.environmentLlamaRid;
    final aivis=bundledAivisAcousticAvailable?aivisAcousticEnvironment:aivisEnvironment;
    await check(voicevoxEnvironment,voicevoxInstallPresent);
    await check(aivis,()=>bundledAivisAcousticAvailable?bundledAivisAcousticPresent():aivisInstallPresent());
    if(rid==null){
      await check(mobileOpenUtauEnvironment,()async{
        if(!mobileOpenUtauAvailable)return false;
        return (await mobileTetoBankDigest()).isNotEmpty;
      });
    }else{
      await check(tetoEnvironment,()async=>await officialTetoBundle948(await tetoRuntimeRoot(),rid)!=null);
    }
    await check(tetoSpeechEnvironment,tetoSpeechInstallPresent);
    if(mounted)setState((){_voiceEvidence949=answers;_voiceChecking949=false;});
  }

  static const _manual={llamaModelEnvironment,'llama.mobile.accelerator','whisper.mobile.accelerator','whisper.local','llama.local','diffusion.local',aivisAcousticEnvironment,aivisHubEnvironment,aivisModelMetadataEnvironment,diffusionGpuEnvironment,'diffusion.cuda.model',diffusionModelEnvironment};
  static const _optional={mobileWheelPlanEnvironment,wheelExecutionEnvironment,torchWheelEnvironment,torchWheelExecutionEnvironment,numpyWheelEnvironment,numpyWheelExecutionEnvironment,mobileTetoScoreEnvironment,mobileTetoExportEnvironment,dawAivisScoreEnvironment,'diffusion.cuda.repair'};
  Future<void> _installAll(Map<String,_SetupEntry> entries)async{
    if(_batch||environmentTasks.active!=null)return;
    setState((){_batch=true;_stop=false;_outcomes.clear();_voiceEvidence949=null;});
    try{
      final steps=entries.entries.where((e)=>!_manual.contains(e.key)&&!_optional.contains(e.key)&&e.value.action!=null).toList();
      // Dependencies already precede consumers in catalogue; BERT before AIVMX selection, speech before score.

      for(var i=0;i<steps.length;i++){
        if(!mounted||_stop)break;final e=steps[i];
        setState(()=>_progress="${i+1}/${steps.length} ${e.value.title}");
        try{
          if(e.key==llamaAcceleratorEnvironment&&llamaLinuxGpu535&&!await llamaModelPresent()){_outcomes[e.key]='先にGGUFモデルを選択・検査してください';continue;}
          if(e.key=='diffusion.cuda.runtime'&&!await platform.environmentCudaDevicePresent543()){_outcomes[e.key]='対応NVIDIA GPUを確認できません';continue;}
          if(!mounted||_stop)break;final before=environmentTasks.state(e.key);await e.value.action!();if(!mounted)break;final state=environmentTasks.state(e.key);_outcomes[e.key]=identical(before,state)?'今回の検査結果なし（詳細確認）':state?.phase==EnvironmentPhase.ready?'検査成功':state?.message??'未確認・導入されていません';
        }
        catch(error){_outcomes[e.key]="$error";}
        if(mounted)setState((){});
      }
    }finally{if(mounted)setState((){_batch=false;_progress=_stop?'一括導入を中断しました':'一括処理終了（未対応・失敗項目は詳細を確認）';});}
  }
  @override Widget build(BuildContext context)=>ListenableBuilder(listenable:environmentTasks,builder:(context,_){
    final busy=_batch||environmentTasks.active!=null;
    final jobs=widget.jobs;
    _SetupEntry item(String id,String title,String description,Future<void> Function()? action)=>_SetupEntry(title,description,action);
    final entries=<String,_SetupEntry>{
      mediaEnvironment:item(mediaEnvironment,'動画・音声環境',platform.mediaFfmpegCandidates().isEmpty?'OS標準デコーダーを使用（実機検証待ち）':'FFmpeg / FFprobe 検出・導入・実行検査',platform.mediaFfmpegCandidates().isEmpty?null:()async{await setupMediaTools(context);}),
      pythonEnvironment:item(pythonEnvironment,'デスクトップPython','DAW等の専用環境を作成するためのCPython（内蔵AIとは別）',platform.dawLegacyWorkerSupported?()async{await setupDesktopPython(context);}:null),
      buildToolsEnvironment:item(buildToolsEnvironment,'ビルド依存環境','Git・.NET 10 SDK・必要なC/C++ツール（OSパッケージ導入確認）',platform.environmentLlamaRid==null?null:()async{await setupBuildTools(context);}),
      nijiTrackerEnvironment697:item(nijiTrackerEnvironment697,'2Dモデル 内蔵nijitrack','固定MediaPipe SDK・合成画像による推論検査（カメラ未起動）',nijiTrackerSetupSupported697?()async{await setupNijiTracker697(context);}:null),
      dawEnvironment:item(dawEnvironment,'DAW・外部プラグイン',platform.dawLegacyWorkerSupported?'専用Python、NumPy、Pedalboard':'モバイル用外部プラグインホスト未接続',platform.dawLegacyWorkerSupported?()async{await setupDawWorker(context,jobs:jobs);}:null),
      soundfontEnvironment:item(soundfontEnvironment,'基本楽器音源','GeneralUser GS・利用条件確認・SF2検査',()async{await ensureGeneralUser(context);}),
      workflowEnvironment:item(workflowEnvironment,'内蔵Python / ComfyUI互換',privateWorkflowSupported?'専用CPython導入・依存関係検査・互換ノード実行':bundledWorkflowAvailable?'${platform.bundledWorkflowDescription}・準備／整合性・標準互換ノード実行':internalWorkflowBridgeAvailable?'既存内蔵環境のグラフ検証（推論・自動導入は未接続）':'内蔵CPython ABI・自動導入未接続',privateWorkflowSupported?()async{await setupPrivateWorkflow(context);}:bundledWorkflowAvailable?()async{await setupBundledWorkflow(context);}:internalWorkflowBridgeAvailable?()async{try{await environmentTasks.run<bool>(workflowEnvironment,(report)async{report('旧版の検証グラフを実行');await verifyEmbeddedWorkflowEnvironment();return true;});}catch(_){/* shared state displays error */}}:null),
      wheelEnvironment:item(wheelEnvironment,'純Python依存wheel','PyPI固定版・SHA-256・依存関係検証（取得時はコード未実行）',privateWorkflowSupported?()async{await setupPrivateWheelBundle(context,defaultRequirements:_batch?'packaging==25.0':null);}:bundledWorkflowAvailable?()async{await setupBundledWheels(context,defaultRequirements:_batch?'packaging==25.0':null);}:null),
      if(bundledWorkflowAvailable)mobileWheelPlanEnvironment:item(mobileWheelPlanEnvironment,'モバイル純Python構文検査','取得済みwheelのモジュール出所・構文検査（インポート・実行なし）',()async{await verifyBundledWheelPlan(context);}),
      if(bundledWorkflowAvailable)mobileFixedWheelEnvironment:item(mobileFixedWheelEnvironment,'モバイル固定純Python実行検査',bundledFixedWheelExecutionAvailable?'six / idna固定版・承認後に実インポートと関数検査':'ダウンロード済みコード実行未対応（構文検査のみ）',bundledFixedWheelExecutionAvailable?()async{if(_batch){await verifyBundledFixedWheel(context,fixedModule:'six');if(!_stop&&context.mounted&&environmentTasks.state(mobileFixedWheelEnvironment)?.phase==EnvironmentPhase.ready)await verifyBundledFixedWheel(context,fixedModule:'idna');}else{await verifyBundledFixedWheel(context);}}:null),
      wheelExecutionEnvironment:item(wheelExecutionEnvironment,'純Python実行検査','検証済みwheelから選択モジュールをインポート（第三者コード承認が必要）',privateWorkflowSupported?()async{await verifyPrivateWheelImport(context);}:null),
      torchEnvironment:item(torchEnvironment,'PyTorch CPU ネイティブ環境',privateTorchSupported?'固定版2.10.0・依存wheel・CPU実テンソル検査（CPython 3.11〜3.13）':'対応ABI以外は未接続',privateTorchSupported?()async{await setupPrivateTorch(context);}:null),
      if(privateTorchMetalSupported)torchMetalEnvironment:item(torchMetalEnvironment,'PyTorch Metal 演算環境','Apple Silicon・固定PyTorch再利用・実演算検査（標準IMAGEのみ）',()async{await setupPrivateTorchMetal(context);}),
      torchWheelEnvironment:item(torchWheelEnvironment,'PyTorch用依存wheel','固定PyTorch用の純Python・固定版追加wheel（試験的）',privateTorchSupported?()async{await setupTorchWheelBundle(context);}:null),
      torchWheelExecutionEnvironment:item(torchWheelExecutionEnvironment,'PyTorch依存モジュール実行検査','実インポート・CPUテンソル検査（承認が必要）',privateTorchSupported?()async{await verifyTorchWheelImport(context);}:null),
      numpyEnvironment:item(numpyEnvironment,'NumPy ネイティブ環境',privateWorkflowSupported?'固定版2.2.6・ABI照合・数値／IMAGEテンソル実行検査':'モバイル用ネイティブwheel未接続',privateWorkflowSupported?()async{await setupPrivateNumpy(context);}:null),
      numpyWheelEnvironment:item(numpyWheelEnvironment,'NumPy用依存wheel','固定NumPyに対応する純Python依存・別キャッシュ・コード未実行',privateWorkflowSupported?()async{await setupNumpyWheelBundle(context);}:null),
      numpyWheelExecutionEnvironment:item(numpyWheelExecutionEnvironment,'NumPy依存モジュール実行検査','NumPy実演算・取得済みモジュールのインポート（承認が必要）',privateWorkflowSupported?()async{await verifyPrivateWheelImport(context,numpy:true);}:null),
      llamaEnvironment:item(llamaEnvironment,'llama.cpp ランタイム',bundledLlamaAvailable?'アプリ同梱b6500（モデル導入時に推論検査）':platform.environmentLlamaRid==null?'このOS/ABIの自動導入未移植':'固定公式ランタイム・起動検査',bundledLlamaAvailable?()async{await environmentTasks.run<bool>(llamaEnvironment,(report)async{if(!bundledLlamaAvailable)throw StateError('同梱LLM ABI不正');return true;},readyMessage:'同梱ABI確認（モデル未検査）');}:platform.environmentLlamaRid==null?null:()async{await setupLlamaRuntime(context);}),
      (bundledLlamaAvailable?'llama.mobile.accelerator':llamaAcceleratorEnvironment):item(llamaAcceleratorEnvironment,'LLM GPU・演算器環境',bundledLlamaGpu529Available?'CPU / ${bundledLlamaGpu529Name.toUpperCase()} 切替・実モデル推論検査':bundledLlamaAvailable?'CPU復旧・GPU同梱なし':llamaLinuxGpu535?'CPU / CUDA（x64）/ Vulkan 切替・実モデル推論検査':platform.environmentLlamaRid=='osx-arm64'?'Metal モデル演算完了検査（ComfyUI）':llamaAcceleratorAvailable?'CUDA / Vulkan 導入・演算器検査、NPU候補検出のみ':'このOSのGPU自動導入未接続',llamaAcceleratorAvailable?()async{await setupLlamaAccelerator(context);}:null),
      'llama.local':item('llama.local','端末内 GGUF を選択','任意サイズのローカルGGUF・整合性／実推論検査',llamaAvailable?()async{await importLocalLlamaModel(context);}:null),
      llamaModelEnvironment:item(llamaModelEnvironment,'内蔵LLMモデル',bundledLlamaAvailable?'任意の推奨GGUF取得（必要な場合のみ）':llamaDesktopAvailable?'推奨GGUF取得・CPU推論検査・台本／編集案生成':'内蔵LLM未接続',llamaAvailable?()async{await setupLlamaModel(context);}:null),
      voicevoxEnvironment:item(voicevoxEnvironment,'VOICEVOX CORE',bundledVoiceAvailable?'同梱CORE・辞書／固定0.vvm取得・2話者合成検査':platform.environmentLlamaRid==null?'モバイル内蔵COREの導入未接続':'CORE・辞書・VVM導入／短い合成音声検査・読み上げ接続',platform.environmentLlamaRid==null&&!bundledVoiceAvailable?null:()async{await setupSpeechRuntime(context,voicevoxEnvironment);}),
      if(dawVoiceScoreAvailable)dawVoiceScoreEnvironment:item(dawVoiceScoreEnvironment,'VOICEVOX 読み上げ歌唱','既存VVM・音程と音符長指定・短い合成PCM検査（歌唱専用モデルではありません）',()async{await setupDawVoiceScore(context);}),
      if(dawAivisScoreAvailable)dawAivisScoreEnvironment:item(dawAivisScoreEnvironment,'AivisSpeech 読み上げ歌唱','既存音源・推定F0・WSOLA時間伸縮・短いPCM検査（歌唱専用モデルではありません）',()async{await setupDawAivisScore(context);}),
      whisperEnvironment:item(whisperEnvironment,'whisper.cpp',bundledWhisperAvailable?'アプリ同梱ランタイム（モデル導入時に推論検査）':platform.environmentLlamaRid==null?'モバイルランタイム導入未接続':'固定版CPUランタイム・起動検査',bundledWhisperAvailable?()async{await environmentTasks.run<bool>(whisperEnvironment,(report)async{if(!bundledWhisperAvailable)throw StateError('同梱Whisper ABI不正');return true;},readyMessage:'同梱ABI確認（モデル未検査）');}:platform.environmentLlamaRid==null?null:()async{await setupSpeechRuntime(context,whisperEnvironment);}),
      if(bundledWhisperAvailable||platform.desktopWhisperBackends531.isNotEmpty)'whisper.mobile.accelerator':item('whisper.mobile.accelerator','Whisper GPU・演算器環境',!bundledWhisperAvailable?'CPU / ${platform.desktopWhisperBackends531.join(" / ").toUpperCase()} 切替・実モデル推論検査':bundledWhisperGpuAvailable?'CPU / ${bundledWhisperGpuName.toUpperCase()} 切替・実モデル推論検査':'CPU復旧・GPU同梱なし',()async{await setupWhisperAccelerator(context);}),
      if(whisperAvailable)'whisper.local':item('whisper.local','Whisperモデルを選択','固定tiny / base・手持ちGGML (.bin)・選択済み演算器で推論検査',()async{await setupWhisperModel(context);}),
      whisperModelEnvironment:item(whisperModelEnvironment,'Whisper文字起こしモデル',!whisperAvailable?'モバイル未接続':bundledWhisperAvailable?'アプリ同梱・固定tiny / base・手持ちGGML・分割文字起こし':'固定tiny / base・手持ちGGML・実モデル読み込み検査',whisperAvailable?()async{await setupWhisperModel(context,automatic:_batch);}:null),
      openutauEnvironment:item(openutauEnvironment,'OpenUtau 専用ホスト',platform.environmentLlamaRid==null?'モバイルホスト未接続':'固定版専用ホスト構築・起動検査（歌手音源・合成未接続）',platform.environmentLlamaRid==null?null:()async{await setupOpenUtau(context);}),
      if(platform.environmentLlamaRid==null)mobileOpenUtauEnvironment:item(mobileOpenUtauEnvironment,'OpenUtau WORLDLINE 実合成',mobileOpenUtauAvailable?'公式音源準備・正式Core実合成検査':'同梱ネイティブホスト未接続',mobileOpenUtauAvailable?()async{await setupMobileOpenUtau(context);}:null),
      tetoEnvironment:item(tetoEnvironment,'重音テト UTAU歌唱音源',platform.environmentLlamaRid==null?'モバイルホスト未接続':'公式音源取得・歌手一覧検査',platform.environmentLlamaRid==null?null:()async{await setupOpenUtau(context,teto:true);}),
      if(mobileTetoPreparationAvailable)mobileTetoBankEnvironment:item(mobileTetoBankEnvironment,'重音テト 音源・韻律準備（モバイル）','公式ZIP検査・展開・破損修復から日本語韻律変換まで連続準備（歌唱ホスト未接続）',()async{await setupMobileTetoPreparation(context);}),
      if(mobileTetoPreparationAvailable)mobileTetoScoreEnvironment:item(mobileTetoScoreEnvironment,'重音テト 日本語韻律変換','内蔵VOICEVOX解析から歌唱ノート生成（音声生成未接続）',()async{await setupMobileTetoScore(context);}),
      if(mobileTetoPreparationAvailable)mobileTetoExportEnvironment:item(mobileTetoExportEnvironment,'重音テト 歌唱譜面作成','日本語韻律・音源alias候補からMIDI／UST・歌詞付き譜面を保存（合成未接続）',()async{await exportMobileTetoScore(context);}),
      tetoSpeechEnvironment:item(tetoSpeechEnvironment,'重音テト 話し声風合成',platform.environmentLlamaRid==null?(mobileTetoSpeechAvailable?'内蔵VOICEVOX＋正式WORLDLINE・実音声検査':'モバイル内蔵ホスト未接続'):'VOICEVOX＋OpenUtau＋公式UTAU音源の自動準備と短い合成検査・読み上げ接続',platform.environmentLlamaRid==null&&!mobileTetoSpeechAvailable?null:()async{await setupTetoSpeech(context);}),
      (bundledAivisAcousticAvailable?aivisAcousticEnvironment:aivisEnvironment):item(bundledAivisAcousticAvailable?aivisAcousticEnvironment:aivisEnvironment,'AivisSpeech',bundledAivisAcousticAvailable?'内蔵BERT・AIVMX音響推論・合成検査／話者登録':platform.environmentLlamaRid==null?'モバイル内蔵エンジン未接続':'固定公式Engine・全巻照合・読み上げ／会話制作',bundledAivisAcousticAvailable?()async{await setupBundledAivisAcoustic(context);}:platform.environmentLlamaRid==null?null:()async{await setupAivisRuntime(context);}),
      aivisHubEnvironment:item(aivisHubEnvironment,'AivisHub 公開音源',aivisHubAvailable591?'公開検索・取得・利用条件確認・実音声検査／話者追加':'内蔵Aivis音響環境が必要',aivisHubAvailable591?()async{await setupBundledAivisHub(context);}:null),
      aivisFrontendEnvironment:item(aivisFrontendEnvironment,'Aivis 日本語フロントエンド',bundledAivisFrontendAvailable?'内蔵CPython・Open JTalk・JP-Extra音素／アクセント単独検査':'モバイル内蔵CORE・CPythonが必要',bundledAivisFrontendAvailable?()async{await setupBundledAivisFrontend(context);}:null),
      aivisBertEnvironment:item(aivisBertEnvironment,'Aivis BERTデータ',bundledAivisFrontendAvailable?'固定FP32モデル・語彙取得／照合・途中取得再開（データ検査）':'モバイル内蔵環境が必要',bundledAivisFrontendAvailable?()async{await setupBundledAivisBert(context);}:null),
      aivisBertInferenceEnvironment:item(aivisBertInferenceEnvironment,'Aivis BERT ONNX実行検査',bundledAivisBertInferenceAvailable?'固定モデル・CPU推論・1024次元音素特徴量単独検査':'同梱ORT C API 17が必要／未接続',bundledAivisBertInferenceAvailable?()async{await setupBundledAivisBertInference(context);}:null),
      aivisModelMetadataEnvironment:item(aivisModelMetadataEnvironment,'Aivis AIVMXモデル取り込み',bundledAivisFrontendAvailable?'端末内ファイル・単一日本語話者・メタデータ／スタイル／SHA-256検査（推論なし）':'モバイル内蔵CPythonが必要',bundledAivisFrontendAvailable?()async{await importBundledAivisModelMetadata(context);}:null),
      diffusionEnvironment:item(diffusionEnvironment,'stable-diffusion.cpp',platform.bundledDiffusionRuntimeSupported?'アプリ同梱ARM64 CPU・ABI／バックエンド検査':diffusionAvailable?'固定版CPUビルド・基本7ノード用ABI／バックエンド検査':'このOSの自動導入未接続',diffusionAvailable?()async{await setupDiffusion(context,requestedBackend:'cpu');}:null),
      if(diffusionGpuBackend!=null)'diffusion.gpu.runtime':item('diffusion.gpu.runtime','画像生成 GPU環境（${diffusionGpuBackend!.toUpperCase()}）',platform.bundledDiffusionRuntimeSupported?'アプリ同梱GPU・実デバイス検査（モデル未検査）':'固定ソースを構築・実デバイス検査（モデル未検査）',()async{await setupDiffusion(context,requestedBackend:diffusionGpuBackend);}),
      if(diffusionGpuBackend!=null)diffusionGpuEnvironment:item(diffusionGpuEnvironment,'SD 1.5 GPU画像生成・選択','GPU環境とモデルを準備し、生成検査成功時だけ使用先を切替',()async{await setupDiffusion(context,model:true,requestedBackend:diffusionGpuBackend);}),
      if(diffusionCudaAvailable)'diffusion.cuda.runtime':item('diffusion.cuda.runtime','画像生成 GPU環境（CUDA）','Windows/Linux x64・NVIDIA GPU・CUDA 12.8/12.9・ABI検査',()async{await setupDiffusion(context,requestedBackend:'cuda');}),
      if(diffusionCudaAvailable)'diffusion.cuda.model':item('diffusion.cuda.model','SD 1.5 CUDA画像生成・選択','推定VRAM参考・生成成功時のみ使用先切替',()async{await setupDiffusion(context,model:true,requestedBackend:'cuda');}),
      if(diffusionCudaAvailable)'diffusion.cuda.repair':item('diffusion.cuda.repair','CUDA環境を修復','再構築・ABI検査後に旧環境退避。モデルは再取得せず再検査',()async{await setupDiffusion(context,requestedBackend:'cuda',repair:true);}),
      'diffusion.local':item('diffusion.local','端末内 safetensors を選択','対応画像生成モデル・容量上限なし・実生成検査',diffusionAvailable?()async{await importLocalDiffusionModel(context);}:null),
      diffusionModelEnvironment:item(diffusionModelEnvironment,'SD 1.5 CPU画像生成モデル・選択',diffusionAvailable?'固定safetensors取得・生成検査・基本7ノード接続':'このOSのモデル実行未接続',diffusionAvailable?()async{await setupDiffusion(context,model:true,requestedBackend:'cpu');}:null),
    };
    Widget status(MapEntry<String,_SetupEntry> e,{bool manual=false}){
      final state=environmentTasks.state((e.key=='llama.local'||e.key=='llama.mobile.accelerator')?llamaModelEnvironment:(e.key=='whisper.mobile.accelerator'||e.key=='whisper.local')?whisperModelEnvironment:e.key=='diffusion.local'?diffusionModelEnvironment:e.key),entry=e.value;
      final evidence=_voiceEvidence949?[e.key];
      final availability=evidence==null?null:evidence?'必要ファイルを確認済み（実音声の検証は別）':'依存・音源未確認。設定の導入手順を確認してください';
      final message=availability??_outcomes[e.key]??state?.message??(entry.action==null?'このOSでは未接続':entry.description);
      return ListTile(dense:true,title:Text(entry.title),subtitle:Text(message),trailing:state?.active==true?const SizedBox(width:20,height:20,child:CircularProgressIndicator(strokeWidth:2)):manual&&entry.action!=null?TextButton(onPressed:busy?null:()async{await entry.action!();},child:Text(avsText822(context,'選択','Select'))):Icon(state?.phase==EnvironmentPhase.ready?Icons.check_circle_outline:Icons.info_outline));
    }
    return PopScope(canPop:!busy,child:AlertDialog(title:Text(avsText822(context,'環境の導入・検証','Install and verify runtimes')),content:SizedBox(width:520,child:SingleChildScrollView(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,mainAxisSize:MainAxisSize.min,children:[
       Text(avsMessage822(context,'gui.88a6fb02a77f9bfa')),
      const SizedBox(height:12),
      FilledButton.icon(onPressed:busy?null:()=>_installAll(entries),icon:const Icon(Icons.download_outlined),label:Text(avsText822(context,'環境を一括導入・検証','Install and verify runtimes'))),
      TextButton.icon(onPressed:busy||_voiceChecking949?null:_checkVoice949,icon:const Icon(Icons.fact_check_outlined),
        label:Text(_voiceChecking949?avsMessage822(context,'gui.4a99039b0f217cce'):avsMessage822(context,'gui.7e50c0f938b49ba3'))),
      if(_progress.isNotEmpty)Text(_progress),if(_batch)const LinearProgressIndicator(),
      if(_batch)TextButton(onPressed:_stop?null:(){setState(()=>_stop=true);final active=environmentTasks.active;if(active!=null)environmentTasks.cancelActive(active);},child:Text(avsText822(context,'一括導入を中断','Cancel setup'))),
      const Divider(),Text(avsText822(context,'AIモデルの選択','Choose AI models'),style:const TextStyle(fontWeight:FontWeight.bold)),
       Text(avsMessage822(context,'gui.68054129ce06e34b')),
      for(final e in entries.entries.where((e)=>_manual.contains(e.key)))status(e,manual:true),
      ExpansionTile(title: Text(avsMessage822(context,'gui.ef8f7937084ac181')),children:[for(final e in entries.entries.where((e)=>!_manual.contains(e.key)&&!_optional.contains(e.key)))status(e),for(final e in entries.entries.where((e)=>_optional.contains(e.key)))ListTile(dense:true,title:Text(e.value.title),subtitle: Text(avsMessage822(context,'gui.b2439ae0b816b777')))]),
      ListenableBuilder(listenable:inferenceMemory,builder:(context,_)=>Text(avsFormat822(context,'format.2aa4ae6cff9d6ac0',{'v1': (inferenceMemory.reservedHost ~/ memoryMiB).toString(), 'v2': (inferenceMemory.reservedDevice ~/ memoryMiB).toString()}))),
    ]))),actions:[TextButton(onPressed:busy?null:()=>Navigator.pop(context),child:Text(avsText822(context,'閉じる','Close')))]));
  });
}
class _SetupEntry {
  const _SetupEntry(this.title,this.description,this.action);
  final String title,description;final Future<void> Function()? action;
}
