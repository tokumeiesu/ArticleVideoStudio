import 'comfy_load_image789.dart';
import 'comfy_png_export790.dart';
import 'comfy_workspace557.dart';
import 'comfy_portable758.dart';
import 'comfy_media559.dart';
import 'comfy_model_library559.dart';
import 'production_jobs.dart';
import 'comfy_upstream_service479.dart';
import 'comfy_registry_control485.dart';
import 'comfy_frontend_preview482.dart';
import 'generated_video_preview445.dart';
import 'generated_audio_preview470.dart';
import 'workflow_presets468.dart';
import 'subtitles436.dart';
import 'property_docks.dart';
import 'dart:typed_data';
import 'dart:io';
import 'workflow_canvas435.dart';
import 'dock_transfer.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_selector/file_selector.dart';
import 'mesh_texture.dart';
import 'ai_docks.dart';
import 'dock_services.dart';
import 'generation_analysis.dart';
import 'embedded_ai_runtime.dart';
import 'environment_embedded_python.dart';
import 'environment_tasks.dart';
import 'environment_whisper.dart';
import 'whisper_language797.dart';
import 'environment_llama_model.dart' show llamaAvailable,importLocalLlamaModel;
import 'environment_diffusion.dart';
import 'cuda_inventory545.dart';
import 'graphics_inventory546.dart';
import 'media_analysis_metadata555.dart';
import 'platform/native_library.dart' as platform;

Widget buildImageGenerationDock(String id)=>const ImageGenerationDock();
Widget buildComfyCompatDock(String id)=>const ImageGenerationDock(graphMode:true);
Widget buildMediaAnalysisDock(String id)=>const MediaAnalysisDock();
class ImageGenerationDock extends StatefulWidget {
 const ImageGenerationDock({super.key,this.graphMode=false});final bool graphMode;@override State<ImageGenerationDock> createState()=>_ImageGenerationDockState();
}
class _ComfyTab558 {
 _ComfyTab558(this.id,this.name,this.graph);
 final int id;String name,graph,node='',prompt='',module='';
 int edge=256,mixed=128;bool numpy=false,torch=false;
 final positions=<String,Offset>{};final groups=<Set<String>>[];
}
class _ImageGenerationDockState extends State<ImageGenerationDock>{
 final tabs558=<_ComfyTab558>[];int tabSerial558=0,tabIndex558=0;
 _ComfyTab558 get tab558=>tabs558[tabIndex558];
 String? previewGraph558,previewNode558,previewPrompt558;int? previewTab558,previewGeneration558;
 final previewIds558=<String>{};
 void captureTab558(){final t=tab558;t.graph=workflow.text;t.node=node.text;t.prompt=prompt.text;t.module=customModule.text;t.edge=rgbSize;t.mixed=mixedEdge451;t.numpy=numpyTensor;t.torch=torchTensor;}
 void restoreTab558(int index){tabIndex558=index;final t=tab558;clearCatalog467();workflow.text=t.graph;node.text=t.node;prompt.text=t.prompt;customModule.text=t.module;rgbSize=t.edge;mixedEdge451=t.mixed;numpyTensor=t.numpy;torchTensor=t.torch;canvasRevision469++;}
 void switchTab558(int index){if(index==tabIndex558||committing)return;setState((){captureTab558();restoreTab558(index);});}
 void addTab558(){if(tabs558.length>=12||committing)return;setState((){captureTab558();final id=++tabSerial558;tabs558.add(_ComfyTab558(id,'Workflow $id','{}'));restoreTab558(tabs558.length-1);});}
 Future<void> closeTab558(int index,bool Function() canEdit)async{if(tabs558.length<=1||!canEdit())return;final target=tabs558[index];final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text('${target.name} を閉じる'),content:const Text('未保存の変更は失われます。'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('取消')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('閉じる'))]));if(!mounted||yes!=true||!canEdit()||!tabs558.contains(target))return;setState((){captureTab558();final current=tab558;tabs558.remove(target);if(identical(current,target)){restoreTab558(index.clamp(0,tabs558.length-1).toInt());}else{tabIndex558=tabs558.indexOf(current);}});}
 Future<void> renameTab558(int index,bool Function() canEdit)async{final t=tabs558[index];var name=t.name;final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('ワークフロー名'),content:TextFormField(initialValue:name,maxLength:64,onChanged:(v)=>name=v),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('取消')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('変更'))]));if(mounted&&yes==true&&canEdit()&&tabs558.contains(t)&&name.trim().isNotEmpty&&name.length<=64)setState(()=>t.name=name.trim());}
 Widget tabBar558(bool enabled,bool Function() canEdit)=>SizedBox(height:34,child:Row(children:[Expanded(child:ListView(scrollDirection:Axis.horizontal,children:[for(var i=0;i<tabs558.length;i++)Padding(padding:const EdgeInsets.only(right:2),child:Material(color:i==tabIndex558?Theme.of(context).colorScheme.primaryContainer:Theme.of(context).colorScheme.surfaceContainerLow,child:Row(mainAxisSize:MainAxisSize.min,children:[InkWell(onTap:enabled?()=>switchTab558(i):null,onDoubleTap:enabled?()=>renameTab558(i,canEdit):null,child:Padding(padding:const EdgeInsets.symmetric(horizontal:12,vertical:8),child:Text(tabs558[i].name))),if(tabs558.length>1)IconButton(tooltip:'タブを閉じる',padding:EdgeInsets.zero,visualDensity:VisualDensity.compact,onPressed:enabled?()=>closeTab558(i,canEdit):null,icon:const Icon(Icons.close,size:15))]))) ])),IconButton(tooltip:'新規ワークフロー',onPressed:enabled&&tabs558.length<12?addTab558:null,icon:const Icon(Icons.add,size:18))]));
 void recordPreview558(String graph,String inputNode,String inputPrompt,int generation,List<GeneratedImage> images,Set<String> before,{List<GeneratedAudio470> audio=const [],List<GeneratedVideo443> video=const []}){if(!mounted)return;setState((){previewGraph558=graph;previewNode558=inputNode;previewPrompt558=inputPrompt;previewTab558=tab558.id;previewGeneration558=generation;previewIds558..clear()..addAll(images.where((v)=>v.workflow468&&!before.contains(v.promptId)).map((v)=>v.promptId))..addAll(audio.where((v)=>v.sink559!=null&&!before.contains(v.promptId)).map((v)=>v.promptId))..addAll(video.where((v)=>v.sink559!=null&&!before.contains(v.promptId)).map((v)=>v.promptId));});}

 final workflow=TextEditingController(),node=TextEditingController(),prompt=TextEditingController(),customModule=TextEditingController(),sdPrompt=TextEditingController(),sdNegative=TextEditingController(),sdSeed=TextEditingController(text:'42');int sdSize=512,sdSteps=20,rgbSize=256,videoFrames443=17,videoFps443=8;bool videoMode443=false;int mixedEdge451=128;bool committing=false,numpyTensor=false,torchTensor=false;
 CudaDevice545? cudaImageDevice545;
 GraphicsDevice546? graphicsImageDevice546;
 String? cudaSavedUuid546,vulkanSavedUuid548,metalSavedId549;
 int canvasRevision469=0;
 Catalog467 catalog467=emptyCatalog467;
 String catalogModule467='';bool catalogNumpy467=false,catalogTorch467=false;
 Catalog467 get currentCatalog467=>customModule.text.trim()==catalogModule467&&numpyTensor==catalogNumpy467&&torchTensor==catalogTorch467?catalog467:emptyCatalog467;
 void clearCatalog467(){catalog467=emptyCatalog467;catalogModule467='';}
 void moduleChanged467(){if(catalog467.isNotEmpty&&customModule.text.trim()!=catalogModule467&&mounted)setState(clearCatalog467);}
 late Future<bool> imageReady445,videoReady445;
 @override void initState(){super.initState();customModule.addListener(moduleChanged467);if(widget.graphMode){node.addListener(previewControlsChanged558);prompt.addListener(previewControlsChanged558);workflow.text=diffusionAvailable&&(privateWorkflowSupported||bundledWorkflowAvailable)?jsonEncode({'1':{'class_type':'CheckpointLoaderSimple','inputs':{'ckpt_name':diffusionCheckpointAliases.first}},'2':{'class_type':'CLIPTextEncode','inputs':{'text':'landscape','clip':['1',1]}},'3':{'class_type':'CLIPTextEncode','inputs':{'text':'blur','clip':['1',1]}},'4':{'class_type':'EmptyLatentImage','inputs':{'width':512,'height':384,'batch_size':1}},'5':{'class_type':'KSampler','inputs':{'model':['1',0],'positive':['2',0],'negative':['3',0],'latent_image':['4',0],'seed':123,'steps':12,'cfg':6.5,'sampler_name':'euler_ancestral','scheduler':'karras','denoise':1}},'6':{'class_type':'VAEDecode','inputs':{'samples':['5',0],'vae':['1',2]}},'7':{'class_type':'SaveImage','inputs':{'images':['6',0],'filename_prefix':'AVS'}}}):jsonEncode({'1':{'class_type':'EmptyImage','inputs':{'width':rgbSize,'height':rgbSize*3~/4,'batch_size':1,'color':0x102030}},'2':{'class_type':'ImageInvert','inputs':{'image':['1',0]}},'3':{'class_type':'SaveImage','inputs':{'images':['2',0],'filename_prefix':'AVS互換ノードテスト'}}});tabs558.add(_ComfyTab558(++tabSerial558,'Workflow 1',workflow.text));}_refreshModels445();if(!widget.graphMode&&diffusionCudaAvailable)_restoreCuda546();if(!widget.graphMode&&diffusionGraphicsInventoryAvailable546){_restoreVulkan548();_restoreMetal549();}}
 Future<void> _restoreCuda546()async{try{final uuid=await savedCudaDevice546();if(mounted&&!committing&&cudaImageDevice545==null)setState(()=>cudaSavedUuid546=uuid);}catch(e){if(mounted)debugPrint('CUDA GPU設定: $e');}}
 Future<void> _restoreVulkan548()async{try{final uuid=await savedVulkanDevice548();if(mounted&&!committing&&graphicsImageDevice546==null)setState(()=>vulkanSavedUuid548=uuid);}catch(e){if(mounted)debugPrint('Vulkan GPU設定: $e');}}
 Future<void> _restoreMetal549()async{try{final id=await savedMetalDevice549();if(mounted&&!committing&&graphicsImageDevice546==null)setState(()=>metalSavedId549=id);}catch(e){if(mounted)debugPrint('Metal GPU設定: $e');}}
 void _refreshModels445(){imageReady445=diffusionModelPresent().catchError((Object _)=>false);videoReady445=diffusionVideo443Present().catchError((Object _)=>false);}
 void previewControlsChanged558(){if(mounted)setState((){});}
 @override void dispose(){workflow.dispose();node.removeListener(previewControlsChanged558);prompt.removeListener(previewControlsChanged558);node.dispose();prompt.dispose();customModule.removeListener(moduleChanged467);customModule.dispose();sdPrompt.dispose();sdNegative.dispose();sdSeed.dispose();super.dispose();}
 @override Widget build(BuildContext context){final s=DockServices.of(context),a=s.ai;if(a==null)return const SizedBox.shrink();return ListenableBuilder(listenable:Listenable.merge([a,s.jobs,environmentTasks,comfyUpstream479]),builder:(context,_){final enabled=!a.busy&&!committing;
 final results=<Widget>[
 if(widget.graphMode&&a.workflowRecipe!=null)Text(a.workflowRecipe!['kind']=='diffusion_batch'?'複数出力: ${a.workflowRecipe!["model"]} / ${(a.workflowRecipe!["outputs"] as List).length}枚':'検証済み: ${a.workflowRecipe!["model"]} / ${a.workflowRecipe!["width"]} × ${a.workflowRecipe!["height"]}'),
  if(widget.graphMode&&a.workflowRecipe?['dependencyPlan'] is Map)Text('必要な依存関係（実行未検証）: ' + ((a.workflowRecipe!['dependencyPlan'] as Map)['dependencies'] as List).map((v)=>'${v["name"]}: ${v["metadata_version"]??"未導入"}').join(", ")),
  if(widget.graphMode)for(final audio in a.generatedAudio470)Card(key:ValueKey(audio.promptId),child:Padding(padding:const EdgeInsets.all(8),child:Column(children:[
    GeneratedAudioPreview470(audio:audio,enabled:enabled&&!s.playing&&!s.busy),
    Draggable<GeneratedAudioDrag470>(data:GeneratedAudioDrag470(audio,s.snapshot['revision'] as int,a.generation),maxSimultaneousDrags:enabled&&s.writable&&!s.playing?1:0,feedback:const Material(child:Chip(avatar:Icon(Icons.music_note),label:Text('生成音声'))),child:ListTile(leading:const Icon(Icons.audio_file),title:Text(audio.label),subtitle:Text('${audio.seconds.toStringAsFixed(2)}秒 / ${audio.rate} Hz / ${audio.channels}ch・タイムラインへドラッグ'))),
    FilledButton.tonal(onPressed:enabled&&s.writable&&s.registerGeneratedAudio470!=null?()async{setState(()=>committing=true);try{await s.registerGeneratedAudio470!(audio,s.snapshot['revision'] as int,a.generation);}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}}:null,child:const Text('素材プールへ登録')),
    TextButton(onPressed:enabled?()async{setState(()=>committing=true);try{final loc=await getSaveLocation(suggestedName:'${audio.promptId}.wav',acceptedTypeGroups:[const XTypeGroup(label:'WAV',extensions:['wav'])]);if(loc!=null&&mounted)await XFile.fromData(audio.bytes,name:'${audio.promptId}.wav',mimeType:'audio/wav').saveTo(loc.path);}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}}:null,child:const Text('WAVを保存')),
    TextButton(onPressed:enabled?()=>a.removeGeneratedAudio470(audio):null,child:const Text('破棄'))]))),
  if(a.error.isNotEmpty)Text(a.error),for(final video in a.generatedVideos443.where((v)=>widget.graphMode==(v.sink559!=null)))Card(key:ValueKey(video.promptId),child:Padding(padding:const EdgeInsets.all(8),child:Column(children:[GeneratedVideoPreview445(key:ValueKey(video.promptId),video:video,enabled:enabled&&!s.playing&&!s.busy),Draggable<GeneratedVideoDrag443>(data:GeneratedVideoDrag443(video,s.snapshot['revision'] as int,a.generation),maxSimultaneousDrags:enabled&&s.writable?1:0,feedback:const Material(child:Chip(avatar:Icon(Icons.movie_outlined),label:Text('生成動画'))),child:ListTile(leading:const Icon(Icons.movie_outlined,size:40),title:const Text('生成動画・タイムラインにドラッグ'),subtitle:Text('${(video.durationMs/1000).toStringAsFixed(2)} 秒 / ${video.prompt}'))),FilledButton.tonal(onPressed:enabled&&s.writable&&s.registerGeneratedVideo443!=null?()async{setState(()=>committing=true);try{await s.registerGeneratedVideo443!(video,s.snapshot['revision'] as int,a.generation);}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}}:null,child:const Text('素材プールへ登録')),TextButton.icon(onPressed:enabled?()async{setState(()=>committing=true);try{final loc=await getSaveLocation(suggestedName:'${video.promptId}.avi',acceptedTypeGroups:[const XTypeGroup(label:'AVI',extensions:['avi'])]);if(loc!=null&&mounted)await XFile.fromData(video.bytes,name:'${video.promptId}.avi',mimeType:'video/x-msvideo').saveTo(loc.path);}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}}:null,icon:const Icon(Icons.save_alt),label:const Text('動画を保存')),TextButton(onPressed:enabled?()=>a.removeGeneratedVideo443(video):null,child:const Text('破棄'))]))),for(final item in a.generatedImages.where((v)=>v.workflow468==widget.graphMode))Card(child:Padding(padding:const EdgeInsets.all(8),child:Column(children:[Draggable<GeneratedImageDrag435>(data:GeneratedImageDrag435(item,s.snapshot['revision'] as int,a.generation),maxSimultaneousDrags:enabled&&s.writable?1:0,feedback:Material(child:Image.memory(item.image.png,width:120,height:90,fit:BoxFit.contain)),child:Image.memory(item.image.png,height:180,fit:BoxFit.contain)),Text(item.image.candidate.title,maxLines:2,overflow:TextOverflow.ellipsis),const Text('画像をタイムラインにドラッグできます'),Text('${item.image.width} × ${item.image.height}'),Text('生成ID: ${item.promptId}'),FilledButton.tonal(onPressed:enabled&&s.writable&&s.registerGenerated!=null?()async{setState(()=>committing=true);try{await s.registerGenerated!(item,s.snapshot['revision'] as int,a.generation);if(mounted)aiNotice(context,'素材プールへ登録しました');}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}}:null,child:const Text('確認して素材プールへ登録')),if(widget.graphMode)TextButton.icon(onPressed:enabled?()async{
    setState(()=>committing=true);
    try{
      final name='${item.promptId}.png';
      File? destination;Directory? privateRoot;
      if(Platform.isAndroid||Platform.isIOS){
        privateRoot=Directory('${(await platform.applicationDataRoot()).path}/exports');
      }else{
        final loc=await getSaveLocation(suggestedName:name,acceptedTypeGroups:[const XTypeGroup(label:'PNG',extensions:['png'],uniformTypeIdentifiers:['public.png'])]);
        if(loc==null)return;destination=File(loc.path);
      }
      if(!mounted)return;
      final saved=await writeComfyPng790(item.image.png,destination:destination,privateRoot:privateRoot);
      if(mounted)aiNotice(context,'PNG を保存しました: ${saved.path}');
    }catch(e){if(mounted)aiNotice(context,e);}
    finally{if(mounted)setState(()=>committing=false);}
  }:null,icon:const Icon(Icons.save_alt),label:const Text('PNGを保存')),
TextButton(onPressed:enabled?()=>a.removeGenerated(item):null,child:const Text('破棄'))]))),];
 if(widget.graphMode){
  final nativeRunEnabled=enabled&&!comfyUpstream479.backendRunning483&&environmentTasks.active==null;
  final preset=TextButton.icon(key:const ValueKey('comfy-preset-open469'),onPressed:enabled?()async{
    final generation=a.generation;
    bool canEdit()=>mounted&&context.mounted&&!committing&&!a.busy&&a.generation==generation&&DockServices.of(context).ai==a;
    final preset=await showDialog<WorkflowPreset468>(context:context,barrierDismissible:false,builder:(_)=>WorkflowPresetDialog469(canEdit:canEdit,capture:(name,family)=>WorkflowPreset468(name,family,workflow.text,customModule.text.trim(),torchTensor?'torch':numpyTensor?'numpy':'rgb',rgbSize,mixedEdge451,node.text,prompt.text)));
    if(preset==null||!canEdit())return;
    setState((){clearCatalog467();workflow.text=preset.graph;customModule.text=preset.module;node.text=preset.node;prompt.text=preset.prompt;rgbSize=preset.edge;mixedEdge451=preset.mixedEdge;numpyTensor=preset.mode=='numpy';torchTensor=preset.mode=='torch';tab558.positions.clear();tab558.groups.clear();canvasRevision469++;});
  }:null,icon:const Icon(Icons.folder_open),label:const Text('プリセット'));
  final validate=FilledButton.icon(onPressed:nativeRunEnabled&&(internalWorkflowBridgeAvailable||privateWorkflowSupported)?()async{final w=workflow.text,n=node.text,p=prompt.text;if(privateWorkflowSupported&&!await privateWorkflowPresent()){if(!context.mounted||!await setupPrivateWorkflow(context))return;}if(!context.mounted||a.busy||workflow.text!=w||node.text!=n||prompt.text!=p)return;final latest=DockServices.of(context);if(latest.ai!=a)return;await a.validateInternalWorkflow(latest.jobs,w,n,p);}:null,icon:const Icon(Icons.auto_awesome),label:const Text('内蔵ワークフロー検証'));
  final compatibleRun=FilledButton(onPressed:nativeRunEnabled?()async{
      setState(()=>committing=true);
      final original=workflow.text,module=customModule.text.trim(),generation=a.generation,useTensor=numpyTensor,useTorch=torchTensor,selectedRgbSize=rgbSize,selectedMixedEdge451=mixedEdge451;
      try{
        final raw=jsonDecode(original);final graph=raw is Map&&raw.length==1&&raw.containsKey('prompt')?raw['prompt']:raw;
        if(graph is! Map<String,dynamic>)throw const FormatException('API形式グラフが必要です');
        final portable=module.isEmpty&&!useTensor&&!useTorch&&portableComfyGraph758(graph);
        final audio470=graph.values.any((n)=>n is Map&&n['class_type']=='SaveAudio');
        if(audio470&&(!privateTorchSupported||!useTorch||module.isEmpty))throw const FormatException('AUDIOはデスクトップPyTorchと承認済みカスタムモジュールが必要です');
        final mixed450=module.isNotEmpty&&graph.values.any((n)=>n is Map&&['ImageScale','ImageScaleBy','AVSLoadImage','AVSBlendSolidImages'].contains(n['class_type']));
        if(mixed450&&!((useTensor&&privateWorkflowSupported)||(useTorch&&privateTorchSupported)))throw const FormatException('混在IMAGEグラフはデスクトップのNumPyまたはPyTorchを選択してください');
        final inputEdge450=mixed450?selectedMixedEdge451:selectedRgbSize;
        if(node.text.trim().isNotEmpty||prompt.text.trim().isNotEmpty)throw const FormatException('限定ノード実行ではJSONに直接入力してください');
        if(!portable&&privateWorkflowSupported&&!await privateWorkflowPresent()){if(!context.mounted||!await setupPrivateWorkflow(context))return;}
        Map<String,dynamic> request=portable?{'op':'portable_graph758','workflow':graph,'images':<String,dynamic>{}}:{'op':'builtin','workflow':graph};Object? poolRevision;
        final loadIds=graph.entries.where((entry)=>entry.value is Map&&(entry.value['class_type']=='AVSLoadImage'||portable&&entry.value['class_type']=='LoadImage')).map((entry)=>entry.key).toList()..sort();
        if(loadIds.isNotEmpty){
          if((useTensor&&!privateWorkflowSupported)||(useTorch&&!privateTorchSupported))throw const FormatException('選択したテンソル環境は未対応です');
          if(loadIds.length>4||graph.length>16||loadIds.any((id)=>!RegExp(r'^[A-Za-z0-9_:-]{1,64}$').hasMatch(id)))throw const FormatException('選択画像ノード数・識別子不正');
          final images=<String,dynamic>{};var totalPixels=0;
          for(final id in loadIds){
            final inputs=graph[id]['inputs'];final load=graph[id]['class_type']=='LoadImage';
            if(inputs is! Map||(load?(inputs.length!=1||inputs['image'] is! String||(inputs['image'] as String).length>512):inputs.isNotEmpty))throw const FormatException('画像入力ノードの形式が不正です');
            if(!context.mounted||a.busy||a.generation!=generation||workflow.text!=original)return;
            final service=DockServices.of(context),revision=service.snapshot['revision'];
            final selected=service.items('assets').where((v)=>v['id']==service.selectedAssetId&&v['kind']=='image'&&v['path'] is String&&!(v['path'] as String).startsWith('avs-live://')).firstOrNull;
            final choice=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title:Text('入力画像: $id'),content:Text(portable&&load?'最大${inputEdge450}pxに縮小し、元の透過情報をMASK端子に渡します。':'最大${inputEdge450}pxに縮小し、透過部分は白背景に合成します。'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('取消')),if(selected!=null)TextButton(onPressed:()=>Navigator.pop(ctx,'pool'),child:Text('素材プール: ${selected['name']}')),FilledButton(onPressed:()=>Navigator.pop(ctx,'file'),child:const Text('ファイルを選択'))]));
            if(choice==null||!context.mounted||a.busy||a.generation!=generation||workflow.text!=original)return;
            XFile? file;FileStat? poolStamp;File? poolFile;
            if(choice=='pool'){
              final latest=DockServices.of(context);if(selected==null||latest.snapshot['revision']!=revision||latest.selectedAssetId!=selected['id']||latest.ai!=a)return;
              if(poolRevision!=null&&poolRevision!=revision)return;poolRevision=revision;
              final path=selected['path'] as String;poolFile=File(path);poolStamp=await poolFile.stat();if(poolStamp.type!=FileSystemEntityType.file)throw StateError('選択素材が見つかりません');file=XFile(path);
            }else{file=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'画像',extensions:['png','jpg','jpeg','webp','bmp'],uniformTypeIdentifiers:['public.image'])]);}
            if(file==null||!context.mounted||a.busy||a.generation!=generation||workflow.text!=original)return;
            if(await file.length()>MeshTexture.maxInputBytes)throw const FormatException('画像容量上限');
            final bytes=await file.readAsBytes();
            final rgb=portable&&load?await loadPortableComfyImage789(bytes,dimensionLimit:inputEdge450):(await MeshTexture.fromEncoded(bytes,dimensionLimit:inputEdge450)).toJson();
            if(poolFile!=null&&poolStamp!=null){final after=await poolFile.stat();if(after.size!=poolStamp.size||after.modified!=poolStamp.modified)throw StateError('選択素材が変更されました');if(!context.mounted||DockServices.of(context).snapshot['revision']!=poolRevision)return;}
            totalPixels+=(rgb['width'] as int)*(rgb['height'] as int);if(totalPixels>1024*1024)throw const FormatException('入力画像の合計画素数上限（1,048,576）');
            images[id]=rgb;
          }
          if(!context.mounted||a.busy||a.generation!=generation||workflow.text!=original||(poolRevision!=null&&DockServices.of(context).snapshot['revision']!=poolRevision))return;
          if(portable){request['images']=images;}
          else if(useTorch){final selected=await prepareTorchGraph(context,graph,module:module,images:images,mixedEdge451:mixed450?selectedMixedEdge451:128);if(selected==null)return;request=selected;}
          else if(useTensor){final selected=await prepareNumpyGraph(context,graph,module:module,images:images,mixedEdge451:mixed450?selectedMixedEdge451:128);if(selected==null)return;request=selected;}
          else{request={'op':'pixel_graph','workflow':graph,'images':images};}
        }else if(privateTorchSupported&&useTorch){
          if(!context.mounted)return;final selected=await prepareTorchGraph(context,graph,module:module,mixedEdge451:mixed450?selectedMixedEdge451:128);if(selected==null)return;request=selected;
        }else if(privateWorkflowSupported&&useTensor){
          if(!context.mounted)return;final selected=await prepareNumpyGraph(context,graph,module:module,mixedEdge451:mixed450?selectedMixedEdge451:128);if(selected==null)return;request=selected;
        }else if(privateWorkflowSupported&&module.isNotEmpty){
          if(!await privateWheelsPresent()){if(!context.mounted||!await setupPrivateWheelBundle(context))return;}
          final plan=await PrivateWorkflowJob().run({'op':'custom_plan','workflow':graph,'module':module});
          final lock=plan['lock'] as Map<String,dynamic>;
          if(!context.mounted||!await approveWheelCode(context,lock,'$module のカスタムノード実行'))return;
          request={'op':'custom_execute','workflow':graph,'module':module,'lock':lock,'approved':true};
        }
        if(!context.mounted||a.busy||a.generation!=generation||workflow.text!=original||customModule.text.trim()!=module||numpyTensor!=useTensor||torchTensor!=useTorch||rgbSize!=selectedRgbSize||mixedEdge451!=selectedMixedEdge451)return;
        final latest=DockServices.of(context);if(latest.ai!=a||(poolRevision!=null&&latest.snapshot['revision']!=poolRevision))return;
        final before={...a.generatedImages.map((v)=>v.promptId),...a.generatedAudio470.map((v)=>v.promptId)};await a.executePrivateGraph(latest.jobs,request);if(a.generation==generation&&latest.jobs.get(comfyJob)?.status==ProductionStatus.succeeded)recordPreview558(original,node.text,prompt.text,generation,a.generatedImages,before,audio:a.generatedAudio470);
      }catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}
    }:null,child:const Text('限定互換ノード実行'));
  final singleRun=FilledButton(onPressed:nativeRunEnabled?()async{
      setState(()=>committing=true);final w=workflow.text,n=node.text,p=prompt.text,generation=a.generation;
      bool unchanged()=>context.mounted&&!a.busy&&a.generation==generation&&workflow.text==w&&node.text==n&&prompt.text==p&&DockServices.of(context).ai==a;
      try{
        if(privateWorkflowSupported&&!await privateWorkflowPresent()){if(!context.mounted||!await setupPrivateWorkflow(context))return;}
        if(!unchanged())return;
        final recipe=await compileInternalWorkflow(w,n,p),alias=recipe['model'];
        if(alias is! String||!diffusionCheckpointAliases.contains(alias))throw const FormatException('対応するSD 1.5チェックポイント名を指定してください');
        if(!unchanged())return;
        if(!await diffusionModelPresent(modelAlias:alias)){if(!unchanged()||!await setupDiffusion(context,model:true,modelAlias:alias))return;}
        if(!unchanged())return;
        final request=<String,dynamic>{for(final key in ['model','prompt','negative','width','height','steps','seed','cfg','sampler','scheduler'])key:recipe[key]};
        final before=a.generatedImages.map((v)=>v.promptId).toSet();final sinks=parseGraph435(w).entries.where((e)=>e.value['class_type']=='SaveImage').toList();await a.generateDiffusion(DockServices.of(context).jobs,request,workflow468:true,workflowSink558:sinks.length==1?sinks.single.key:null);if(context.mounted&&a.generation==generation&&DockServices.of(context).jobs.get(comfyJob)?.status==ProductionStatus.succeeded)recordPreview558(w,n,p,generation,a.generatedImages,before);
      }catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}
    }:null,child:const Text('基本7ノードでSD 1.5画像生成'));
  final batchRun=FilledButton(onPressed:nativeRunEnabled?()async{
      setState(()=>committing=true);final w=workflow.text,n=node.text,p=prompt.text,generation=a.generation;
      bool unchanged()=>context.mounted&&!a.busy&&a.generation==generation&&workflow.text==w&&node.text==n&&prompt.text==p&&DockServices.of(context).ai==a;
      try{
        if(privateWorkflowSupported&&!await privateWorkflowPresent()){if(!context.mounted||!await setupPrivateWorkflow(context))return;}
        if(!unchanged())return;
        final plan=await compileInternalWorkflow(w,n,p,batch:true),alias=plan['model'];
        if(alias is! String||!diffusionCheckpointAliases.contains(alias)||plan['kind']!='diffusion_batch')throw const FormatException('対応する複数出力グラフが必要です');
        if(!unchanged())return;
        if(!await diffusionModelPresent(modelAlias:alias)){if(!unchanged()||!await setupDiffusion(context,model:true,modelAlias:alias))return;}
        if(!unchanged())return;
        final before=a.generatedImages.map((v)=>v.promptId).toSet();await a.generateDiffusionBatch(DockServices.of(context).jobs,plan);if(context.mounted&&a.generation==generation&&DockServices.of(context).jobs.get(comfyJob)?.status==ProductionStatus.succeeded)recordPreview558(w,n,p,generation,a.generatedImages,before);
      }catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}
    }:null,child:const Text('複数出力SD 1.5画像生成（最大4枚）'));
  Future<void> runVideo559()async{
   setState(()=>committing=true);final w=workflow.text,n=node.text,p=prompt.text,generation=a.generation;
   bool unchanged()=>mounted&&context.mounted&&!a.busy&&a.generation==generation&&workflow.text==w&&node.text==n&&prompt.text==p&&DockServices.of(context).ai==a&&!comfyUpstream479.backendRunning483;
   try{if(n.trim().isNotEmpty||p.trim().isNotEmpty)throw const FormatException('動画ノード内でプロンプトを指定してください');final plan=videoGraph559(w);
    if(!await diffusionVideo443Present())throw StateError('モデルライブラリで動画モデルを導入・検査してください');if(!unchanged())return;
    final before={...a.generatedImages.map((v)=>v.promptId),...a.generatedVideos443.map((v)=>v.promptId)};final jobs=DockServices.of(context).jobs;
    await a.generateVideo443(jobs,plan.$2,sink559:plan.$1,label559:plan.$3);if(unchanged()&&jobs.get(comfyJob)?.status==ProductionStatus.succeeded)recordPreview558(w,n,p,generation,a.generatedImages,before,video:a.generatedVideos443);
   }catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}
  }
  Future<void> setupNativeModel559(Future<bool> Function() action)async{if(!nativeRunEnabled)return;setState(()=>committing=true);try{await action();}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}}
  final compatibleAvailable=privateWorkflowSupported||bundledWorkflowAvailable;
  final diffusionGraphAvailable=diffusionAvailable&&compatibleAvailable;
  return ValueListenableBuilder<TextEditingValue>(valueListenable:workflow,builder:(context,value,_){
   final route=comfyRunRoute557(value.text);
   final portableAvailable=customModule.text.trim().isEmpty&&!numpyTensor&&!torchTensor&&portableComfyText758(value.text);
   final VoidCallback? run=switch(route){ComfyRunRoute557.compatible=>(compatibleAvailable||portableAvailable)?compatibleRun.onPressed:null,ComfyRunRoute557.diffusion=>diffusionGraphAvailable?singleRun.onPressed:null,ComfyRunRoute557.batch=>diffusionGraphAvailable?batchRun.onPressed:null,ComfyRunRoute557.video559=>nativeRunEnabled&&diffusionVideo443Available?runVideo559:null,ComfyRunRoute557.invalid=>null};
   return ComfyWorkspace557(
    enabled:enabled,run:run,runLabel:route.label,
    active:s.jobs.get(comfyJob)?.active==true,
    stop:()=>s.jobs.cancel(comfyJob),
    status:a.error.isNotEmpty?a.error:comfyUpstream479.backendRunning483?'公式セッション稼働・停止待ち':s.jobs.get(comfyJob)?.message??'',
    progress:(s.jobs.get(comfyJob)?.percent??0)/100,
    resultCount:a.generatedAudio470.length+a.generatedImages.where((v)=>v.workflow468).length+a.generatedVideos443.where((v)=>v.sink559!=null).length,
    preset:preset.onPressed,
    tabs:tabBar558(nativeRunEnabled,()=>mounted&&context.mounted&&!committing&&!a.busy&&!comfyUpstream479.backendRunning483),
    nodes:[ComfyNodeLibrary558(types:[...workflowTemplates435.keys,...currentCatalog467.keys],enabled:nativeRunEnabled,onAdd:(type){try{final g=parseGraph435(workflow.text);if(g.length>=128)throw const FormatException('最大128ノード');var id=1;while(g.containsKey('n$id')){id++;}g['n$id']={'class_type':type,'inputs':Map<String,dynamic>.of(workflowTemplates435[type]??defaults467(type,currentCatalog467))};checkGraph435(g,currentCatalog467);workflow.text=jsonEncode(g);}catch(e){aiNotice(context,e);}})],
    models:[ComfyModelLibrary559(enabled:nativeRunEnabled&&!comfyUpstream479.busy,canMutate:()=>!a.busy&&!comfyUpstream479.busy&&!comfyUpstream479.backendRunning483&&environmentTasks.active==null,acquire:compatibleAvailable?(source)=>acquireComfyModels478(context,source):null),if(diffusionVideo443Available)TextButton.icon(onPressed:nativeRunEnabled?()async{setState(()=>committing=true);try{final f=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'動画モデル',extensions:['safetensors'],uniformTypeIdentifiers:['public.data'])]);if(f!=null&&context.mounted)await setupDiffusion(context,model:true,localModel:f,video443:true);}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}}:null,icon:const Icon(Icons.movie_outlined),label:const Text('AVS動画モデルを選択・推論検査')),const Text('AVS専用ランタイムのモデル導入・推論検査'),if(llamaAvailable)TextButton.icon(onPressed:nativeRunEnabled?()=>setupNativeModel559(()=>importLocalLlamaModel(context)):null,icon:const Icon(Icons.smart_toy_outlined),label:const Text('LLM / GGUFを選択')),if(whisperAvailable)TextButton.icon(onPressed:nativeRunEnabled?()=>setupNativeModel559(()=>setupWhisperModel(context)):null,icon:const Icon(Icons.subtitles_outlined),label:const Text('Whisperモデルを選択')),if(diffusionAvailable)TextButton.icon(onPressed:nativeRunEnabled?()=>setupNativeModel559(()=>importLocalDiffusionModel(context)):null,icon:const Icon(Icons.image_outlined),label:const Text('画像生成モデルを選択')),const Text('チェックポイント（AVS内蔵対応モデル）'),if(diffusionAvailable)for(final alias in diffusionCheckpointAliases)ListTile(dense:true,leading:const Icon(Icons.view_in_ar),title:Text(alias),subtitle:const Text('モデル導入・実行時に検証'),onTap:nativeRunEnabled?()async{setState(()=>committing=true);try{await setupDiffusion(context,model:true,modelAlias:alias);}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}}:null),if(compatibleAvailable)TextButton.icon(onPressed:nativeRunEnabled&&environmentTasks.active==null?()async{setState(()=>committing=true);try{final f=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'ComfyUI workflow JSON',extensions:['json'])]);if(f==null||!context.mounted)return;if(await f.length()>8*1024*1024)throw const FormatException('ワークフローJSON容量上限');final source=jsonDecode(await f.readAsString());if(source is! Map<String,dynamic>)throw const FormatException('ワークフローJSON形式不正');if(context.mounted)await acquireComfyModels478(context,source);}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}}:null,icon:const Icon(Icons.download),label:const Text('公式テンプレートから不足モデルを確認'))],
    queue:[if(s.jobs.get(comfyJob)?.active==true)ListTile(leading:const Icon(Icons.hourglass_top),title:Text(s.jobs.get(comfyJob)!.message),subtitle:LinearProgressIndicator(value:s.jobs.get(comfyJob)!.percent/100),trailing:IconButton(tooltip:'中断',onPressed:()=>s.jobs.cancel(comfyJob),icon:const Icon(Icons.stop))),if(s.jobs.get(comfyJob)?.active!=true)const ListTile(title:Text('実行中のジョブなし')),const Text('実行履歴（共通生成ジョブ・セッション内）'),for(final job in s.jobs.history558.where((j)=>j.dock==comfyJob).toList().reversed)ListTile(dense:true,leading:Icon(job.status==ProductionStatus.succeeded?Icons.check_circle_outline:job.status==ProductionStatus.cancelled?Icons.cancel_outlined:Icons.error_outline),title:Text('#${job.id} ${job.message}'),subtitle:Text('${job.percent}%'))],
    runActions:[validate,if(compatibleAvailable||portableAvailable)compatibleRun,if(diffusionGraphAvailable)...[singleRun,batchRun],if(diffusionVideo443Available)FilledButton(onPressed:nativeRunEnabled&&route==ComfyRunRoute557.video559?runVideo559:null,child:const Text('AVS 動画生成'))],
    templates:[
     TextButton.icon(onPressed:enabled?(){
       workflow.text=jsonEncode({'a':{'class_type':'AVSLoadImage','inputs':<String,dynamic>{}},'region':{'class_type':'PrimitiveBoundingBox','inputs':{'x':0,'y':0,'width':256,'height':256}},'crop':{'class_type':'ImageCropV2','inputs':{'image':['a',0],'crop_region':['region',0]}},'p':{'class_type':'PreviewImage','inputs':{'images':['crop',0]}}});
       node.clear();prompt.clear();customModule.clear();setState((){numpyTensor=false;torchTensor=false;tab558.positions.clear();tab558.groups.clear();canvasRevision469++;});
     }:null,icon:const Icon(Icons.crop),label:const Text('選択画像を切り抜いてプレビュー')),
     if(diffusionVideo443Available)TextButton.icon(onPressed:nativeRunEnabled?(){workflow.text=videoTemplate559;node.clear();prompt.clear();customModule.clear();setState((){tab558.positions.clear();tab558.groups.clear();canvasRevision469++;});}:null,icon:const Icon(Icons.movie_outlined),label:const Text('AVS 動画生成・保存（2ノード）')),
     if(compatibleAvailable)...[
    TextButton(onPressed:enabled?(){workflow.text=jsonEncode({'1':{'class_type':'EmptyImage','inputs':{'width':rgbSize,'height':rgbSize*3~/4,'batch_size':1,'color':0x102030}},'2':{'class_type':'ImageInvert','inputs':{'image':['1',0]}},'3':{'class_type':'SaveImage','inputs':{'images':['2',0],'filename_prefix':'AVS互換ノードテスト'}}});node.clear();prompt.clear();customModule.clear();setState((){tab558.positions.clear();tab558.groups.clear();canvasRevision469++;});}:null,child:const Text('互換ノードのテスト例を入力')),
    TextButton(onPressed:enabled?(){workflow.text=jsonEncode({'a':{'class_type':'EmptyImage','inputs':{'width':128,'height':96,'batch_size':1,'color':0xff0000}},'b':{'class_type':'EmptyImage','inputs':{'width':128,'height':96,'batch_size':1,'color':0x0000ff}},'mix':{'class_type':'AVSBlendSolidImages','inputs':{'a':['a',0],'b':['b',0],'weight':50}},'invert':{'class_type':'ImageInvert','inputs':{'image':['mix',0]}},'saveA':{'class_type':'SaveImage','inputs':{'images':['mix',0],'filename_prefix':'Blend'}},'saveB':{'class_type':'SaveImage','inputs':{'images':['invert',0],'filename_prefix':'Invert'}}});node.clear();prompt.clear();customModule.clear();setState((){tab558.positions.clear();tab558.groups.clear();canvasRevision469++;});}:null,child:const Text('分岐・単色ブレンド・複数出力の例')),
    TextButton(onPressed:enabled?(){workflow.text=jsonEncode({'a':{'class_type':'AVSLoadImage','inputs':<String,dynamic>{}},'resize':{'class_type':'ImageScale','inputs':{'image':['a',0],'upscale_method':'bilinear','width':512,'height':512,'crop':'center'}},'save':{'class_type':'SaveImage','inputs':{'images':['resize',0],'filename_prefix':'AVS resize'}}});node.clear();prompt.clear();customModule.clear();setState((){tab558.positions.clear();tab558.groups.clear();canvasRevision469++;});setState((){rgbSize=1024;numpyTensor=false;torchTensor=false;});}:null,child:const Text('選択画像の中央クロップ・リサイズ例（環境導入不要）')),
    TextButton(onPressed:enabled?(){workflow.text=jsonEncode({'a':{'class_type':'AVSLoadImage','inputs':<String,dynamic>{}},'b':{'class_type':'ImageInvert','inputs':{'image':['a',0]}},'mix':{'class_type':'AVSBlendSolidImages','inputs':{'a':['a',0],'b':['b',0],'weight':25}},'saveA':{'class_type':'SaveImage','inputs':{'images':['b',0],'filename_prefix':'反転'}},'saveB':{'class_type':'SaveImage','inputs':{'images':['mix',0],'filename_prefix':'ブレンド'}}});node.clear();prompt.clear();customModule.clear();setState((){tab558.positions.clear();tab558.groups.clear();canvasRevision469++;});setState((){if(rgbSize>512)rgbSize=512;});}:null,child:const Text('選択画像の反転・ブレンド例を入力')),
    TextButton(onPressed:enabled?(){workflow.text=jsonEncode({'a':{'class_type':'AVSLoadImage','inputs':<String,dynamic>{}},'b':{'class_type':'ImageInvert','inputs':{'image':['a',0]}},'save':{'class_type':'SaveImage','inputs':{'images':['b',0],'filename_prefix':'高解像度反転'}}});node.clear();prompt.clear();customModule.clear();setState((){tab558.positions.clear();tab558.groups.clear();canvasRevision469++;});setState(()=>rgbSize=1024);}:null,child:const Text('1024px 単一出力の例を入力')),
     ],
     if(diffusionGraphAvailable)...[
    TextButton(onPressed:enabled?(){workflow.text=jsonEncode({'1':{'class_type':'CheckpointLoaderSimple','inputs':{'ckpt_name':diffusionCheckpointAliases.first}},'2':{'class_type':'CLIPTextEncode','inputs':{'text':'landscape','clip':['1',1]}},'3':{'class_type':'CLIPTextEncode','inputs':{'text':'blur','clip':['1',1]}},'4':{'class_type':'EmptyLatentImage','inputs':{'width':512,'height':384,'batch_size':1}},'5':{'class_type':'KSampler','inputs':{'model':['1',0],'positive':['2',0],'negative':['3',0],'latent_image':['4',0],'seed':123,'steps':12,'cfg':6.5,'sampler_name':'euler_ancestral','scheduler':'karras','denoise':1}},'6':{'class_type':'VAEDecode','inputs':{'samples':['5',0],'vae':['1',2]}},'7':{'class_type':'SaveImage','inputs':{'images':['6',0],'filename_prefix':'AVS'}}});node.clear();prompt.clear();customModule.clear();setState((){tab558.positions.clear();tab558.groups.clear();canvasRevision469++;});}:null,child:const Text('SD 1.5 基本7ノード例を入力')),
    TextButton(onPressed:enabled?(){final g=<String,dynamic>{'1':{'class_type':'CheckpointLoaderSimple','inputs':{'ckpt_name':diffusionCheckpointAliases.first}},'2':{'class_type':'CLIPTextEncode','inputs':{'text':'landscape','clip':['1',1]}},'3':{'class_type':'CLIPTextEncode','inputs':{'text':'blur','clip':['1',1]}},'4':{'class_type':'EmptyLatentImage','inputs':{'width':256,'height':256,'batch_size':1}}};for(var i=0;i<2;i++){g['sample$i']={'class_type':'KSampler','inputs':{'model':['1',0],'positive':['2',0],'negative':['3',0],'latent_image':['4',0],'seed':123+i,'steps':12,'cfg':6.5,'sampler_name':'euler_ancestral','scheduler':'karras','denoise':1}};g['decode$i']={'class_type':'VAEDecode','inputs':{'samples':['sample$i',0],'vae':['1',2]}};g['save$i']={'class_type':'SaveImage','inputs':{'images':['decode$i',0],'filename_prefix':'AVS $i'}};}workflow.text=jsonEncode(g);node.clear();prompt.clear();customModule.clear();setState((){tab558.positions.clear();tab558.groups.clear();canvasRevision469++;});}:null,child:const Text('SD 1.5 複数出力例を入力')),
     ],
    ],
    settings:[
  const ComfyUpstreamControl479(),
  if(privateWorkflowSupported||bundledWorkflowAvailable)ComfyRegistryControl485(currentWorkflow:()=>workflow.text),
  if(privateWorkflowSupported||bundledWorkflowAvailable)Wrap(spacing:6,children:[
    TextButton.icon(onPressed:enabled&&environmentTasks.active==null&&!comfyUpstream479.backendRunning483?()async{
      setState(()=>committing=true);
      try{
        final f=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'ComfyUI workflow JSON',extensions:['json'])]);
        if(f==null||!context.mounted)return;
        if(await f.length()>8*1024*1024)throw const FormatException('ワークフローJSON容量上限');
        final source=jsonDecode(await f.readAsString());
        if(source is! Map<String,dynamic>)throw const FormatException('ワークフローJSON形式不正');
        if(context.mounted)await acquireComfyModels478(context,source);
      }catch(e){if(context.mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}
    }:null,icon:const Icon(Icons.download),label:const Text('不足モデル')),
    if(privateTorchSupported)TextButton.icon(onPressed:nativeRunEnabled&&environmentTasks.active==null?()async{
      setState(()=>committing=true);
      try{if(await setupTorchWheelBundle(context)&&mounted)setState(clearCatalog467);}catch(e){if(context.mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}
    }:null,icon:const Icon(Icons.extension),label:const Text('カスタムノード依存の導入')),
    if(privateTorchSupported)TextButton.icon(onPressed:nativeRunEnabled&&environmentTasks.active==null?()async{
      setState(()=>committing=true);
      try{if(await updateTorchWheelBundle478(context)&&mounted)setState(clearCatalog467);}catch(e){if(context.mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}
    }:null,icon:const Icon(Icons.update),label:const Text('依存を更新')),
  ]),
  if(environmentTasks.active==comfyModelsEnvironment478||environmentTasks.active==torchWheelEnvironment)...[
    const LinearProgressIndicator(),Text(environmentTasks.state(environmentTasks.active!)?.message??''),
    if(environmentTasks.canCancel(environmentTasks.active!))TextButton(onPressed:()=>environmentTasks.cancelActive(environmentTasks.active!),child:const Text('中断')),
  ],
     if(!internalWorkflowBridgeAvailable&&!privateWorkflowSupported)const Text('内蔵Python ABI未接続'),
     if(compatibleAvailable)...[
    DropdownButtonFormField<int>(key:ValueKey(rgbSize),isExpanded:true,initialValue:rgbSize,decoration:const InputDecoration(labelText:'標準ノード・選択画像 最大長辺'),items:const [DropdownMenuItem(value:256,child:Text('256 px')),DropdownMenuItem(value:512,child:Text('512 px')),DropdownMenuItem(value:1024,child:Text('1024 px（合計画素数制限あり）'))],onChanged:enabled?(v)=>setState(()=>rgbSize=v??256):null),
    if(privateWorkflowSupported)SwitchListTile(title:const Text('NumPy IMAGEテンソル（標準1024px）'),subtitle:const Text('CPU float32・限定カスタムノードは混在時512pxまで／PyTorch非対応'),value:numpyTensor,onChanged:enabled?(v)=>setState((){clearCatalog467();numpyTensor=v;if(v)torchTensor=false;}):null),
    if(privateTorchSupported)SwitchListTile(title:const Text('PyTorch IMAGE / AUDIOテンソル'),subtitle:Text(platform.environmentLlamaRid=='osx-arm64'?'CPU／Metal（混在IMAGE・AUDIOの対応カスタムノード、試験的）・混在IMAGEは512pxまで':'CPU・限定カスタムノード混在時512pxまで／拡散推論未対応'),value:torchTensor,onChanged:enabled?(v)=>setState((){clearCatalog467();torchTensor=v;if(v)numpyTensor=false;}):null),
    if(privateWorkflowSupported&&(numpyTensor||torchTensor))DropdownButtonFormField<int>(key:ValueKey(mixedEdge451),isExpanded:true,initialValue:mixedEdge451,decoration:const InputDecoration(labelText:'標準・カスタム混在 IMAGE 最大長辺'),items:const [DropdownMenuItem(value:128,child:Text('128 px（従来互換）')),DropdownMenuItem(value:512,child:Text('512 px（累計画素予算あり）'))],onChanged:enabled?(v)=>setState(()=>mixedEdge451=v??128):null),
    if(privateWorkflowSupported)TextField(controller:customModule,enabled:enabled,maxLength:80,decoration:const InputDecoration(labelText:'カスタムノードのモジュール（空欄は標準互換ノード）',border:InputBorder.none)),
    if(privateWorkflowSupported)TextButton.icon(onPressed:enabled?()async{
      final module=customModule.text.trim(),original=workflow.text,nt=numpyTensor,tt=torchTensor;
      if(module.isEmpty){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('モジュール名を入力してください')));return;}
      setState(()=>committing=true);
      try{
        final catalog=await customCatalog466(context,module,numpy:nt,torch:tt);
        if(!context.mounted||!mounted||catalog==null||a.busy||workflow.text!=original||customModule.text.trim()!=module||numpyTensor!=nt||torchTensor!=tt)return;
        final nodes=catalog['nodes'] as List;final parsedCatalog467=parseCatalog467(nodes);
        final selected=await showDialog<Map>(context:context,builder:(ctx)=>AlertDialog(title:const Text('対応カスタムノード一覧'),content:SizedBox(width:480,height:380,child:Column(mainAxisSize:MainAxisSize.min,children:[Text('対応候補 ${nodes.length}件・非対応 ${catalog['skipped']}件。実行時に再検査します。'),Flexible(child:ListView(shrinkWrap:true,children:[for(final n in nodes)ListTile(title:Text(n['name'].toString()),subtitle:Text('${(n['inputs'] as List).map((p)=>"${p['name']}: ${p['kind']}${p['required']==true?'':' (任意)'}").join(', ')} → ${(n['outputs'] as List).join(', ')}'),onTap:()=>Navigator.pop(ctx,n as Map))]))])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('取消')),TextButton(onPressed:()=>Navigator.pop(ctx,<String,dynamic>{}),child:const Text('型情報のみ更新'))]));
        if(!context.mounted||!mounted||selected==null||a.busy||workflow.text!=original||customModule.text.trim()!=module||numpyTensor!=nt||torchTensor!=tt)return;
        final graph=original.trim().isEmpty?<String,dynamic>{}:parseGraph435(original);
        if(selected.isEmpty){checkGraph435(graph,parsedCatalog467);setState((){catalog467=parsedCatalog467;catalogModule467=module;catalogNumpy467=nt;catalogTorch467=tt;});return;}
        if(graph.length>=128)throw const FormatException('最大128ノード');
        var i=1;while(graph.containsKey('n$i')){i++;}
        final type=selected['name'] as String;graph['n$i']={'class_type':type,'inputs':defaults467(type,parsedCatalog467)};
        checkGraph435(graph,parsedCatalog467);setState((){catalog467=parsedCatalog467;catalogModule467=module;catalogNumpy467=nt;catalogTorch467=tt;});workflow.text=jsonEncode(graph);
      }catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}
      finally{if(mounted)setState(()=>committing=false);}
    }:null,icon:const Icon(Icons.list_alt),label:const Text('承認してカスタムノード一覧を取得・追加')),

    const Text('ImageScale／ImageScaleBy：標準RGB／デスクトップNumPy・PyTorchで nearest-exact／bilinear に対応。テンソルはfloat32を維持します。承認済みカスタムノードと混在可能（CPU／Apple Silicon Metal試験対応・128pxまたは512px、SaveImageを最大4個）。各出力を個別に素材登録・D&Dできます。'),
    const Text('AVSLoadImage は実行時に画像を選択します（最大4枚・標準RGB／NumPy／PyTorch標準ノードは長辺256〜1024px・入力と出力は各合計1,048,576画素まで・透過は白背景・先頭フレーム・ブレンドは同寸法）。カスタム混在時は選択した長辺128pxまたは512px以下。画像パスをJSONに指定しません。'),
     ],
     if(diffusionGraphAvailable)...[
    const Text('同一チェックポイント・基本7ノードの分岐を順次実行。全出力成功後に公開します。ControlNet・LoRA・img2imgは未対応。'),
    const Text('対応チェックポイント2種・設定で選択した演算器・256〜512px・batch=1。CFG／Euler・Euler ancestral／normal・karrasを反映します。ComfyUIとの画素一致は保証しません。'),
     ],
    ],
    advanced:[
  ExpansionTile(title:const Text('API JSON（詳細編集）'),maintainState:true,children:[TextField(controller:workflow,enabled:enabled,minLines:3,maxLines:10,maxLength:2000000,decoration:const InputDecoration(labelText:'API形式ワークフローJSON（画像実行はSaveImage）',border:InputBorder.none))]),
  TextField(controller:node,enabled:enabled,maxLength:100,decoration:const InputDecoration(labelText:'テキスト入力ノードID（空欄なら元のグラフ）',border:InputBorder.none)),
  TextField(controller:prompt,enabled:enabled,minLines:2,maxLines:4,maxLength:2000,decoration:const InputDecoration(labelText:'差し替え指示',border:InputBorder.none)),
  if(!internalWorkflowBridgeAvailable&&!privateWorkflowSupported)const Text('内蔵Python ABI未接続'),
    ],
    results:results,
    nativeCanvas:WorkflowCanvas435(mediaPreviews559:previewGraph558==value.text&&previewTab558==tab558.id&&previewGeneration558==a.generation&&previewNode558==node.text&&previewPrompt558==prompt.text?{
      for(final audio in a.generatedAudio470)if(previewIds558.contains(audio.promptId)&&audio.sink559!=null)audio.sink559!:ComfyMediaPreview559(key:ValueKey(audio.promptId),audio:audio,enabled:enabled&&!s.playing&&!s.busy),
      for(final video in a.generatedVideos443)if(previewIds558.contains(video.promptId)&&video.sink559!=null)video.sink559!:ComfyMediaPreview559(key:ValueKey(video.promptId),video:video,enabled:enabled&&!s.playing&&!s.busy),
    }:const {},controller:workflow,key:ValueKey(canvasRevision469),enabled:enabled,catalog:currentCatalog467,fillViewport:true,savedPositions:tab558.positions,savedGroups:tab558.groups,run:run,stop:()=>s.jobs.cancel(comfyJob),previews:previewGraph558==value.text&&previewTab558==tab558.id&&previewGeneration558==a.generation&&previewNode558==node.text&&previewPrompt558==prompt.text?{for(final image in a.generatedImages)if(previewIds558.contains(image.promptId)&&image.sink558!=null)image.sink558!:image.image.png}:const {}),
    officialCanvas:const ComfyFrontendPreview482(key:ValueKey('comfy-official-preview482'),height:400,fillWorkspace:true),
   );
  });
 }
 return ListView(padding:const EdgeInsets.all(8),children:[
  if(!widget.graphMode&&s.jobs.get(comfyJob)?.active==true)...[LinearProgressIndicator(value:(s.jobs.get(comfyJob)?.percent??0)/100),Text(s.jobs.get(comfyJob)?.message??''),TextButton(onPressed:()=>s.jobs.cancel(comfyJob),child:const Text('中断'))],
  if(!widget.graphMode) ...[Wrap(spacing:6,children:[for(final d in ['ComfyUI互換','AI作曲・編曲','音声・会話','映像・音声解析'])TextButton(onPressed:s.openDock==null?null:()=>s.openDock!(d),child:Text(d))]),const Text('ネイティブ生成。音声・文字起こしは各専用ドックへ。')],
  if(!widget.graphMode)...[const Divider(),SegmentedButton<bool>(segments:const [ButtonSegment(value:false,label:Text('画像')),ButtonSegment(value:true,label:Text('動画'))],selected:{videoMode443},onSelectionChanged:enabled?(v)=>setState((){videoMode443=v.single;if(videoMode443){sdSize=sdSize.clamp(256,512).toInt();sdSteps=sdSteps.clamp(1,30).toInt();}}):null),Text(videoMode443?'ネイティブ動画生成':'ネイティブ画像生成',style:Theme.of(context).textTheme.titleSmall),
  if(diffusionAvailable)Row(children:[Expanded(child:FutureBuilder<bool>(future:videoMode443?videoReady445:imageReady445,builder:(context,snapshot)=>Text(snapshot.connectionState!=ConnectionState.done?'導入記録を確認中':snapshot.hasError?'導入記録を確認できません':snapshot.data==true?'導入記録あり（実生成時に再検査）':'未導入・再検査が必要'))),IconButton(tooltip:'モデル導入状態を再確認',onPressed:enabled?()=>setState(_refreshModels445):null,icon:const Icon(Icons.refresh))]),
  if(!diffusionAvailable)const Text('このOSのネイティブ拡散モデル推論は未接続です。'),
  if(videoMode443&&!diffusionVideo443Available)const Text('このOSの動画生成ABIは未接続です。'),
  if(diffusionAvailable&&(!videoMode443||diffusionVideo443Available))...[
    if(videoMode443)...[Text('未登録の生成動画 ${a.generatedVideos443.length}/2 件（登録・破棄で整理。ファイル保存は結果を保持）'),const Text('動画対応の単一safetensorsモデル（別管理）を選択してください。複数ファイル構成や音声付き動画は未対応。'),FilledButton.tonalIcon(onPressed:enabled?()async{setState(()=>committing=true);try{final file=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'動画対応safetensors',extensions:['safetensors'],uniformTypeIdentifiers:['public.data'])]);if(file!=null&&mounted)await setupDiffusion(context,model:true,localModel:file,video443:true);}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState((){committing=false;_refreshModels445();});}}:null,icon:const Icon(Icons.folder_open),label:const Text('動画用モデルを選択・生成検査')),Wrap(spacing:6,children:[for(final frames in [5,9,17,33])ChoiceChip(label:Text('$frames フレーム'),selected:videoFrames443==frames,onSelected:enabled?(_)=>setState(()=>videoFrames443=frames):null)]),Wrap(spacing:6,children:[for(final fps in [8,12,16,24,30])ChoiceChip(label:Text('$fps fps'),selected:videoFps443==fps,onSelected:enabled?(_)=>setState(()=>videoFps443=fps):null)]),Text('生成時間の目安 ${(videoFrames443/videoFps443).toStringAsFixed(2)} 秒')],
    const Text('単一チェックポイント・設定で選択した演算器。こちらはグラフを使用しない直接生成です。'),
    if(!videoMode443&&diffusionCudaAvailable)Wrap(spacing:6,children:[
      TextButton.icon(onPressed:enabled?()async{
        setState(()=>committing=true);
        try{final devices=await diffusionCudaInventory545();if(!mounted||!context.mounted)return;
          final selected=await showDialog<CudaDevice545>(context:context,builder:(c)=>SimpleDialog(title:const Text('CUDA GPUを選択（VRAM実測）'),children:[for(final gpu in devices)SimpleDialogOption(onPressed:()=>Navigator.pop(c,gpu),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(gpu.label),Text(gpu.memoryLabel),Text(gpu.uuid,style:Theme.of(c).textTheme.bodySmall)]))]));
          if(selected!=null&&mounted){await saveCudaDevice546(selected.uuid);if(mounted)setState((){cudaImageDevice545=selected;cudaSavedUuid546=selected.uuid;graphicsImageDevice546=null;});}
        }catch(e){if(mounted&&context.mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}
      }:null,icon:const Icon(Icons.memory),label:Text(cudaImageDevice545?.label??(cudaSavedUuid546!=null?'保存済みCUDA GPU':'CUDA GPUを選択'))),
      TextButton(onPressed:enabled?()async{setState(()=>committing=true);try{await saveCudaDevice546(null);if(mounted)setState((){cudaImageDevice545=null;cudaSavedUuid546=null;});}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}}:null,child:const Text('既定に戻す')),
    ]),
    if(!videoMode443&&diffusionGraphicsInventoryAvailable546)Wrap(spacing:6,children:[
      TextButton.icon(onPressed:enabled?()async{setState(()=>committing=true);try{
        final devices=await diffusionGraphicsInventory546();if(!mounted||!context.mounted)return;
        final chosen=await showDialog<GraphicsDevice546>(context:context,builder:(c)=>SimpleDialog(title:const Text('Vulkan / Metal GPUを選択'),children:[for(final gpu in devices)SimpleDialogOption(onPressed:()=>Navigator.pop(c,gpu),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(gpu.name),Text(gpu.memoryLabel),Text(gpu.uuid!=null?'物理UUID確認済み・保存可能':gpu.metalBootId!=null?'OS起動中の物理識別・アプリ再起動後も保持':'アプリ起動中のみ')]))]));
        if(chosen!=null&&mounted){
          if(chosen.name.toLowerCase().startsWith('vulkan'))await saveVulkanDevice548(chosen.uuid);else await saveMetalDevice549(chosen.metalBootId);
          if(mounted)setState((){graphicsImageDevice546=chosen;if(chosen.name.toLowerCase().startsWith('vulkan'))vulkanSavedUuid548=chosen.uuid;else metalSavedId549=chosen.metalBootId;});
        }
      }catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}}:null,icon:const Icon(Icons.memory),label:Text(graphicsImageDevice546?.name??(vulkanSavedUuid548!=null?'保存済みVulkan GPU':metalSavedId549!=null?'保存済みMetal GPU':'Vulkan / Metal GPUを選択'))),
      TextButton(onPressed:enabled?()async{setState(()=>committing=true);try{await saveVulkanDevice548(null);await saveMetalDevice549(null);if(mounted)setState((){graphicsImageDevice546=null;vulkanSavedUuid548=null;metalSavedId549=null;});}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}}:null,child:const Text('自動選択')), 
    ]),
    if(!videoMode443&&metalSavedId549!=null)const Text('Metalの保存設定は同じOS起動中のみ有効です。OS再起動後はGPUを再選択してください。'),
    if(!videoMode443&&graphicsImageDevice546!=null)Text('${graphicsImageDevice546!.memoryLabel}（選択時・識別情報がないGPUはアプリ起動中のみ）'),
    if(!videoMode443&&cudaImageDevice545!=null)Text('${cudaImageDevice545!.memoryLabel}（選択時の値・生成時に再検査）'),
    TextField(controller:sdPrompt,enabled:enabled,maxLength:2000,maxLines:3,decoration:const InputDecoration(labelText:'生成プロンプト',border:InputBorder.none)),
    TextField(controller:sdNegative,enabled:enabled,maxLength:2000,decoration:const InputDecoration(labelText:'ネガティブプロンプト',border:InputBorder.none)),
    TextField(controller:sdSeed,enabled:enabled,keyboardType:TextInputType.number,maxLength:18,decoration:const InputDecoration(labelText:'Seed',border:InputBorder.none)),
    Wrap(spacing:6,children:[for(final size in [256,384,512,if(!videoMode443)...[640,768,896,1024]])ChoiceChip(label:Text('$size × $size'),selected:sdSize==size,onSelected:enabled?(_)=>setState(()=>sdSize=size):null)]),
    Text('ステップ: $sdSteps'),Slider(value:sdSteps.toDouble(),min:1,max:videoMode443?30:60,divisions:videoMode443?29:59,onChanged:enabled?(v)=>setState(()=>sdSteps=v.round()):null),
    FilledButton(onPressed:enabled?()async{
      setState(()=>committing=true);final generation=a.generation,p=sdPrompt.text,n=sdNegative.text,seed=int.tryParse(sdSeed.text),size=sdSize,steps=sdSteps,frames=videoFrames443,fps=videoFps443;
      try{if(seed==null||seed<0||p.trim().isEmpty)throw const FormatException('プロンプト・Seedを確認してください');
        if(videoMode443){if(!await diffusionVideo443Present())throw StateError('先に動画用モデルを選択・生成検査してください');if(!context.mounted||a.busy||a.generation!=generation)return;await a.generateVideo443(DockServices.of(context).jobs,{'prompt':p,'negative':n,'seed':seed,'width':size,'height':size,'steps':steps,'frames':frames,'fps':fps});return;}
        if(!await diffusionModelPresent()){if(!context.mounted||!await setupDiffusion(context,model:true))return;}
        if(!context.mounted||a.busy||a.generation!=generation||sdPrompt.text!=p||sdNegative.text!=n||int.tryParse(sdSeed.text)!=seed||sdSize!=size||sdSteps!=steps)return;
        final backend=await currentDiffusionBackend();final uuid=backend=='cuda'?await savedCudaDevice546():null;
        final graphics=graphicsImageDevice546;final vulkanUuid=backend=='vulkan'?await savedVulkanDevice548():null;final metalId=backend=='metal'?await savedMetalDevice549():null;
        if(!context.mounted||a.busy||a.generation!=generation)return;
        if(graphics!=null&&(backend=='vulkan'||backend=='metal')&&!graphics.name.toLowerCase().startsWith(backend))throw StateError('画像生成演算器が変更されました。GPUを再選択してください');
        final latest=DockServices.of(context);if(latest.ai!=a)return;await a.generateDiffusion(latest.jobs,{'prompt':p,'negative':n,'seed':seed,'width':size,'height':size,'steps':steps,if(uuid!=null)'cuda_uuid545':uuid,if(vulkanUuid!=null)'vulkan_uuid548':vulkanUuid,if(metalId!=null)'metal_boot_id549':metalId,if(metalId==null&&vulkanUuid==null&&graphics!=null&&const ['vulkan','metal'].contains(backend))'graphics_device546':graphics.name});
      }catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState((){committing=false;_refreshModels445();});}
    }:null,child:Text(videoMode443?'内蔵拡散モデルで動画生成':'内蔵拡散モデルで画像生成')),
  ]],...results,
 ]);});}
}
class MediaAnalysisDock extends StatefulWidget{const MediaAnalysisDock({super.key});@override State<MediaAnalysisDock> createState()=>_MediaAnalysisDockState();}
class _MediaAnalysisDockState extends State<MediaAnalysisDock>{
 bool committing=false;
 String language797='auto';
 @override Widget build(BuildContext context){final s=DockServices.of(context),a=s.ai;if(a==null)return const SizedBox.shrink();return ListenableBuilder(listenable:Listenable.merge([a,s.jobs,environmentTasks]),builder:(context,_){final asset=s.items('assets').where((v)=>v['id']==s.selectedAssetId&&['audio','video'].contains(v['kind'])).firstOrNull,p=a.mediaProposal,enabled=!a.busy&&!committing;
 final rawSaved=mediaAnalysisLegacy555(asset,'MediaAnalysis');
 final saved=validMediaAnalysis555(rawSaved);
 final selected=selectedPlacements(s),clip=selected.length==1?selected.single:null;
 final subtitleAsset=clip==null ? null : placementAsset(s,clip);
 final subtitleText=mediaAnalysisSubtitle555(subtitleAsset);
 final link=mediaAnalysisLegacy555(clip,'subtitle_link439');
 final linkStatus=link is Map?link['status']:null;
 final followLabels=const {'linked':'元素材に追従','outside':'トリム範囲外・非表示','collision':'他のクリップと重なるため追従保留','source_unavailable':'元素材を追従できない状態','manual':'手動編集・追従解除'};
 final paused=clip==null?0:s.items('nodes').where((n){final l=n['legacy'] is Map?n['legacy']['subtitle_link439']:null;return l is Map&&l['source']==clip['id']&&['collision','source_unavailable'].contains(l['status']);}).length;
 final subtitleReady=clip!=null && asset!=null && clip['asset']==asset['id'] && clip['parent']==null && saved!=null && (saved['segments'] as List).isNotEmpty;
 return ListView(padding:const EdgeInsets.all(8),children:[if(clip!=null&&subtitleText!=null)Card(child:ListTile(title:const Text('選択字幕'),subtitle:Text('$subtitleText\n${followLabels[linkStatus]??"旧字幕・追従対象外"}'),trailing:IconButton(tooltip:'字幕の文章を編集',onPressed:enabled&&s.writable&&!s.playing&&s.transfers.editable(clip['id'] as String)?()async{setState(()=>committing=true);try{await editSubtitle437(context,clip['id'] as String,s.snapshot['revision'] as int,subtitleText);}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}}:null,icon:const Icon(Icons.edit_outlined)))),Text('映像・音声解析',style:Theme.of(context).textTheme.titleMedium),const Text('素材元ファイルの時間を解析（配置・トリム・ミックスは対象外）。WAV・Opus・対応動画内PCM音声。最大60分（4分以下に分割して文字起こし）。映像シーン検出は未移植。'),if(paused>0)Text('追従保留の字幕 $paused 件。字幕レーンの衝突や元素材の状態を確認してください。'),Text(asset==null?'素材プールで音声・動画を選択':'対象：${asset['name']}'),Text(!whisperAvailable?'モバイル内蔵whisper未接続':bundledWhisperAvailable?'時刻付き文字起こし：同梱Whisper CPU・分割実行':'時刻付き文字起こし：AVS管理下のwhisper.cpp'),
 FilledButton(onPressed:enabled&&s.writable&&asset!=null?()=>a.analyzeMedia(s.jobs,asset,s.snapshot['revision'] as int,transcribe:false):null,child:const Text('選択素材を解析')),
 if(whisperAvailable)DropdownButtonFormField<String>(initialValue:language797,decoration:const InputDecoration(labelText:'文字起こしの言語'),items:[for(final entry in whisperLanguages797.entries)DropdownMenuItem(value:entry.key,child:Text(entry.value))],onChanged:enabled?(value){if(value!=null)setState(()=>language797=value);}:null),
 FilledButton.tonal(onPressed:enabled&&s.writable&&asset!=null&&whisperAvailable?()async{
   final id=asset['id'],revision=s.snapshot['revision'] as int,language=language797;
   if(!await whisperModelPresent()){if(!context.mounted||!await setupWhisperModel(context))return;}
   if(!context.mounted)return;final latest=DockServices.of(context);
   if(latest.selectedAssetId!=id||latest.snapshot['revision']!=revision||latest.ai!=a||a.busy||!latest.writable)return;
   await a.analyzeMedia(latest.jobs,asset,revision,transcribe:true,language:language);
 }:null,child:const Text('文字起こし付きで解析')),
 if(s.jobs.get(mediaAnalysisJob)?.active==true)...[LinearProgressIndicator(value:s.jobs.get(mediaAnalysisJob)!.percent/100),Text('${s.jobs.get(mediaAnalysisJob)!.percent}%（PCM準備・分割推論）'),TextButton(onPressed:()=>s.jobs.cancel(mediaAnalysisJob),child:const Text('中断（PCM準備中は処理完了後）'))],
 if(a.error.isNotEmpty)Text(a.error),if(rawSaved!=null&&saved==null)const Text('保存済み解析データが不正です。素材を再解析してください。'),if(saved!=null)...[_result(context,saved,'保存済み解析'),FilledButton.tonalIcon(onPressed:enabled&&s.writable&&!s.playing&&clip!=null&&subtitleReady?()async{setState(()=>committing=true);try{await publishSubtitles436(context,clip['id'] as String,s.snapshot['revision'] as int);}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}}:null,icon:const Icon(Icons.subtitles_outlined),label:const Text('文字起こしを字幕として配置')),if(!subtitleReady)const Text('保存済み文字起こしのあるルート動画・音声クリップをタイムラインで1件選択してください。')],if(p!=null)...[_result(context,p.analysis,'解析候補・未保存'),FilledButton.tonal(onPressed:enabled&&s.writable&&s.acceptMedia!=null&&asset?['id']==p.id&&s.snapshot['revision']==p.revision?()async{setState(()=>committing=true);try{await s.acceptMedia!(p,a.generation);if(mounted)aiNotice(context,'解析結果を保存しました');}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}}:null,child:const Text('確認して素材へ保存')),TextButton(onPressed:enabled?a.clearMedia:null,child:const Text('候補を破棄'))],
 ]);});}
 Widget _result(BuildContext context,Map<String,dynamic> result,String title){final segments=(result['segments'] as List).cast<Map<String,dynamic>>(),silence=(result['silence'] as List).cast<Map<String,dynamic>>();String time(Object? v)=>(v as num).toStringAsFixed(2);return Card(child:Padding(padding:const EdgeInsets.all(8),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Text(title),Text('長さ ${time(result['duration'])} 秒 / ピーク ${time(result['peak'])}'),ExpansionTile(title:Text('無音候補 ${silence.length}件'),children:[for(var i=0;i<silence.length;i+=100)ExpansionTile(title:Text('区間 ${i+1}～${(i+100).clamp(0,silence.length)}'),children:[for(final v in silence.skip(i).take(100))Text('${time(v['start'])} – ${time(v['end'])} 秒')])]),ExpansionTile(title:Text('文字起こし ${segments.length}件'),children:[for(var i=0;i<segments.length;i+=100)ExpansionTile(title:Text('発話 ${i+1}～${(i+100).clamp(0,segments.length)}'),children:[for(final v in segments.skip(i).take(100))ListTile(dense:true,title:Text(v['text'] as String),subtitle:Text('${time(v['start'])} – ${time(v['end'])} 秒'))])]),if(segments.isNotEmpty)TextButton.icon(onPressed:()=>Clipboard.setData(ClipboardData(text:transcriptSrt(segments))),icon:const Icon(Icons.copy),label:const Text('SRTをコピー')),if(segments.isNotEmpty)TextButton.icon(onPressed:()async{try{final loc=await getSaveLocation(suggestedName:'transcript.srt',acceptedTypeGroups:[const XTypeGroup(label:'SRT',extensions:['srt'])]);if(loc!=null)await XFile.fromData(Uint8List.fromList(utf8.encode(transcriptSrt(segments))),name:'transcript.srt',mimeType:'application/x-subrip').saveTo(loc.path);}catch(e){if(context.mounted)aiNotice(context,e);}},icon:const Icon(Icons.save_alt),label:const Text('SRTを保存'))])));}
}
