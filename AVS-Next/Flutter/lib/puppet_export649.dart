import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'core.dart';
import 'puppet_frame647.dart';
import 'puppet_raster651.dart';
import 'production_jobs.dart';

/// The native frame walker is the single source of timeline time and layer
/// order. Flutter rasterizes only the requested INP layers. A fresh cache is
/// owned by each export attempt (including encoder fallback).
class PuppetExport649 {
  static bool needed(Json project)=> (project['assets'] as List? ?? const []).any((a)=>a is Map&&a['kind']=='puppet');
  static Future<Json> run(Json project,Json command,Future<Json> Function() native,{PuppetRasterStore651? rasterStore651})async{
    if(!needed(project))return native();
    final control=command['control'];if(control is! String||!await Directory(control).exists())throw StateError('2D書き出しには制御ディレクトリが必要です');
    final dir=Directory('$control/.puppet649');
    if(await dir.exists())throw StateError('2D書き出しは実行中です');
    await dir.create();
    final cache=PuppetFrameCache647(rasterStore651:rasterStore651),request=File('${dir.path}/request.json'),reply=File('${dir.path}/reply.json'),abort=File('${dir.path}/abort'),cancel=File('$control/cancel');
    var finished=false,last=-1;
    Json? result;Object? nativeError;StackTrace? nativeTrace;
    // Attach both handlers before polling so the worker's failure is never an
    // unhandled asynchronous error (preflight and encoder failures included).
    final worker=Future<Json>.sync(native).then<void>((value){result=value;finished=true;},onError:(Object e,StackTrace st){nativeError=e;nativeTrace=st;finished=true;});
    void check(){if(cancel.existsSync())throw const ProductionCancelled();}
    Future<void> publish(Json value)async{
      final file=File('${dir.path}/reply.partial');await file.writeAsString(jsonEncode(value),flush:true);await file.rename(reply.path);
    }
    Future<void> waitConsumed()async{
      while(!finished&&await reply.exists()){await Future<void>.delayed(const Duration(milliseconds:5));}
    }
    try{
      while(!finished){
        check();
        if(!await request.exists()){await Future<void>.delayed(const Duration(milliseconds:5));continue;}
        if(finished)break;
        if(await request.length()>1024*1024)throw const FormatException('2D export request size');
        final data=jsonDecode(await request.readAsString()) as Json,index=data['index'],layers=data['layers'];
        if(index is! int||index<=last||layers is! List||layers.isEmpty||layers.length>32)throw const FormatException('2D export request index/layers');
        last=index;
        var published=false;
        try{
          await cache.withRasterLayers(jsonEncode({'width':data['width'],'height':data['height'],'layers':layers}),(prepared)async{
            check();if(finished)return;
            final raster=(jsonDecode(prepared) as Json)['layers'] as List;
            await publish({'index':index,'paths':[for(final layer in raster)layer['path']]});published=true;
            await waitConsumed();
          },cancelled650:()=>finished||cancel.existsSync());
        }catch(e){
          if(finished||cancel.existsSync())rethrow;
          // Do not overwrite a response that the consumer may already own.
          if(!published&&!await reply.exists()){await publish({'index':index,'error':e.toString()});await waitConsumed();}
          rethrow;
        }
      }
      await worker;
      if(nativeError!=null){check();Error.throwWithStackTrace(nativeError!,nativeTrace!);}
      return result!;
    }catch(_){
      // The native wait loop observes abort/cancel. Join before deleting the
      // handoff directory; no encoder sees a half-written frame.
      try{await abort.writeAsString('',flush:true);}finally{await worker;}
      if(cancel.existsSync()&&result!=null)return result!;
      rethrow;
    }finally{
      cache.clear();await dir.delete(recursive:true);
    }
  }
}
