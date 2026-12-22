import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart' show Canvas,Size;
import 'core.dart';
import 'niji_live607.dart';
import 'puppet_docks.dart' show paintPuppetLive607;
import 'puppet_timeline642.dart';
import 'puppet_animation_choice648.dart';
import 'puppet_raster651.dart';
import 'puppet_mesh653.dart';
import 'puppet_affine659.dart';
import 'puppet_mesh_static658.dart';
import 'puppet_pose606.dart';

/// Materialize ordinary INP1 placements only for the duration of a serialized
/// native raster request. The project, source paths, layer order and transforms
/// are never edited. Per-model texture cache and per-placement physics state
/// are bounded; backwards source time is handled by PuppetTimeline642.
class PuppetFrameCache647 {
  PuppetFrameCache647({PuppetRasterStore651? rasterStore651}):_rasterStore651=rasterStore651??NativePuppetRaster651(),_meshStore653=rasterStore651==null?NativePuppetMesh653():null;
  final PuppetRasterStore651 _rasterStore651;
  final NativePuppetMesh653? _meshStore653;
  final _models=<(String,int,int),_Model647>{};
  static double seconds(dynamic time){
    if(time is! List||time.length!=2||time[0] is! int||time[1] is! int||time[0]<0||time[1]<=0)throw const FormatException('2D素材時刻不正');
    return time[0]/time[1];
  }
  /// Canonical 16:9 frame, adapt sample density without changing placement.
  /// A request uses at most 48 MiB of RGBA leases, even with 32 puppets.
  static (int,int) rasterSize652(dynamic width,dynamic height,int count){
    if(width==null&&height==null){width=768;height=432;}
    if(width is! int||height is! int||width<=0||height<=0||count<1||count>32)throw const FormatException('2D合成サイズ不正');
    final wanted=math.min(width/16,height/9).ceil().clamp(20,120).toInt();
    final budget=math.sqrt((48*1024*1024)/(count*16*9*4)).floor();
    final units=math.min(wanted,budget);
    return (units*16,units*9);
  }
  static String? defaultAnimation(List<String> names)=>PuppetAnimationChoice648.resolve(names,null);
  Future<_Model647> _model(String path)async{
    final stat=await File(path).stat();if(stat.type!=FileSystemEntityType.file)throw const FormatException('2D素材ファイルなし');
    final key=(path,stat.size,stat.modified.microsecondsSinceEpoch);
    final cached=_models.remove(key);if(cached!=null){_models[key]=cached;return cached;}
    for(final k in _models.keys.where((k)=>k.$1==path).toList()){_models.remove(k)!.dispose();}
    while(_models.length>=2){_models.remove(_models.keys.first)!.dispose();}
    final source=await NijiLive607.open(path);
    try{final entry=_Model647(source,_meshStore653);_models[key]=entry;return entry;}catch(_){source.dispose();rethrow;}
  }
  Future<T> withRasterLayers<T>(String request,Future<T> Function(String) render,{bool Function()? cancelled650})async{
    // Ordinary render requests retain the original path and native fast path.
    if(!request.contains('"puppet_time647"'))return render(request);
    final data=jsonDecode(request) as Json,raw=data['layers'];
    if(raw is! List||raw.length>32)throw const FormatException('2D合成レイヤー上限');
    final count=raw.where((v)=>v is Map&&v.containsKey('puppet_time647')).length;
    if(count==0)return render(request);
    final (width,height)=rasterSize652(data['width'],data['height'],count);
    final leases=<int>[],meshLeases=<int>[];
    try{
      final layers=<Json>[];
      for(final value in raw){
        final layer=Map<String,dynamic>.of(value as Json);
        if(layer.containsKey('puppet_time647')){
          final time=seconds(layer.remove('puppet_time647')),id=layer.remove('puppet_id647'),path=layer['path'];
          if(id is! String||path is! String||id.isEmpty||layer['source_time']!=null||layer['scene']!=null)throw const FormatException('2D合成素材不正');
          final choice=layer.remove('puppet_animation648');if(choice!=null&&choice is! String)throw const FormatException('2Dアニメーション指定不正');
          final model=await _model(path),pose=await model.session(id,choice as String?).evaluateAsync650(time,cancelled:cancelled650);
          if(pose==null)throw StateError('2Dフレーム生成中断');
          final mesh=await model.meshFrame653(pose,width,height);
          if(mesh!=0){meshLeases.add(mesh);if(cancelled650?.call()==true)throw StateError('2Dフレーム生成中断');layer['path']='$puppetMeshPrefix653$mesh';layers.add(layer);continue;}
          final displayPose=pose.gpuBonePackets737.isEmpty?pose:pose.cpuFallback737();
          final recorder=ui.PictureRecorder();
          try{final canvas=Canvas(recorder);canvas.scale(width/768,height/432);paintPuppetLive607(canvas,const Size(768,432),displayPose.document,model.source.doc,model.source.images); }catch(_){recorder.endRecording().dispose();rethrow;}
          final picture=recorder.endRecording();
          try{
            final image=await picture.toImage(width,height);
            try{final bytes=await image.toByteData(format:ui.ImageByteFormat.rawStraightRgba);if(bytes==null)throw StateError('2D素材RGBA生成失敗');if(cancelled650?.call()==true)throw StateError('2Dフレーム生成中断');final token=_rasterStore651.insert(bytes.buffer.asUint8List(bytes.offsetInBytes,bytes.lengthInBytes),width:width,height:height);leases.add(token);layer['path']='$puppetRasterPrefix651$token';}finally{image.dispose();}
          }finally{picture.dispose();}
        }
        layers.add(layer);
      }
      return await render(jsonEncode({...data,'layers':layers}));
    }finally{try{for(final token in meshLeases.reversed){_meshStore653!.release(token);}}finally{for(final token in leases.reversed){_rasterStore651.release(token);}}}
  }
  void clear(){for(final model in _models.values){model.dispose();}_models.clear();}
}
class _Model647 {
  _Model647(this.source,this.meshStore);
  final NativePuppetMesh653? meshStore;
  final _textureTokens=<int,int>{};
  final _topology658=PuppetTopologyLease658();
  final _plan664=PuppetAffinePlanCache664();
  final _packetMemo710=PuppetAffinePacketMemo710();
  Future<int> meshFrame653(PuppetPose606 pose,int width,int height)async{
    final store=meshStore;if(store==null)return 0;
    var activePose=pose,posed=pose.document;
    try{
      if(pose.gpuBonePackets737.isNotEmpty){
        final capability=store.gpuCapability737;
        if(capability!=1){activePose=pose.cpuFallback737();posed=activePose.document;}
      }
      Future<int> texture(int index)async{
        var token=_textureTokens[index];if(token!=null)return token;
        final image=source.images[index];if(image==null)return 0;
        token=await store.texture(image);if(token!=0)_textureTokens[index]=token;return token;
      }
      Future<int> submitAffine(PuppetPose606 candidate)async{
        final affine=_plan664.resolve(candidate,source.doc);if(affine==null)return 0;
        final parts=<Map<String,dynamic>>[];
        for(final (index,geometry,masks,blend) in affine){
          final token=await texture(index);if(token==0)return 0;
          final coverage=<Map<String,dynamic>>[];
          for(final (sourceIndex,mode,threshold,g) in masks){final sourceToken=sourceIndex==null?null:await texture(sourceIndex);if(sourceIndex!=null&&sourceToken==0)return 0;coverage.add({'texture':sourceToken,'mode':mode,'threshold':threshold,'geometry':g});}
          parts.add({'texture':token,'geometry':geometry,'masks':coverage,'blend':blend});
        }
        return store.affineFrame659(width,height,parts,_topology658,memo710:_packetMemo710);
      }
      var token=await submitAffine(activePose);if(token!=0)return token;
      if(activePose.gpuBonePackets737.isNotEmpty){
        // Unsupported adapters and old native libraries transparently retry
        // with canonical CPU offsets rather than displaying an unskinned pose.
        final fallback=activePose.cpuFallback737();posed=fallback.document;
        token=await submitAffine(fallback);if(token!=0)return token;
      }
      final plan=PuppetMeshPlan653.buildBlend655(posed,source.doc);if(plan==null)return 0;
      final parts=<Map<String,dynamic>>[];
      for(final (index,vertices,masks,blend) in plan){
        final token=await texture(index);if(token==0)return 0;
        final coverage=<Map<String,dynamic>>[];
        for(final (sourceIndex,mode,threshold,geometry) in masks){
          final sourceToken=sourceIndex==null?null:await texture(sourceIndex);if(sourceToken==0)return 0;
          coverage.add({'texture':sourceToken,'mode':mode,'threshold':threshold,'vertices':geometry});
        }
        parts.add({'texture':token,'vertices':vertices,'masks':coverage,'blend':blend});
      }
      return store.frame(width,height,parts,topology658:_topology658);
    }on ArgumentError{return 0;} // older native library: keep raster route
  }
  void dispose(){_packetMemo710.clear();_plan664.clear();_sessions.clear();if(meshStore!=null)_topology658.clear(meshStore!.release);for(final t in _textureTokens.values){meshStore!.release(t);}_textureTokens.clear();source.dispose();}
  final NijiLive607 source;
  final _sessions=<String,(String?,PuppetTimeline642)>{};
  PuppetTimeline642 session(String id,String? choice){
    final saved=_sessions.remove(id);if(saved!=null&&saved.$1==choice){_sessions[id]=saved;return saved.$2;}
    final animation=PuppetAnimationChoice648.animation(source.doc,choice);
    while(_sessions.length>=16){_sessions.remove(_sessions.keys.first);}
    final session=PuppetTimeline642(source.doc,animation,reuseStaticPose664:true,allowGpuSkin737:true,allowGpuPhysics639:true);_sessions[id]=(choice,session);return session;
  }
}
