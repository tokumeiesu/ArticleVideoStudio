import 'avs_language822.dart';
import 'puppet_export649.dart';
import 'puppet_frame647.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:file_selector/file_selector.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core.dart';
import 'preview_resolution.dart';
import 'native_gpu_preview.dart';
import 'platform/native_library.dart' as platform;
import 'gpu_worker433.dart';
import 'live_capture.dart' show liveCapturePath,capturePathActive,liveCaptureEpoch;

bool _gpuRunning=false;
// All GPU work/release is serialized; each preview submits at most one outstanding frame.
Future<void> _gpuTail=Future.value();
Future<T> _gpuJob<T>(Future<T> Function() job){
  final task=_gpuTail.then((_)=>job());
  _gpuTail=task.then<void>((_) {},onError:(Object e,StackTrace st){});
  return task;
}
Future<T> serializedGpuOutput<T>(Future<T> Function() job)=>_gpuJob(job);
// Share only outstanding work. Completed frames are not cached: asset files may
// change without changing their paths. Dimensions are part of the request key.
final _frames=InFlightFrames<Json>();
final _readbackWorker=GpuReadbackWorker433();
final _puppetFrames647=PuppetFrameCache647();
Future<Json> _render(String request,int w,int h)=>_frames.run((request,w,h),()=>_gpuJob(()=>_puppetFrames647.withRasterLayers(request,(prepared)=>_readbackWorker.render(prepared,w,h))));
int _rendererUsers=0;
void _retainRenderer(){_rendererUsers++;}
void _dropRenderer(){assert(_rendererUsers>0);if(--_rendererUsers==0)_release();}

class InFlightFrames<T>{
  final Map<(String,int,int),Future<T>> _pending={};
  Future<T> run((String,int,int) key,Future<T> Function() render){
    final existing=_pending[key];if(existing!=null)return existing;
    final task=Future<T>.microtask(render).whenComplete((){_pending.remove(key);});
    _pending[key]=task;return task;
  }
}
void _release(){unawaited(_gpuJob(() async {if(_rendererUsers==0){_puppetFrames647.clear();_readbackWorker.close();await Isolate.run(releaseGpuRenderer);}}).catchError((Object e){debugPrint('GPU release: $e');}));}

class GpuFrameSpec {
  const GpuFrameSpec(this.request,this.width,this.height,this.scene,this.content,{this.liveUpdating=false,this.puppetRaster647=false,this.indexedJizura841=false});
  final String request,scene,content;final int width,height;
  final bool liveUpdating,puppetRaster647,indexedJizura841;
  static GpuFrameSpec? from(List<Json> layers,Size viewport,{int maxSide=768}){
    if(layers.isEmpty||viewport.isEmpty||!viewport.width.isFinite||!viewport.height.isFinite)return null;
    final factor=viewport.longestSide>maxSide?maxSide/viewport.longestSide:1.0;
    final w=(viewport.width*factor).round().clamp(1,maxSide).toInt();
    final h=(viewport.height*factor).round().clamp(1,maxSide).toInt();
    final live=layers.any((v)=>liveCapturePath(v['path']));
    final base={'width':w,'height':h,if(live)'capture_epoch':liveCaptureEpoch,'layers':[for(final layer in layers){'path':layer['path'],'transform':layer['transform'],if(layer['route578']!=null)'route578':layer['route578'],if(layer['group_scopes']!=null)'group_scopes':layer['group_scopes']}]};
    final request={...base,'layers':[for(final layer in layers){'path':layer['path'],'transform':layer['transform'],if(layer['route578']!=null)'route578':layer['route578'],if(layer['group_scopes']!=null)'group_scopes':layer['group_scopes'],if(layer['puppet_time647']!=null)'puppet_time647':layer['puppet_time647'],if(layer['puppet_time647']!=null)'puppet_id647':layer['id'],if(layer['puppet_animation648']!=null)'puppet_animation648':layer['puppet_animation648'],if(layer['source_time']!=null)'source_time':layer['source_time'],if(layer['source_time']!=null&&layer['id'] is String)'stream_id':layer['id'],if(layer['scene']!=null)'scene':layer['scene'],if(layer['paint_path']!=null)'paint_path':layer['paint_path']}]};
    return GpuFrameSpec(jsonEncode(request),w,h,jsonEncode({'base':base,'ids':[for(final layer in layers)layer['id']],'puppetAnimations':[for(final layer in layers)layer['puppet_animation648']]}),jsonEncode({'width':w,'height':h,if(live)'capture_epoch':liveCaptureEpoch,'layers':[for(final layer in layers){'id':layer['id'],'path':layer['path'],'route578':layer['route578'],'source_time':layer['source_time'],'puppet_time647':layer['puppet_time647'],'puppet_animation648':layer['puppet_animation648'],'scene':layer['scene'],'paint_path':layer['paint_path'],'group_scopes':layer['group_scopes']}]}),liveUpdating:layers.any((v)=>capturePathActive(v['path'])),puppetRaster647:layers.any((v)=>v['puppet_time647']!=null),indexedJizura841:layers.any((v)=>v['indexed_jizura841']==true));
  }
}
/// Read-only still-frame review; shares GPU serialization and renderer lifetime.
Future<T> withReviewGpu446<T>(Future<T> Function() job)async{
  _retainRenderer();try{return await job();}finally{_dropRenderer();}
}
Future<Json> reviewGpuFrame446(GpuFrameSpec spec)=>_render(spec.request,spec.width,spec.height);
Future<ui.Image> _decode(Json result,int w,int h) async {
  final buffer=await ui.ImmutableBuffer.fromUint8List(result['rgba'] as Uint8List);
  try{
    final descriptor=ui.ImageDescriptor.raw(buffer,width:w,height:h,pixelFormat:ui.PixelFormat.rgba8888);
    try{
      final codec=await descriptor.instantiateCodec();
      try{return (await codec.getNextFrame()).image;}finally{codec.dispose();}
    }finally{descriptor.dispose();}
  }finally{buffer.dispose();}
}

// Each caller receives its own disposable handle; the decoded backing image
// is shared only while requests overlap. No persistent path-based frame cache.
class _DecodeEntry<T extends Object>{
  _DecodeEntry(this.future);final Future<T> future;int users=0;
}
class SharedDecodedFrames<T extends Object>{
  final Map<(String,int,int),_DecodeEntry<T>> _entries={};
  Future<T> acquire((String,int,int) key,Future<T> Function() create,T Function(T) clone,void Function(T) dispose) async {
    final entry=_entries.putIfAbsent(key,()=>_DecodeEntry(Future<T>.microtask(create)));
    entry.users++;
    T? original;
    try{original=await entry.future;return clone(original);}
    finally{if(--entry.users==0){_entries.remove(key);if(original!=null)dispose(original);}}
  }
}
final _decoded=SharedDecodedFrames<(ui.Image,Json)>();
Future<(ui.Image,Json)> _renderDecoded(String request,int w,int h)=>_decoded.acquire((request,w,h),() async {
  final result=await _render(request,w,h);
  final frame=await _decode(result,w,h);
  // Retain only diagnostic metadata, not the CPU pixel buffer.
  final info=Map<String,dynamic>.of(result)..remove('rgba');
  return (frame,info);
},(value)=>(value.$1.clone(),value.$2),(value)=>value.$1.dispose());

// Pace from render start, rather than adding a fixed delay after every GPU
// readback. A failing playback retries at a bounded rate; paused errors retry
// up to three attempts for an unchanged request.
Duration previewRenderDelay({required bool playing,required bool failed,required int elapsedMs}){
  if(failed)return const Duration(milliseconds:500);
  if(!playing)return Duration.zero;
  return Duration(milliseconds:(16-elapsedMs).clamp(0,16).toInt());
}
// The request identity used by the widget remains the original spec. Only the
// native job receives the optional prediction hint; stills/exports never opt in.
String previewFrameRequest(String request,{required bool playing,required bool editing})=>playing&&!editing?jsonEncode({...(jsonDecode(request) as Json),'lookahead':true}):request;
/// Retained presentation: only a successful replacement or an explicit empty
/// scene changes the visible frame. Interactive raster-only edits may use Flutter fallback.
class GpuLivePreview extends StatefulWidget {
  const GpuLivePreview({super.key,required this.spec,required this.suspended,this.playing=false,this.editing=false,this.requiresBlend=false,this.onFrameReady,this.showDiagnostics=true});
  final GpuFrameSpec? spec;final bool suspended,playing,editing,requiresBlend,showDiagnostics;final ValueChanged<String>? onFrameReady;
  @override State<GpuLivePreview> createState()=>_GpuLivePreviewState();
}
class _GpuLivePreviewState extends State<GpuLivePreview> {
  Timer? _timer;bool _running=false;int _transportEpoch=0;String? _displayed;
  String? _identity(GpuFrameSpec? s){if(s==null)return null;final data=jsonDecode(s.request) as Map;final layers=(data['layers'] as List?)??const [];return jsonEncode([data['capture_epoch'],for(final l in layers)[l['stream_id'],l['path'],l['paint_path'],l['puppet_id647'],l['puppet_animation648']]]);}
  final _resolution=PreviewResolutionPolicy();int _displayedTier=0,_displayedEpoch=-1;
  int get _tier=>widget.playing&&!widget.editing?_resolution.tier:0;
  ui.Image? _image;int? _nativeId;final _native=NativeGpuPreview();DateTime? _nativeRetryAfter;bool _nativeUnavailable=false;String _info='',_error='';
  final Stopwatch _sinceStart=Stopwatch();bool _failed=false;int _failureCount=0;
  @override void initState(){super.initState();_retainRenderer();_schedule();}
  @override void didUpdateWidget(covariant GpuLivePreview oldWidget){
    super.didUpdateWidget(oldWidget);
    final transportChanged=oldWidget.playing!=widget.playing;
    final pausedRequestChanged=!widget.playing&&oldWidget.spec?.request!=widget.spec?.request;
    final modeChanged=transportChanged||oldWidget.suspended!=widget.suspended||oldWidget.editing!=widget.editing||oldWidget.spec?.liveUpdating!=widget.spec?.liveUpdating;
    if(modeChanged){
      _transportEpoch++;_resolution.reset();
    }
    if(modeChanged||pausedRequestChanged){
      if(modeChanged||_failed){_timer?.cancel();_timer=null;}
      _error='';_failed=false;_failureCount=0;
    }
    _schedule();
  }
  bool get _needed=>!widget.suspended&&widget.spec!=null&&(widget.spec!.liveUpdating||widget.spec!.request!=_displayed||_displayedTier!=_tier||_displayedEpoch!=_transportEpoch)&&((!_failed||widget.playing||_failureCount<3)||widget.spec!.liveUpdating);
  void _schedule(){
    if(!_needed||_running||_timer!=null)return;
    final elapsed=_sinceStart.isRunning?_sinceStart.elapsedMilliseconds:0;
    final delay=widget.spec!.liveUpdating&&!widget.playing&&!_failed?Duration(milliseconds:(33-elapsed).clamp(0,33).toInt()):previewRenderDelay(playing:widget.playing,failed:_failed,elapsedMs:elapsed);
    _timer=Timer(delay,(){_timer=null;if(mounted&&_needed){unawaited(_run());}});
  }
  bool _accept(GpuFrameSpec spec)=>!widget.suspended&&(widget.spec?.request==spec.request||(widget.playing&&(widget.spec?.scene==spec.scene||_identity(widget.spec)==_identity(spec)))||(widget.editing&&widget.spec?.content==spec.content));
  Future<void> _run() async {
    final spec=widget.spec!,epoch=_transportEpoch,tier=_tier;_running=true;_sinceStart..reset()..start();
    try{
      final request=jsonEncode({...(jsonDecode(previewFrameRequest(spec.request,playing:widget.playing,editing:widget.editing)) as Json),'preview_decode':true});
      final sized=previewSizedRequest(request,spec.width,spec.height,tier);
      // Keep indexed generated MV on the same GPU composition/readback route
      // used by export. A platform texture presentation failure is not a
      // black rendered frame; do not depend on shared texture interop here.
      if(!spec.indexedJizura841&&!spec.puppetRaster647&&NativeGpuPreview.supported&&!_nativeUnavailable&&(_nativeRetryAfter==null||DateTime.now().isAfter(_nativeRetryAfter!))){
        try{
          final id=await _gpuJob(() async {
            if(!mounted||epoch!=_transportEpoch||!_accept(spec))return null;
            if(!await _native.stage(sized.request,sized.width,sized.height))throw StateError('Native texture unavailable');
            if(!mounted||epoch!=_transportEpoch||!_accept(spec)){await _native.discard();return null;}
            if(!await _native.commit())throw StateError('Native texture commit failed');
            return _native.id;
          });
          if(!mounted||epoch!=_transportEpoch||!_accept(spec))return;
          if(id!=null){
            final old=_image;setState((){_image=null;_nativeId=id;_displayed=spec.request;_displayedTier=tier;_displayedEpoch=epoch;_error='';_failed=false;_failureCount=0;_info='${sized.width}×${sized.height} (表示品質 ${sized.percent}%) • GPU共有・CPU読み戻しなし';if(widget.playing&&!widget.editing&&sized.adaptive)_resolution.observe(_sinceStart.elapsedMilliseconds);});if(old!=null)WidgetsBinding.instance.addPostFrameCallback((_)=>old.dispose());widget.onFrameReady?.call(spec.request);return;
          }
          return;
        }catch(e){
          // Windows shared-texture compatibility is verified by an actual stage/commit.
          // Do not repeatedly recreate the graphics backend on an unsupported adapter.
          if(e is MissingPluginException||platform.nativeGpuPreviewPermanentFailure544)_nativeUnavailable=true;
          _nativeRetryAfter=DateTime.now().add(const Duration(seconds:5));
          // Keep the last committed texture visible until a CPU replacement succeeds.
          try{await _gpuJob(_native.discard);if(_nativeId==null&&_nativeUnavailable)await _gpuJob(_native.close);}catch(_){/* engine detached */}
          if(!mounted||epoch!=_transportEpoch||!_accept(spec))return;
        }
      }
      final (frame,result)=await _renderDecoded(sized.request,sized.width,sized.height);
      if(!mounted||epoch!=_transportEpoch||!_accept(spec)){frame.dispose();return;}
      final old=_image,oldNative=_native.id;setState((){_image=frame;_nativeId=null;_displayed=spec.request;_displayedTier=tier;_displayedEpoch=epoch;_error='';_failed=false;_failureCount=0;_info='${result['adapter']} • ${sized.width}×${sized.height} (表示品質 ${sized.percent}%) • cache ${result['cache_hits']} / upload ${result['uploads']} / 3D ${result['mesh_rasters']??0} / video ${result['retained_video_sessions']??0} / parallel ${result['parallel_video_batches']??0} / ahead ${result['lookahead_hits']??0}/${result['lookahead_scheduled']??0} / cancel ${result['lookahead_cancelled']??0} / canvas reuse ${result['canvas_reuses']??0} / live upload ${result['live_gpu_uploads']??0} / reuse ${result['live_gpu_reuses']??0} / live GPU ${((result['live_gpu_bytes'] as num? ?? 0)/1048576).toStringAsFixed(1)} MiB / ${result['private_readback']==true?'private RGBA':'RGBA'}';if(widget.playing&&!widget.editing&&sized.adaptive)_resolution.observe(_sinceStart.elapsedMilliseconds);});if(old!=null)WidgetsBinding.instance.addPostFrameCallback((_)=>old.dispose());if(oldNative!=null){try{await WidgetsBinding.instance.endOfFrame;await _gpuJob(_native.close);}catch(_){/* detached */}}if(mounted&&epoch==_transportEpoch&&_accept(spec))widget.onFrameReady?.call(spec.request);
    }catch(e){if(mounted&&_accept(spec)&&epoch==_transportEpoch)setState((){_error=e.toString();_failed=true;_failureCount++;});}
    finally{
      _running=false;
      if(mounted)_schedule();
    }
  }
  @override void dispose(){_timer?.cancel();_image?.dispose();unawaited(_gpuJob(_native.close).catchError((Object e){debugPrint('GPU texture close: $e');}));_dropRenderer();super.dispose();}
  @override Widget build(BuildContext context){
    // Never invalidate a presented frame just because a replacement is pending.
    // An empty scene/project change is still allowed to clear it deliberately.
    final valid=!widget.suspended&&widget.spec!=null&&(_image!=null||_nativeId!=null);
    final label=valid?'${avsText822(context,_nativeId!=null?'GPU直接表示':'GPU読み戻し')}${_displayed==widget.spec!.request?'':avsText822(context,'・遅延フレーム')} • $_info':_error.isNotEmpty?avsFormat822(context,widget.requiresBlend?'gpu.blendFailed':'gpu.failedImageOnly',{'error':_error}):avsText822(context,widget.suspended?'変形中：Flutter表示':widget.editing?'変形中：GPU更新待ち':widget.requiresBlend?'GPU合成更新待ち':'GPU更新待ち：Flutter表示');
    return IgnorePointer(child:Stack(fit:StackFit.expand,children:[
      if(valid&&_nativeId!=null)Texture(textureId:_nativeId!,filterQuality:FilterQuality.low),
      if(valid&&_nativeId==null)RawImage(image:_image,fit:BoxFit.fill,filterQuality:FilterQuality.low),
      if(!widget.showDiagnostics&&_error.isNotEmpty)Positioned(top:4,right:4,child:Tooltip(message:_error,child:const Icon(Icons.warning_amber_rounded,color:Colors.amber,size:18))),
      if(widget.showDiagnostics)Align(alignment:Alignment.bottomLeft,child:Container(color:Colors.black87,padding:const EdgeInsets.all(4),child:Text(label,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white,fontSize:10)))),
    ]));
  }
}

/// Single frozen frame proof. Normal editing continues using the existing Flutter preview.
Future<void> showGpuFrame(BuildContext context,List<Json> layers,Size viewport) async {
  final spec=GpuFrameSpec.from(layers,viewport,maxSide:1024);if(spec==null)return;
  await showGpuSpec(context,spec);
}
Future<void> showGpuSpec(BuildContext context,GpuFrameSpec spec,{bool sceneCamera=false}) async {
  if(_gpuRunning){ScaffoldMessenger.of(context).showSnackBar( SnackBar(content:Text(avsMessage822(context,'gui.af8d723e6ca7a47d'))));return;}
  _gpuRunning=true;_retainRenderer();
  try{await showDialog<void>(context:context,barrierDismissible:false,builder:(_)=>_GpuFrameDialog(request:spec.request,width:spec.width,height:spec.height,sceneCamera:sceneCamera));}
  finally{_gpuRunning=false;_dropRenderer();}
}
class _GpuFrameDialog extends StatefulWidget {
  const _GpuFrameDialog({required this.request,required this.width,required this.height,this.sceneCamera=false});
  final String request;final int width,height;final bool sceneCamera;
  @override State<_GpuFrameDialog> createState()=>_GpuFrameDialogState();
}
// File-selector implementations without a native save picker use app documents.
Future<String> scenePngFallback()async{final root=await getApplicationDocumentsDirectory();final folder=Directory('${root.path}${Platform.pathSeparator}SceneRenders');await folder.create(recursive:true);final unique=await folder.createTemp('render-');return '${unique.path}${Platform.pathSeparator}scene.png';}
class _GpuFrameDialogState extends State<_GpuFrameDialog> {
  ui.Image? image;String adapter='',error='';bool loading=true,saving=false;
  Future<void> savePng()async{if(image==null||saving)return;final frame=image!.clone();setState(()=>saving=true);try{String? path;try{final location=await getSaveLocation(suggestedName:'scene.png',acceptedTypeGroups:[const XTypeGroup(label:'PNG',extensions:['png'],uniformTypeIdentifiers:['public.png'])]);path=location?.path;}on UnsupportedError{path=await scenePngFallback();}if(path==null)return;final png=await frame.toByteData(format:ui.ImageByteFormat.png);if(png==null)throw StateError('PNG encode failed');await XFile.fromData(png.buffer.asUint8List(png.offsetInBytes,png.lengthInBytes),mimeType:'image/png',name:'scene.png').saveTo(path);if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(avsFormat822(context,'format.a29794aea712ce11',{'v1': (path).toString()}))));}catch(e){if(mounted)setState(()=>error='PNG保存失敗: $e');}finally{frame.dispose();if(mounted)setState(()=>saving=false);}}
  @override void initState(){super.initState();_run();}
  Future<void> _run() async {
    final request=widget.request,w=widget.width,h=widget.height;
    try{
      final (frame,result)=await _renderDecoded(request,w,h);
      if(!mounted){frame.dispose();return;}
      setState((){image=frame;adapter=result['adapter'].toString();loading=false;});
    }catch(e){if(mounted)setState((){error=e.toString();loading=false;});}
  }
  @override void dispose(){image?.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>AlertDialog(
    title:Text(widget.sceneCamera?avsMessage822(context,'gui.89a7a27b5d875529'):avsMessage822(context,'gui.b7dfa45d317d4572')),
    content:SizedBox(width:640,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
      if(loading)const LinearProgressIndicator(),
      if(loading) Text(avsMessage822(context,'gui.4db4aca82277e31f')),
      if(image!=null)AspectRatio(aspectRatio:widget.width/widget.height,child:RawImage(image:image,fit:BoxFit.contain)),
      if(adapter.isNotEmpty)SelectableText('$adapter / ${widget.width}×${widget.height}'),
      if(error.isNotEmpty)SelectableText(avsFormat822(context,'format.fd07dac5123c711f',{'v1': (error).toString()})),
      Text(widget.sceneCamera?avsMessage822(context,'gui.adfc92e921a9b255'):avsMessage822(context,'gui.9f6d868f07de3242')),
    ]))),actions:[if(widget.sceneCamera)FilledButton(onPressed:image!=null&&!saving?savePng:null,child: Text(avsMessage822(context,'gui.d116b7539d6f79e7'))),TextButton(onPressed:saving?null:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.603bc62f3f34e958')))]);
}

/// GPU sequence jobs share the renderer's serial queue with live preview.
Future<Json> exportGpuSequence(Json project,Json request)=>_gpuJob(()=>PuppetExport649.run(project,request,()=>_nativeExport649(project,request)));
Future<Json> _nativeExport649(Json project,Json request)=>Isolate.run((){
  final engine=Core();
  try{engine.call({'op':'load','project':project});return engine.call(request);}
  finally{try{engine.close();}finally{releaseGpuRenderer();}}
});

/// Encoder-facing RGBA reader sharing the exact same renderer as preview.
/// The caller owns one reader and waits for its outstanding read before close.
class LiveOutputGpuReader {
  LiveOutputGpuReader(){_retainRenderer();}
  bool _closed=false,_reading=false;
  Future<Uint8List> read(GpuFrameSpec? spec,int width,int height)async{
    if(_closed||_reading||width<1||height<1||width>1920||height>1920)throw StateError('Invalid output GPU read');
    if(spec!=null&&(spec.width!=width||spec.height!=height))throw StateError('Output dimensions changed');
    _reading=true;
    try{
      if(spec==null){final black=Uint8List(width*height*4);for(var i=3;i<black.length;i+=4){black[i]=255;}return black;}
      final result=await _render(spec.request,width,height);
      final rgba=result['rgba'] as Uint8List;
      if(rgba.length!=width*height*4)throw StateError('Invalid output RGBA length');
      return rgba;
    }finally{_reading=false;}
  }
  void close(){if(_reading)throw StateError('GPU output still reading');if(!_closed){_closed=true;_dropRenderer();}}
}
