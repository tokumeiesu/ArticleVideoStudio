import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'jizura_avi838.dart';
import 'jizura_fonts840.dart';
import 'platform/native_library.dart' as platform;
import 'package:flutter/services.dart';
import 'package:webview_all/webview_all.dart';
import 'core.dart';

/// Executes the bundled MIT JIZURA engine locally, never the public website.
class JizuraOriginal836 {
  static Future<Json> plan(Json input,{File? motionFile,bool Function()? alive,void Function(int,int)? progress}) async {
    final html = await rootBundle.loadString('assets/jizura/jizura836.html');
    final session = await OffscreenWebViewSession.create();
    try {
      final view = session.controller;
      await view.setJavaScriptMode(JavaScriptMode.unrestricted);
      final loaded = Completer<void>();
      await view.setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (r) =>
          r.url == 'about:blank' || r.url.startsWith('data:text/html')
            ? NavigationDecision.navigate : NavigationDecision.prevent,
        onPageFinished: (_) { if (!loaded.isCompleted) loaded.complete(); },
      ));
      // WebView2 NavigateToString rejects documents beyond 2 MiB. Keep the
      // original HTML in the signed Flutter bundle and transfer script data in
      // bounded chunks through the existing trusted native adapter.
      final scriptAt=html.indexOf('<script>');
      final scriptEnd=html.lastIndexOf('</script>');
      await view.loadHtmlString(html.substring(0,scriptAt));
      await loaded.future.timeout(const Duration(seconds: 20));
      final payload=base64Encode(utf8.encode(html.substring(scriptAt+8,scriptEnd)));
      await view.runJavaScript('window.__avsParts = [];');
      for(var i=0;i<payload.length;i+=65536){
        final end=(i+65536).clamp(0,payload.length);
        await view.runJavaScript('window.__avsParts.push("${payload.substring(i,end)}");');
      }
      await view.runJavaScript(r'''
        (() => {
          const bytes=atob(window.__avsParts.join(''));
          delete window.__avsParts;
          const script=document.createElement('script');
          script.text=new TextDecoder().decode(Uint8Array.from(bytes,c=>c.charCodeAt(0)));
          document.head.appendChild(script);
        })();
      ''');
      final faces=<String>[];
      for(final id in ['sans','serif']){
        if(alive?.call()==false)throw StateError('JIZURA render superseded');
        try{
          final support=await platform.applicationDataRoot();
          final cache=Directory('${support.path}/assets/jizura-fonts840');
          final data=base64Encode(await JizuraFonts840.read(id,cache));
          await view.runJavaScript('window.__avsFontParts840 = [];');
          for(var i=0;i<data.length;i+=98304){
            if(alive?.call()==false)throw StateError('JIZURA render superseded');
            final end=(i+98304).clamp(0,data.length);
            await view.runJavaScript('window.__avsFontParts840.push("${data.substring(i,end)}");');
          }
          await view.runJavaScript('window.AVS_JIZURA_INSTALL_FONT840("$id");');
          final deadline=Stopwatch()..start();
          while(deadline.elapsed<const Duration(seconds:12)){
            if(alive?.call()==false)throw StateError('JIZURA render superseded');
            final raw=await view.runJavaScriptReturningResult(
              'window.__avsFonts840?.$id ?? "failed"',
            ).timeout(const Duration(seconds:3));
            final state=raw is String&&raw.startsWith('"')?jsonDecode(raw):raw;
            if(state=='ready'){faces.add(id);break;}
            if(state=='failed')break;
            await Future<void>.delayed(const Duration(milliseconds:35));
          }
        }catch(_){
          if(alive?.call()==false)rethrow;
        }
      }
      final arg = jsonEncode(jsonEncode(input));
      final raw = await view.runJavaScriptReturningResult(
        'JSON.stringify(window.AVS_JIZURA_PLAN(JSON.parse($arg)))',
      ).timeout(const Duration(seconds: 12));
      Object? data = raw;
      for (var i=0;i<2&&data is String;i++) {data=jsonDecode(data);}
      if (data is! Map || data['cuts'] is! List) {throw StateError('JIZURA 0.14.0 plan unavailable');}
      final plan=Map<String,dynamic>.from(data);
      plan['fontFaces840']=faces;
      final cuts=plan['cuts'] as List;
      if(motionFile!=null&&cuts.isNotEmpty){
        try{
          final start=input['motionStart'] as num? ?? 0;
          final metaRaw=await view.runJavaScriptReturningResult(
            'window.AVS_JIZURA_MOTION_INIT($start)',
          ).timeout(const Duration(seconds:12));
          Object? meta=metaRaw;
          for(var i=0;i<2&&meta is String;i++){meta=jsonDecode(meta);}
          final count=(meta as Map)['count'] as int,fps=meta['fps'] as int;
          final file=await motionFile.open(mode:FileMode.write);
          try{
            final writer=JizuraAvi838(file,count,fps);
            for(var i=0;i<count;i++){
              if(alive?.call()==false){throw StateError('JIZURA render superseded');}
              Object? jpg=await view.runJavaScriptReturningResult(
                'window.AVS_JIZURA_MOTION_FRAME($i,"jpeg")',
              ).timeout(const Duration(seconds:12));
              if(jpg is String&&jpg.startsWith('"'))jpg=jsonDecode(jpg);
              if(jpg is! String||jpg.length>5600000){throw StateError('JIZURA JPEG frame unavailable');}
              await writer.add(base64Decode(jpg));
              if(i==0||i%12==11||i+1==count){progress?.call(i+1,count);}
            }
            writer.finish();
          }finally{await file.close();}
          plan['_movie']={'path':motionFile.path,'count':count,'fps':fps};
          return plan;
        }catch(e){
          if(await motionFile.exists()){await motionFile.delete();}
          if(alive?.call()==false){rethrow;}
          plan['_motionFallback']=true;
        }
      }
      // Exact upstream frame composition for previews of explicit style/recommend
      // choices. The stock AVS track still holds each frame for its cut duration.
      if(input['originalFrames']==true&&cuts.length<=60){
        final frames=<String?>[];
        for(var i=0;i<cuts.length;i++){
          try{
            Object? frame=await view.runJavaScriptReturningResult(
              'window.AVS_JIZURA_FRAME($i)',
            ).timeout(const Duration(seconds: 8));
            if(frame is String&&frame.startsWith('"'))frame=jsonDecode(frame);
            frames.add(frame is String&&frame.length>100&&frame.length<4000000?frame:null);
          }catch(_){frames.add(null);}
        }
        plan['_frames']=frames;
      }
      return plan;
    } finally {
      await session.close();
    }
  }
}

