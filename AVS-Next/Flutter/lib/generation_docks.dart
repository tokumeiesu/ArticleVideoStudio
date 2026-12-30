import 'avs_language822.dart';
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
 Future<void> closeTab558(int index,bool Function() canEdit)async{if(tabs558.length<=1||!canEdit())return;final target=tabs558[index];final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(avsFormat822(context,'format.466174381fd97478',{'v1': (target.name).toString()})),content: Text(avsMessage822(context,'gui.95daf7581dd7e375')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.603bc62f3f34e958')))]));if(!mounted||yes!=true||!canEdit()||!tabs558.contains(target))return;setState((){captureTab558();final current=tab558;tabs558.remove(target);if(identical(current,target)){restoreTab558(index.clamp(0,tabs558.length-1).toInt());}else{tabIndex558=tabs558.indexOf(current);}});}
 Future<void> renameTab558(int index,bool Function() canEdit)async{final t=tabs558[index];var name=t.name;final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.513cfb6c2ae5122f')),content:TextFormField(initialValue:name,maxLength:64,onChanged:(v)=>name=v),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child: Text(avsMessage822(context,'gui.757abcff3a6fdd81')))]));if(mounted&&yes==true&&canEdit()&&tabs558.contains(t)&&name.trim().isNotEmpty&&name.length<=64)setState(()=>t.name=name.trim());}
 Widget tabBar558(bool enabled,bool Function() canEdit)=>SizedBox(height:34,child:Row(children:[Expanded(child:ListView(scrollDirection:Axis.horizontal,children:[for(var i=0;i<tabs558.length;i++)Padding(padding:const EdgeInsets.only(right:2),child:Material(color:i==tabIndex558?Theme.of(context).colorScheme.primaryContainer:Theme.of(context).colorScheme.surfaceContainerLow,child:Row(mainAxisSize:MainAxisSize.min,children:[InkWell(onTap:enabled?()=>switchTab558(i):null,onDoubleTap:enabled?()=>renameTab558(i,canEdit):null,child:Padding(padding:const EdgeInsets.symmetric(horizontal:12,vertical:8),child:Text(tabs558[i].name))),if(tabs558.length>1)IconButton(tooltip:avsMessage822(context,'gui.f52e340b218b8a08'),padding:EdgeInsets.zero,visualDensity:VisualDensity.compact,onPressed:enabled?()=>closeTab558(i,canEdit):null,icon:const Icon(Icons.close,size:15))]))) ])),IconButton(tooltip:avsMessage822(context,'gui.4a713dcb4d1ae357'),onPressed:enabled&&tabs558.length<12?addTab558:null,icon:const Icon(Icons.add,size:18))]));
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
 final notInstalled822=avsText822(context,'未導入','Not installed');
 final results=<Widget>[
 if(widget.graphMode&&a.workflowRecipe!=null)Text(a.workflowRecipe!['kind']=='diffusion_batch'?avsFormat822(context,'format.276361fe40701114',{'v1': (a.workflowRecipe!["model"]).toString(), 'v2': ((a.workflowRecipe!["outputs"] as List).length).toString()}):avsFormat822(context,'format.e254a08b4a9b3c9f',{'v1': (a.workflowRecipe!["model"]).toString(), 'v2': (a.workflowRecipe!["width"]).toString(), 'v3': (a.workflowRecipe!["height"]).toString()})),
  if(widget.graphMode&&a.workflowRecipe?['dependencyPlan'] is Map)Text(avsMessage822(context,'gui.ecfdd363dc6e456a') + ((a.workflowRecipe!['dependencyPlan'] as Map)['dependencies'] as List).map((v)=>'${v["name"]}: ${v["metadata_version"]??notInstalled822}').join(", ")),
  if(widget.graphMode)for(final audio in a.generatedAudio470)Card(key:ValueKey(audio.promptId),child:Padding(padding:const EdgeInsets.all(8),child:Column(children:[
    GeneratedAudioPreview470(audio:audio,enabled:enabled&&!s.playing&&!s.busy),
    Draggable<GeneratedAudioDrag470>(data:GeneratedAudioDrag470(audio,s.snapshot['revision'] as int,a.generation),maxSimultaneousDrags:enabled&&s.writable&&!s.playing?1:0,feedback: Material(child:Chip(avatar:Icon(Icons.music_note),label:Text(avsMessage822(context,'gui.8dccbda9600906ae')))),child:ListTile(leading:const Icon(Icons.audio_file),title:Text(audio.label),subtitle:Text(avsFormat822(context,'format.9ccb4cbf3f616d16',{'v1': (audio.seconds.toStringAsFixed(2)).toString(), 'v2': (audio.rate).toString(), 'v3': (audio.channels).toString()})))),
    FilledButton.tonal(onPressed:enabled&&s.writable&&s.registerGeneratedAudio470!=null?()async{setState(()=>committing=true);try{await s.registerGeneratedAudio470!(audio,s.snapshot['revision'] as int,a.generation);}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}}:null,child: Text(avsMessage822(context,'gui.cf60cb91d36f389b'))),
    TextButton(onPressed:enabled?()async{setState(()=>committing=true);try{final loc=await getSaveLocation(suggestedName:'${audio.promptId}.wav',acceptedTypeGroups:[const XTypeGroup(label:'WAV',extensions:['wav'])]);if(loc!=null&&mounted)await XFile.fromData(audio.bytes,name:'${audio.promptId}.wav',mimeType:'audio/wav').saveTo(loc.path);}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}}:null,child: Text(avsMessage822(context,'gui.070d9147000a00d4'))),
    TextButton(onPressed:enabled?()=>a.removeGeneratedAudio470(audio):null,child: Text(avsMessage822(context,'gui.bd94165e161d5428')))]))),
  if(a.error.isNotEmpty)Text(avsDiagnostic822(context,a.error)),for(final video in a.generatedVideos443.where((v)=>widget.graphMode==(v.sink559!=null)))Card(key:ValueKey(video.promptId),child:Padding(padding:const EdgeInsets.all(8),child:Column(children:[GeneratedVideoPreview445(key:ValueKey(video.promptId),video:video,enabled:enabled&&!s.playing&&!s.busy),Draggable<GeneratedVideoDrag443>(data:GeneratedVideoDrag443(video,s.snapshot['revision'] as int,a.generation),maxSimultaneousDrags:enabled&&s.writable?1:0,feedback: Material(child:Chip(avatar:Icon(Icons.movie_outlined),label:Text(avsMessage822(context,'gui.07301238a100db53')))),child:ListTile(leading:const Icon(Icons.movie_outlined,size:40),title: Text(avsMessage822(context,'gui.810979640ae03cf0')),subtitle:Text(avsFormat822(context,'format.639b39f455ae1796',{'v1': ((video.durationMs / 1000).toStringAsFixed(2)).toString(), 'v2': (video.prompt).toString()})))),FilledButton.tonal(onPressed:enabled&&s.writable&&s.registerGeneratedVideo443!=null?()async{setState(()=>committing=true);try{await s.registerGeneratedVideo443!(video,s.snapshot['revision'] as int,a.generation);}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}}:null,child: Text(avsMessage822(context,'gui.cf60cb91d36f389b'))),TextButton.icon(onPressed:enabled?()async{setState(()=>committing=true);try{final loc=await getSaveLocation(suggestedName:'${video.promptId}.avi',acceptedTypeGroups:[const XTypeGroup(label:'AVI',extensions:['avi'])]);if(loc!=null&&mounted)await XFile.fromData(video.bytes,name:'${video.promptId}.avi',mimeType:'video/x-msvideo').saveTo(loc.path);}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}}:null,icon:const Icon(Icons.save_alt),label: Text(avsMessage822(context,'gui.3ff2d37fb12abe5e'))),TextButton(onPressed:enabled?()=>a.removeGeneratedVideo443(video):null,child: Text(avsMessage822(context,'gui.bd94165e161d5428')))]))),for(final item in a.generatedImages.where((v)=>v.workflow468==widget.graphMode))Card(child:Padding(padding:const EdgeInsets.all(8),child:Column(children:[Draggable<GeneratedImageDrag435>(data:GeneratedImageDrag435(item,s.snapshot['revision'] as int,a.generation),maxSimultaneousDrags:enabled&&s.writable?1:0,feedback:Material(child:Image.memory(item.image.png,width:120,height:90,fit:BoxFit.contain)),child:Image.memory(item.image.png,height:180,fit:BoxFit.contain)),Text(item.image.candidate.title,maxLines:2,overflow:TextOverflow.ellipsis), Text(avsMessage822(context,'gui.486504d78331c725')),Text('${item.image.width} × ${item.image.height}'),Text(avsFormat822(context,'format.94fe0c051eec39d1',{'v1': (item.promptId).toString()})),FilledButton.tonal(onPressed:enabled&&s.writable&&s.registerGenerated!=null?()async{setState(()=>committing=true);try{await s.registerGenerated!(item,s.snapshot['revision'] as int,a.generation);if(mounted)aiNotice(context,'素材プールへ登録しました');}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}}:null,child: Text(avsMessage822(context,'gui.e70132395db457a6'))),if(widget.graphMode)TextButton.icon(onPressed:enabled?()async{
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
  }:null,icon:const Icon(Icons.save_alt),label: Text(avsMessage822(context,'gui.a519805b54ce3d3a'))),
TextButton(onPressed:enabled?()=>a.removeGenerated(item):null,child: Text(avsMessage822(context,'gui.bd94165e161d5428')))]))),];
 if(widget.graphMode){
  final nativeRunEnabled=enabled&&!comfyUpstream479.backendRunning483&&environmentTasks.active==null;
  final preset=TextButton.icon(key:const ValueKey('comfy-preset-open469'),onPressed:enabled?()async{
    final generation=a.generation;
    bool canEdit()=>mounted&&context.mounted&&!committing&&!a.busy&&a.generation==generation&&DockServices.of(context).ai==a;
    final preset=await showDialog<WorkflowPreset468>(context:context,barrierDismissible:false,builder:(_)=>WorkflowPresetDialog469(canEdit:canEdit,capture:(name,family)=>WorkflowPreset468(name,family,workflow.text,customModule.text.trim(),torchTensor?'torch':numpyTensor?'numpy':'rgb',rgbSize,mixedEdge451,node.text,prompt.text)));
    if(preset==null||!canEdit())return;
    setState((){clearCatalog467();workflow.text=preset.graph;customModule.text=preset.module;node.text=preset.node;prompt.text=preset.prompt;rgbSize=preset.edge;mixedEdge451=preset.mixedEdge;numpyTensor=preset.mode=='numpy';torchTensor=preset.mode=='torch';tab558.positions.clear();tab558.groups.clear();canvasRevision469++;});
  }:null,icon:const Icon(Icons.folder_open),label: Text(avsMessage822(context,'gui.48b0d832a6089e4c')));
  final validate=FilledButton.icon(onPressed:nativeRunEnabled&&(internalWorkflowBridgeAvailable||privateWorkflowSupported)?()async{final w=workflow.text,n=node.text,p=prompt.text;if(privateWorkflowSupported&&!await privateWorkflowPresent()){if(!context.mounted||!await setupPrivateWorkflow(context))return;}if(!context.mounted||a.busy||workflow.text!=w||node.text!=n||prompt.text!=p)return;final latest=DockServices.of(context);if(latest.ai!=a)return;await a.validateInternalWorkflow(latest.jobs,w,n,p);}:null,icon:const Icon(Icons.auto_awesome),label: Text(avsMessage822(context,'gui.e3f81062d5ca4b60')));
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
            final choice=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title:Text(avsFormat822(ctx,'generation.inputImage',{'id':id})),content:Text(portable&&load?avsFormat822(context,'format.55fcd3c98a921ba5',{'v1': (inputEdge450).toString()}):avsFormat822(context,'format.dd56c138d46dc4fb',{'v1': (inputEdge450).toString()})),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),if(selected!=null)TextButton(onPressed:()=>Navigator.pop(ctx,'pool'),child:Text(avsFormat822(context,'format.c3b6813f96f6db7f',{'v1': (selected['name']).toString()}))),FilledButton(onPressed:()=>Navigator.pop(ctx,'file'),child: Text(avsMessage822(context,'gui.dddc4daca939f8ce')))]));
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
    }:null,child: Text(avsMessage822(context,'gui.070a24b6d3e50709')));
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
    }:null,child: Text(avsMessage822(context,'gui.3a60fe004050bad7')));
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
    }:null,child: Text(avsMessage822(context,'gui.6b31a328d879baf8')));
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
    models:[ComfyModelLibrary559(enabled:nativeRunEnabled&&!comfyUpstream479.busy,canMutate:()=>!a.busy&&!comfyUpstream479.busy&&!comfyUpstream479.backendRunning483&&environmentTasks.active==null,acquire:compatibleAvailable?(source)=>acquireComfyModels478(context,source):null),if(diffusionVideo443Available)TextButton.icon(onPressed:nativeRunEnabled?()async{setState(()=>committing=true);try{final f=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'動画モデル',extensions:['safetensors'],uniformTypeIdentifiers:['public.data'])]);if(f!=null&&context.mounted)await setupDiffusion(context,model:true,localModel:f,video443:true);}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}}:null,icon:const Icon(Icons.movie_outlined),label: Text(avsMessage822(context,'gui.7fcf2976bb28279e'))), Text(avsMessage822(context,'gui.999f98343be9bf4a')),if(llamaAvailable)TextButton.icon(onPressed:nativeRunEnabled?()=>setupNativeModel559(()=>importLocalLlamaModel(context)):null,icon:const Icon(Icons.smart_toy_outlined),label: Text(avsMessage822(context,'gui.a9f03c73501099b0'))),if(whisperAvailable)TextButton.icon(onPressed:nativeRunEnabled?()=>setupNativeModel559(()=>setupWhisperModel(context)):null,icon:const Icon(Icons.subtitles_outlined),label: Text(avsMessage822(context,'gui.cf34d7c38bd51010'))),if(diffusionAvailable)TextButton.icon(onPressed:nativeRunEnabled?()=>setupNativeModel559(()=>importLocalDiffusionModel(context)):null,icon:const Icon(Icons.image_outlined),label: Text(avsMessage822(context,'gui.4a5e6923c8019f4b'))), Text(avsMessage822(context,'gui.ccf2735b86030277')),if(diffusionAvailable)for(final alias in diffusionCheckpointAliases)ListTile(dense:true,leading:const Icon(Icons.view_in_ar),title:Text(alias),subtitle: Text(avsMessage822(context,'gui.38bb4257ee2c5164')),onTap:nativeRunEnabled?()async{setState(()=>committing=true);try{await setupDiffusion(context,model:true,modelAlias:alias);}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}}:null),if(compatibleAvailable)TextButton.icon(onPressed:nativeRunEnabled&&environmentTasks.active==null?()async{setState(()=>committing=true);try{final f=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'ComfyUI workflow JSON',extensions:['json'])]);if(f==null||!context.mounted)return;if(await f.length()>8*1024*1024)throw const FormatException('ワークフローJSON容量上限');final source=jsonDecode(await f.readAsString());if(source is! Map<String,dynamic>)throw const FormatException('ワークフローJSON形式不正');if(context.mounted)await acquireComfyModels478(context,source);}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}}:null,icon:const Icon(Icons.download),label: Text(avsMessage822(context,'gui.69aafdb846158627')))],
    queue:[if(s.jobs.get(comfyJob)?.active==true)ListTile(leading:const Icon(Icons.hourglass_top),title:Text(s.jobs.get(comfyJob)!.message),subtitle:LinearProgressIndicator(value:s.jobs.get(comfyJob)!.percent/100),trailing:IconButton(tooltip:avsMessage822(context,'gui.436dc09ad9b04fbf'),onPressed:()=>s.jobs.cancel(comfyJob),icon:const Icon(Icons.stop))),if(s.jobs.get(comfyJob)?.active!=true) ListTile(title:Text(avsMessage822(context,'gui.72779d1a0aca10e9'))), Text(avsMessage822(context,'gui.389e7c35e9e56ac7')),for(final job in s.jobs.history558.where((j)=>j.dock==comfyJob).toList().reversed)ListTile(dense:true,leading:Icon(job.status==ProductionStatus.succeeded?Icons.check_circle_outline:job.status==ProductionStatus.cancelled?Icons.cancel_outlined:Icons.error_outline),title:Text('#${job.id} ${job.message}'),subtitle:Text('${job.percent}%'))],
    runActions:[validate,if(compatibleAvailable||portableAvailable)compatibleRun,if(diffusionGraphAvailable)...[singleRun,batchRun],if(diffusionVideo443Available)FilledButton(onPressed:nativeRunEnabled&&route==ComfyRunRoute557.video559?runVideo559:null,child: Text(avsMessage822(context,'gui.5045c50ef76d5ff8')))],
    templates:[
     TextButton.icon(onPressed:enabled?(){
       workflow.text=jsonEncode({'a':{'class_type':'AVSLoadImage','inputs':<String,dynamic>{}},'region':{'class_type':'PrimitiveBoundingBox','inputs':{'x':0,'y':0,'width':256,'height':256}},'crop':{'class_type':'ImageCropV2','inputs':{'image':['a',0],'crop_region':['region',0]}},'p':{'class_type':'PreviewImage','inputs':{'images':['crop',0]}}});
       node.clear();prompt.clear();customModule.clear();setState((){numpyTensor=false;torchTensor=false;tab558.positions.clear();tab558.groups.clear();canvasRevision469++;});
     }:null,icon:const Icon(Icons.crop),label: Text(avsMessage822(context,'gui.7a9e568f8af2aa51'))),
     if(diffusionVideo443Available)TextButton.icon(onPressed:nativeRunEnabled?(){workflow.text=videoTemplate559;node.clear();prompt.clear();customModule.clear();setState((){tab558.positions.clear();tab558.groups.clear();canvasRevision469++;});}:null,icon:const Icon(Icons.movie_outlined),label: Text(avsMessage822(context,'gui.980baca063ae6c0c'))),
     if(compatibleAvailable)...[
    TextButton(onPressed:enabled?(){workflow.text=jsonEncode({'1':{'class_type':'EmptyImage','inputs':{'width':rgbSize,'height':rgbSize*3~/4,'batch_size':1,'color':0x102030}},'2':{'class_type':'ImageInvert','inputs':{'image':['1',0]}},'3':{'class_type':'SaveImage','inputs':{'images':['2',0],'filename_prefix':'AVS互換ノードテスト'}}});node.clear();prompt.clear();customModule.clear();setState((){tab558.positions.clear();tab558.groups.clear();canvasRevision469++;});}:null,child: Text(avsMessage822(context,'gui.61f678ad86b56338'))),
    TextButton(onPressed:enabled?(){workflow.text=jsonEncode({'a':{'class_type':'EmptyImage','inputs':{'width':128,'height':96,'batch_size':1,'color':0xff0000}},'b':{'class_type':'EmptyImage','inputs':{'width':128,'height':96,'batch_size':1,'color':0x0000ff}},'mix':{'class_type':'AVSBlendSolidImages','inputs':{'a':['a',0],'b':['b',0],'weight':50}},'invert':{'class_type':'ImageInvert','inputs':{'image':['mix',0]}},'saveA':{'class_type':'SaveImage','inputs':{'images':['mix',0],'filename_prefix':'Blend'}},'saveB':{'class_type':'SaveImage','inputs':{'images':['invert',0],'filename_prefix':'Invert'}}});node.clear();prompt.clear();customModule.clear();setState((){tab558.positions.clear();tab558.groups.clear();canvasRevision469++;});}:null,child: Text(avsMessage822(context,'gui.07bf14ce7862f2ce'))),
    TextButton(onPressed:enabled?(){workflow.text=jsonEncode({'a':{'class_type':'AVSLoadImage','inputs':<String,dynamic>{}},'resize':{'class_type':'ImageScale','inputs':{'image':['a',0],'upscale_method':'bilinear','width':512,'height':512,'crop':'center'}},'save':{'class_type':'SaveImage','inputs':{'images':['resize',0],'filename_prefix':'AVS resize'}}});node.clear();prompt.clear();customModule.clear();setState((){tab558.positions.clear();tab558.groups.clear();canvasRevision469++;});setState((){rgbSize=1024;numpyTensor=false;torchTensor=false;});}:null,child: Text(avsMessage822(context,'gui.21419bfe072f7dde'))),
    TextButton(onPressed:enabled?(){workflow.text=jsonEncode({'a':{'class_type':'AVSLoadImage','inputs':<String,dynamic>{}},'b':{'class_type':'ImageInvert','inputs':{'image':['a',0]}},'mix':{'class_type':'AVSBlendSolidImages','inputs':{'a':['a',0],'b':['b',0],'weight':25}},'saveA':{'class_type':'SaveImage','inputs':{'images':['b',0],'filename_prefix':'反転'}},'saveB':{'class_type':'SaveImage','inputs':{'images':['mix',0],'filename_prefix':'ブレンド'}}});node.clear();prompt.clear();customModule.clear();setState((){tab558.positions.clear();tab558.groups.clear();canvasRevision469++;});setState((){if(rgbSize>512)rgbSize=512;});}:null,child: Text(avsMessage822(context,'gui.33fb7155d22ccc95'))),
    TextButton(onPressed:enabled?(){workflow.text=jsonEncode({'a':{'class_type':'AVSLoadImage','inputs':<String,dynamic>{}},'b':{'class_type':'ImageInvert','inputs':{'image':['a',0]}},'save':{'class_type':'SaveImage','inputs':{'images':['b',0],'filename_prefix':'高解像度反転'}}});node.clear();prompt.clear();customModule.clear();setState((){tab558.positions.clear();tab558.groups.clear();canvasRevision469++;});setState(()=>rgbSize=1024);}:null,child: Text(avsMessage822(context,'gui.a531d9233ece8fbe'))),
     ],
     if(diffusionGraphAvailable)...[
    TextButton(onPressed:enabled?(){workflow.text=jsonEncode({'1':{'class_type':'CheckpointLoaderSimple','inputs':{'ckpt_name':diffusionCheckpointAliases.first}},'2':{'class_type':'CLIPTextEncode','inputs':{'text':'landscape','clip':['1',1]}},'3':{'class_type':'CLIPTextEncode','inputs':{'text':'blur','clip':['1',1]}},'4':{'class_type':'EmptyLatentImage','inputs':{'width':512,'height':384,'batch_size':1}},'5':{'class_type':'KSampler','inputs':{'model':['1',0],'positive':['2',0],'negative':['3',0],'latent_image':['4',0],'seed':123,'steps':12,'cfg':6.5,'sampler_name':'euler_ancestral','scheduler':'karras','denoise':1}},'6':{'class_type':'VAEDecode','inputs':{'samples':['5',0],'vae':['1',2]}},'7':{'class_type':'SaveImage','inputs':{'images':['6',0],'filename_prefix':'AVS'}}});node.clear();prompt.clear();customModule.clear();setState((){tab558.positions.clear();tab558.groups.clear();canvasRevision469++;});}:null,child: Text(avsMessage822(context,'gui.8d104aeb4aa225da'))),
    TextButton(onPressed:enabled?(){final g=<String,dynamic>{'1':{'class_type':'CheckpointLoaderSimple','inputs':{'ckpt_name':diffusionCheckpointAliases.first}},'2':{'class_type':'CLIPTextEncode','inputs':{'text':'landscape','clip':['1',1]}},'3':{'class_type':'CLIPTextEncode','inputs':{'text':'blur','clip':['1',1]}},'4':{'class_type':'EmptyLatentImage','inputs':{'width':256,'height':256,'batch_size':1}}};for(var i=0;i<2;i++){g['sample$i']={'class_type':'KSampler','inputs':{'model':['1',0],'positive':['2',0],'negative':['3',0],'latent_image':['4',0],'seed':123+i,'steps':12,'cfg':6.5,'sampler_name':'euler_ancestral','scheduler':'karras','denoise':1}};g['decode$i']={'class_type':'VAEDecode','inputs':{'samples':['sample$i',0],'vae':['1',2]}};g['save$i']={'class_type':'SaveImage','inputs':{'images':['decode$i',0],'filename_prefix':'AVS $i'}};}workflow.text=jsonEncode(g);node.clear();prompt.clear();customModule.clear();setState((){tab558.positions.clear();tab558.groups.clear();canvasRevision469++;});}:null,child: Text(avsMessage822(context,'gui.4ce6f61259428eb8'))),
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
    }:null,icon:const Icon(Icons.download),label: Text(avsMessage822(context,'gui.b7b1cd0b05306c13'))),
    if(privateTorchSupported)TextButton.icon(onPressed:nativeRunEnabled&&environmentTasks.active==null?()async{
      setState(()=>committing=true);
      try{if(await setupTorchWheelBundle(context)&&mounted)setState(clearCatalog467);}catch(e){if(context.mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}
    }:null,icon:const Icon(Icons.extension),label: Text(avsMessage822(context,'gui.be1ba76aeeb2fa49'))),
    if(privateTorchSupported)TextButton.icon(onPressed:nativeRunEnabled&&environmentTasks.active==null?()async{
      setState(()=>committing=true);
      try{if(await updateTorchWheelBundle478(context)&&mounted)setState(clearCatalog467);}catch(e){if(context.mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}
    }:null,icon:const Icon(Icons.update),label: Text(avsMessage822(context,'gui.08a56fe5a79d26b7'))),
  ]),
  if(environmentTasks.active==comfyModelsEnvironment478||environmentTasks.active==torchWheelEnvironment)...[
    const LinearProgressIndicator(),Text(environmentTasks.state(environmentTasks.active!)?.message??''),
    if(environmentTasks.canCancel(environmentTasks.active!))TextButton(onPressed:()=>environmentTasks.cancelActive(environmentTasks.active!),child: Text(avsMessage822(context,'gui.436dc09ad9b04fbf'))),
  ],
     if(!internalWorkflowBridgeAvailable&&!privateWorkflowSupported) Text(avsMessage822(context,'gui.2bac988db7353a87')),
     if(compatibleAvailable)...[
    DropdownButtonFormField<int>(key:ValueKey(rgbSize),isExpanded:true,initialValue:rgbSize,decoration: InputDecoration(labelText:avsMessage822(context,'gui.f8006795de70610d')),items: [DropdownMenuItem(value:256,child:Text('256 px')),DropdownMenuItem(value:512,child:Text('512 px')),DropdownMenuItem(value:1024,child:Text(avsMessage822(context,'gui.4db9c0ba0ea4a382')))],onChanged:enabled?(v)=>setState(()=>rgbSize=v??256):null),
    if(privateWorkflowSupported)SwitchListTile(title: Text(avsMessage822(context,'gui.9998cebcb3d076a5')),subtitle: Text(avsMessage822(context,'gui.ed203d1e8d5182c4')),value:numpyTensor,onChanged:enabled?(v)=>setState((){clearCatalog467();numpyTensor=v;if(v)torchTensor=false;}):null),
    if(privateTorchSupported)SwitchListTile(title: Text(avsMessage822(context,'gui.6cf15d5839a26df8')),subtitle:Text(platform.environmentLlamaRid=='osx-arm64'?avsMessage822(context,'gui.7b0f8f0e8057dd03'):avsMessage822(context,'gui.c201c9a7041e548b')),value:torchTensor,onChanged:enabled?(v)=>setState((){clearCatalog467();torchTensor=v;if(v)numpyTensor=false;}):null),
    if(privateWorkflowSupported&&(numpyTensor||torchTensor))DropdownButtonFormField<int>(key:ValueKey(mixedEdge451),isExpanded:true,initialValue:mixedEdge451,decoration: InputDecoration(labelText:avsMessage822(context,'gui.8225c4456b95232c')),items: [DropdownMenuItem(value:128,child:Text(avsMessage822(context,'gui.abe08febfb7a97cf'))),DropdownMenuItem(value:512,child:Text(avsMessage822(context,'gui.36ea8bb6c4a3c71d')))],onChanged:enabled?(v)=>setState(()=>mixedEdge451=v??128):null),
    if(privateWorkflowSupported)TextField(controller:customModule,enabled:enabled,maxLength:80,decoration: InputDecoration(labelText:avsMessage822(context,'gui.b287e14077366fb3'),border:InputBorder.none)),
    if(privateWorkflowSupported)TextButton.icon(onPressed:enabled?()async{
      final module=customModule.text.trim(),original=workflow.text,nt=numpyTensor,tt=torchTensor;
      if(module.isEmpty){ScaffoldMessenger.of(context).showSnackBar( SnackBar(content:Text(avsMessage822(context,'gui.e0603399ace6f4c0'))));return;}
      setState(()=>committing=true);
      try{
        final catalog=await customCatalog466(context,module,numpy:nt,torch:tt);
        if(!context.mounted||!mounted||catalog==null||a.busy||workflow.text!=original||customModule.text.trim()!=module||numpyTensor!=nt||torchTensor!=tt)return;
        final nodes=catalog['nodes'] as List;final parsedCatalog467=parseCatalog467(nodes);
        final optional822=avsText822(context,' (任意)',' (optional)');
        final selected=await showDialog<Map>(context:context,builder:(ctx)=>AlertDialog(title: Text(avsMessage822(context,'gui.a4a27d9116265249')),content:SizedBox(width:480,height:380,child:Column(mainAxisSize:MainAxisSize.min,children:[Text(avsFormat822(context,'format.c0965cfdd1e7fd06',{'v1': (nodes.length).toString(), 'v2': (catalog['skipped']).toString()})),Flexible(child:ListView(shrinkWrap:true,children:[for(final n in nodes)ListTile(title:Text(n['name'].toString()),subtitle:Text('${(n['inputs'] as List).map((p)=>"${p['name']}: ${p['kind']}${p['required']==true?'':optional822}").join(', ')} → ${(n['outputs'] as List).join(', ')}'),onTap:()=>Navigator.pop(ctx,n as Map))]))])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),TextButton(onPressed:()=>Navigator.pop(ctx,<String,dynamic>{}),child: Text(avsMessage822(context,'gui.ea071828d97222fb')))]));
        if(!context.mounted||!mounted||selected==null||a.busy||workflow.text!=original||customModule.text.trim()!=module||numpyTensor!=nt||torchTensor!=tt)return;
        final graph=original.trim().isEmpty?<String,dynamic>{}:parseGraph435(original);
        if(selected.isEmpty){checkGraph435(graph,parsedCatalog467);setState((){catalog467=parsedCatalog467;catalogModule467=module;catalogNumpy467=nt;catalogTorch467=tt;});return;}
        if(graph.length>=128)throw const FormatException('最大128ノード');
        var i=1;while(graph.containsKey('n$i')){i++;}
        final type=selected['name'] as String;graph['n$i']={'class_type':type,'inputs':defaults467(type,parsedCatalog467)};
        checkGraph435(graph,parsedCatalog467);setState((){catalog467=parsedCatalog467;catalogModule467=module;catalogNumpy467=nt;catalogTorch467=tt;});workflow.text=jsonEncode(graph);
      }catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}
      finally{if(mounted)setState(()=>committing=false);}
    }:null,icon:const Icon(Icons.list_alt),label: Text(avsMessage822(context,'gui.e8e884419f8f17e8'))),

     Text(avsMessage822(context,'gui.561e25ac83b50e4c')),
     Text(avsMessage822(context,'gui.0e87f706f7301591')),
     ],
     if(diffusionGraphAvailable)...[
     Text(avsMessage822(context,'gui.3c9745527895db82')),
     Text(avsMessage822(context,'gui.19d8c6b3d1f9cc90')),
     ],
    ],
    advanced:[
  ExpansionTile(title: Text(avsMessage822(context,'gui.d8cb21af0f44e917')),maintainState:true,children:[TextField(controller:workflow,enabled:enabled,minLines:3,maxLines:10,maxLength:2000000,decoration: InputDecoration(labelText:avsMessage822(context,'gui.8faf8d31ba5109f6'),border:InputBorder.none))]),
  TextField(controller:node,enabled:enabled,maxLength:100,decoration: InputDecoration(labelText:avsMessage822(context,'gui.3d2eadd06d17b996'),border:InputBorder.none)),
  TextField(controller:prompt,enabled:enabled,minLines:2,maxLines:4,maxLength:2000,decoration: InputDecoration(labelText:avsMessage822(context,'gui.30bd8be69851cf6b'),border:InputBorder.none)),
  if(!internalWorkflowBridgeAvailable&&!privateWorkflowSupported) Text(avsMessage822(context,'gui.2bac988db7353a87')),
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
  if(!widget.graphMode&&s.jobs.get(comfyJob)?.active==true)...[LinearProgressIndicator(value:(s.jobs.get(comfyJob)?.percent??0)/100),Text(s.jobs.get(comfyJob)?.message??''),TextButton(onPressed:()=>s.jobs.cancel(comfyJob),child: Text(avsMessage822(context,'gui.436dc09ad9b04fbf')))],
  if(!widget.graphMode) ...[Wrap(spacing:6,children:[for(final d in ['ComfyUI互換','AI作曲・編曲','音声・会話','映像・音声解析'])TextButton(onPressed:s.openDock==null?null:()=>s.openDock!(d),child:Text(d))]), Text(avsMessage822(context,'gui.4ee4106568f21652'))],
  if(!widget.graphMode)...[const Divider(),SegmentedButton<bool>(segments: [ButtonSegment(value:false,label:Text(avsMessage822(context,'gui.7d05a29d11826f55'))),ButtonSegment(value:true,label:Text(avsMessage822(context,'gui.1820e38e349dc22e')))],selected:{videoMode443},onSelectionChanged:enabled?(v)=>setState((){videoMode443=v.single;if(videoMode443){sdSize=sdSize.clamp(256,512).toInt();sdSteps=sdSteps.clamp(1,30).toInt();}}):null),Text(videoMode443?avsMessage822(context,'gui.bcf9229e8f31cc2d'):avsMessage822(context,'gui.1dc062b7fbc08f27'),style:Theme.of(context).textTheme.titleSmall),
  if(diffusionAvailable)Row(children:[Expanded(child:FutureBuilder<bool>(future:videoMode443?videoReady445:imageReady445,builder:(context,snapshot)=>Text(snapshot.connectionState!=ConnectionState.done?avsMessage822(context,'gui.245bd7e1f6c81707'):snapshot.hasError?avsMessage822(context,'gui.a230d9ae322c6500'):snapshot.data==true?avsMessage822(context,'gui.3d4786645662f618'):avsMessage822(context,'gui.e8b7b452bd6e1d86')))),IconButton(tooltip:avsMessage822(context,'gui.5d23a8dc964152aa'),onPressed:enabled?()=>setState(_refreshModels445):null,icon:const Icon(Icons.refresh))]),
  if(!diffusionAvailable) Text(avsMessage822(context,'gui.c0b6cab780e19ec0')),
  if(videoMode443&&!diffusionVideo443Available) Text(avsMessage822(context,'gui.eba82d3d1d2e18df')),
  if(diffusionAvailable&&(!videoMode443||diffusionVideo443Available))...[
    if(videoMode443)...[Text(avsFormat822(context,'format.f1b9e9fbeb05b5cf',{'v1': (a.generatedVideos443.length).toString()})), Text(avsMessage822(context,'gui.3b1cf2847cdb3fbf')),FilledButton.tonalIcon(onPressed:enabled?()async{setState(()=>committing=true);try{final file=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'動画対応safetensors',extensions:['safetensors'],uniformTypeIdentifiers:['public.data'])]);if(file!=null&&mounted)await setupDiffusion(context,model:true,localModel:file,video443:true);}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState((){committing=false;_refreshModels445();});}}:null,icon:const Icon(Icons.folder_open),label: Text(avsMessage822(context,'gui.c31da9d8696d43d6'))),Wrap(spacing:6,children:[for(final frames in [5,9,17,33])ChoiceChip(label:Text(avsFormat822(context,'format.3e6787bd1a1797d2',{'v1': (frames).toString()})),selected:videoFrames443==frames,onSelected:enabled?(_)=>setState(()=>videoFrames443=frames):null)]),Wrap(spacing:6,children:[for(final fps in [8,12,16,24,30])ChoiceChip(label:Text('$fps fps'),selected:videoFps443==fps,onSelected:enabled?(_)=>setState(()=>videoFps443=fps):null)]),Text(avsFormat822(context,'format.089f878f66ba584b',{'v1': ((videoFrames443 / videoFps443).toStringAsFixed(2)).toString()}))],
     Text(avsMessage822(context,'gui.8bd0c1f74d7d6f33')),
    if(!videoMode443&&diffusionCudaAvailable)Wrap(spacing:6,children:[
      TextButton.icon(onPressed:enabled?()async{
        setState(()=>committing=true);
        try{final devices=await diffusionCudaInventory545();if(!mounted||!context.mounted)return;
          final selected=await showDialog<CudaDevice545>(context:context,builder:(c)=>SimpleDialog(title: Text(avsMessage822(context,'gui.10a7b50af9aa8a57')),children:[for(final gpu in devices)SimpleDialogOption(onPressed:()=>Navigator.pop(c,gpu),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(gpu.label),Text(gpu.memoryLabel),Text(gpu.uuid,style:Theme.of(c).textTheme.bodySmall)]))]));
          if(selected!=null&&mounted){await saveCudaDevice546(selected.uuid);if(mounted)setState((){cudaImageDevice545=selected;cudaSavedUuid546=selected.uuid;graphicsImageDevice546=null;});}
        }catch(e){if(mounted&&context.mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}
      }:null,icon:const Icon(Icons.memory),label:Text(cudaImageDevice545?.label??(cudaSavedUuid546!=null?avsMessage822(context,'gui.c0788ec31d89e560'):avsMessage822(context,'gui.822c7899bb64b5ae')))),
      TextButton(onPressed:enabled?()async{setState(()=>committing=true);try{await saveCudaDevice546(null);if(mounted)setState((){cudaImageDevice545=null;cudaSavedUuid546=null;});}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}}:null,child: Text(avsMessage822(context,'gui.1ed472e5d8886ff4'))),
    ]),
    if(!videoMode443&&diffusionGraphicsInventoryAvailable546)Wrap(spacing:6,children:[
      TextButton.icon(onPressed:enabled?()async{setState(()=>committing=true);try{
        final devices=await diffusionGraphicsInventory546();if(!mounted||!context.mounted)return;
        final chosen=await showDialog<GraphicsDevice546>(context:context,builder:(c)=>SimpleDialog(title: Text(avsMessage822(context,'gui.186d5ff02fcb1d2e')),children:[for(final gpu in devices)SimpleDialogOption(onPressed:()=>Navigator.pop(c,gpu),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(gpu.name),Text(gpu.memoryLabel),Text(gpu.uuid!=null?avsMessage822(context,'gui.a56ae68b7099f18f'):gpu.metalBootId!=null?avsMessage822(context,'gui.2cd1b31d0c3c0890'):avsMessage822(context,'gui.0982141df180aab3'))]))]));
        if(chosen!=null&&mounted){
          if(chosen.name.toLowerCase().startsWith('vulkan'))await saveVulkanDevice548(chosen.uuid);else await saveMetalDevice549(chosen.metalBootId);
          if(mounted)setState((){graphicsImageDevice546=chosen;if(chosen.name.toLowerCase().startsWith('vulkan'))vulkanSavedUuid548=chosen.uuid;else metalSavedId549=chosen.metalBootId;});
        }
      }catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}}:null,icon:const Icon(Icons.memory),label:Text(graphicsImageDevice546?.name??(vulkanSavedUuid548!=null?avsMessage822(context,'gui.f17bdc9ec6d2ffaa'):metalSavedId549!=null?avsMessage822(context,'gui.d0b402d5cfb1a770'):avsMessage822(context,'gui.0316bbf618a36d2f')))),
      TextButton(onPressed:enabled?()async{setState(()=>committing=true);try{await saveVulkanDevice548(null);await saveMetalDevice549(null);if(mounted)setState((){graphicsImageDevice546=null;vulkanSavedUuid548=null;metalSavedId549=null;});}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}}:null,child: Text(avsMessage822(context,'gui.51bf80dfc6b4a53c'))),
    ]),
    if(!videoMode443&&metalSavedId549!=null) Text(avsMessage822(context,'gui.3392c13b5f7a5265')),
    if(!videoMode443&&graphicsImageDevice546!=null)Text(avsFormat822(context,'format.9145d4fab2af824b',{'v1': (graphicsImageDevice546!.memoryLabel).toString()})),
    if(!videoMode443&&cudaImageDevice545!=null)Text(avsFormat822(context,'format.0c4c7e07ef877de5',{'v1': (cudaImageDevice545!.memoryLabel).toString()})),
    TextField(controller:sdPrompt,enabled:enabled,maxLength:2000,maxLines:3,decoration: InputDecoration(labelText:avsMessage822(context,'gui.e865936263c91649'),border:InputBorder.none)),
    TextField(controller:sdNegative,enabled:enabled,maxLength:2000,decoration: InputDecoration(labelText:avsMessage822(context,'gui.100b1859acc556b0'),border:InputBorder.none)),
    TextField(controller:sdSeed,enabled:enabled,keyboardType:TextInputType.number,maxLength:18,decoration:const InputDecoration(labelText:'Seed',border:InputBorder.none)),
    Wrap(spacing:6,children:[for(final size in [256,384,512,if(!videoMode443)...[640,768,896,1024]])ChoiceChip(label:Text('$size × $size'),selected:sdSize==size,onSelected:enabled?(_)=>setState(()=>sdSize=size):null)]),
    Text(avsFormat822(context,'format.9278d91ff566f51a',{'v1': (sdSteps).toString()})),Slider(value:sdSteps.toDouble(),min:1,max:videoMode443?30:60,divisions:videoMode443?29:59,onChanged:enabled?(v)=>setState(()=>sdSteps=v.round()):null),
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
    }:null,child:Text(videoMode443?avsMessage822(context,'gui.5a806950162507c2'):avsMessage822(context,'gui.8cd192942633acb8'))),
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
 return ListView(padding:const EdgeInsets.all(8),children:[if(clip!=null&&subtitleText!=null)Card(child:ListTile(title: Text(avsMessage822(context,'gui.4adfd1bc693e0d39')),subtitle:Text('$subtitleText\n${followLabels[linkStatus]!=null?avsText822(context,followLabels[linkStatus]!):avsMessage822(context,'gui.2bbc4128b987d909')}'),trailing:IconButton(tooltip:avsMessage822(context,'gui.edce85f5f86e22b3'),onPressed:enabled&&s.writable&&!s.playing&&s.transfers.editable(clip['id'] as String)?()async{setState(()=>committing=true);try{await editSubtitle437(context,clip['id'] as String,s.snapshot['revision'] as int,subtitleText);}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}}:null,icon:const Icon(Icons.edit_outlined)))),Text(avsMessage822(context,'gui.35c4ab06d18b1452'),style:Theme.of(context).textTheme.titleMedium), Text(avsMessage822(context,'gui.6b905c8a69e863f4')),if(paused>0)Text(avsFormat822(context,'format.df3b0072c3867f83',{'v1': (paused).toString()})),Text(asset==null?avsMessage822(context,'gui.52b3b76e9df7abfa'):avsFormat822(context,'format.a642d8d6e527b783',{'v1': (asset['name']).toString()})),Text(!whisperAvailable?avsMessage822(context,'gui.39588ef174fe3ae8'):bundledWhisperAvailable?avsMessage822(context,'gui.378d172320a4b1e9'):avsMessage822(context,'gui.0eccaf8656113307')),
 FilledButton(onPressed:enabled&&s.writable&&asset!=null?()=>a.analyzeMedia(s.jobs,asset,s.snapshot['revision'] as int,transcribe:false):null,child: Text(avsMessage822(context,'gui.6d1f799a8fe7f43b'))),
 if(whisperAvailable)DropdownButtonFormField<String>(initialValue:language797,decoration: InputDecoration(labelText:avsMessage822(context,'gui.1e2548b17c8947e6')),items:[for(final entry in whisperLanguages797.entries)DropdownMenuItem(value:entry.key,child:Text(entry.value))],onChanged:enabled?(value){if(value!=null)setState(()=>language797=value);}:null),
 FilledButton.tonal(onPressed:enabled&&s.writable&&asset!=null&&whisperAvailable?()async{
   final id=asset['id'],revision=s.snapshot['revision'] as int,language=language797;
   if(!await whisperModelPresent()){if(!context.mounted||!await setupWhisperModel(context))return;}
   if(!context.mounted)return;final latest=DockServices.of(context);
   if(latest.selectedAssetId!=id||latest.snapshot['revision']!=revision||latest.ai!=a||a.busy||!latest.writable)return;
   await a.analyzeMedia(latest.jobs,asset,revision,transcribe:true,language:language);
 }:null,child: Text(avsMessage822(context,'gui.43a81b51a771809e'))),
 if(s.jobs.get(mediaAnalysisJob)?.active==true)...[LinearProgressIndicator(value:s.jobs.get(mediaAnalysisJob)!.percent/100),Text(avsFormat822(context,'format.ff2f6d5f9f422198',{'v1': (s.jobs.get(mediaAnalysisJob)!.percent).toString()})),TextButton(onPressed:()=>s.jobs.cancel(mediaAnalysisJob),child: Text(avsMessage822(context,'gui.9a07a1e68ac4020e')))],
 if(a.error.isNotEmpty)Text(avsDiagnostic822(context,a.error)),if(rawSaved!=null&&saved==null) Text(avsMessage822(context,'gui.b420ddc33c5ef2c8')),if(saved!=null)...[_result(context,saved,avsText822(context,'保存済み解析')),FilledButton.tonalIcon(onPressed:enabled&&s.writable&&!s.playing&&clip!=null&&subtitleReady?()async{setState(()=>committing=true);try{await publishSubtitles436(context,clip['id'] as String,s.snapshot['revision'] as int);}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}}:null,icon:const Icon(Icons.subtitles_outlined),label: Text(avsMessage822(context,'gui.933f1cff37ae4fc4'))),if(!subtitleReady) Text(avsMessage822(context,'gui.1d89eb8e14e13cc5'))],if(p!=null)...[_result(context,p.analysis,avsText822(context,'解析候補・未保存')),FilledButton.tonal(onPressed:enabled&&s.writable&&s.acceptMedia!=null&&asset?['id']==p.id&&s.snapshot['revision']==p.revision?()async{setState(()=>committing=true);try{await s.acceptMedia!(p,a.generation);if(mounted)aiNotice(context,avsText822(context,'解析結果を保存しました'));}catch(e){if(mounted)aiNotice(context,e);}finally{if(mounted)setState(()=>committing=false);}}:null,child: Text(avsMessage822(context,'gui.51ee33263aee5777'))),TextButton(onPressed:enabled?a.clearMedia:null,child: Text(avsMessage822(context,'gui.7b341007de696be5')))],
 ]);});}
 Widget _result(BuildContext context,Map<String,dynamic> result,String title){final segments=(result['segments'] as List).cast<Map<String,dynamic>>(),silence=(result['silence'] as List).cast<Map<String,dynamic>>();String time(Object? v)=>(v as num).toStringAsFixed(2);return Card(child:Padding(padding:const EdgeInsets.all(8),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Text(title),Text(avsFormat822(context,'format.34c8a3b82db2060c',{'v1': (time(result['duration'])).toString(), 'v2': (time(result['peak'])).toString()})),ExpansionTile(title:Text(avsFormat822(context,'format.815640e88dffddbc',{'v1': (silence.length).toString()})),children:[for(var i=0;i<silence.length;i+=100)ExpansionTile(title:Text(avsFormat822(context,'format.55923985dce2fbe4',{'v1': (i + 1).toString(), 'v2': ((i + 100).clamp(0, silence.length)).toString()})),children:[for(final v in silence.skip(i).take(100))Text(avsFormat822(context,'format.5eb7ca5ca63a5ee3',{'v1': (time(v['start'])).toString(), 'v2': (time(v['end'])).toString()}))])]),ExpansionTile(title:Text(avsFormat822(context,'format.1c58fe292a5505e4',{'v1': (segments.length).toString()})),children:[for(var i=0;i<segments.length;i+=100)ExpansionTile(title:Text(avsFormat822(context,'format.be8f83a3ca01dc37',{'v1': (i + 1).toString(), 'v2': ((i + 100).clamp(0, segments.length)).toString()})),children:[for(final v in segments.skip(i).take(100))ListTile(dense:true,title:Text(v['text'] as String),subtitle:Text(avsFormat822(context,'format.5eb7ca5ca63a5ee3',{'v1': (time(v['start'])).toString(), 'v2': (time(v['end'])).toString()})))])]),if(segments.isNotEmpty)TextButton.icon(onPressed:()=>Clipboard.setData(ClipboardData(text:transcriptSrt(segments))),icon:const Icon(Icons.copy),label: Text(avsMessage822(context,'gui.5982ad6ef9cf6efe'))),if(segments.isNotEmpty)TextButton.icon(onPressed:()async{try{final loc=await getSaveLocation(suggestedName:'transcript.srt',acceptedTypeGroups:[const XTypeGroup(label:'SRT',extensions:['srt'])]);if(loc!=null)await XFile.fromData(Uint8List.fromList(utf8.encode(transcriptSrt(segments))),name:'transcript.srt',mimeType:'application/x-subrip').saveTo(loc.path);}catch(e){if(context.mounted)aiNotice(context,e);}},icon:const Icon(Icons.save_alt),label: Text(avsMessage822(context,'gui.e00595f84cdb9e44')))])));}
}
