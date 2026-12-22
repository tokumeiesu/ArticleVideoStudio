import 'dart:async';
import 'platform/native_library.dart' as platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:webview_all/webview_all.dart';

// Only the exact AVS-owned loopback HTTP origin may be used as a top-level URL.
// This is not a network sandbox for JavaScript/subresources or Python code.
bool comfyWebViewOrigin491(Uri origin,Uri? target)=>
    origin.scheme=='http'&&origin.host=='127.0.0.1'&&origin.hasPort&&origin.port>0&&origin.userInfo.isEmpty&&
    target!=null&&target.scheme=='http'&&target.host=='127.0.0.1'&&target.port==origin.port&&target.userInfo.isEmpty;

class ComfyWebView491 extends StatefulWidget {
  const ComfyWebView491({super.key,required this.uri,required this.onLoaded,required this.onError});
  final Uri uri;
  final VoidCallback onLoaded;
  final ValueChanged<String> onError;
  @override State<ComfyWebView491> createState()=>_ComfyWebView491State();
}

class _ComfyWebView491State extends State<ComfyWebView491> {
  OffscreenWebViewSession? _session;
  WebViewController? _controller;
  String? _error;
  int _generation=0;
  Timer? _loadTimer;
  bool _failed=false;
  @override void initState(){super.initState();_scheduleOpen();}
  void _scheduleOpen(){final generation=_generation;WidgetsBinding.instance.addPostFrameCallback((_){if(mounted&&generation==_generation)unawaited(_open());});}
  @override void didUpdateWidget(covariant ComfyWebView491 oldWidget){
    super.didUpdateWidget(oldWidget);
    if(oldWidget.uri!=widget.uri){_invalidate();_scheduleOpen();}
  }
  void _invalidate(){
    ++_generation;_loadTimer?.cancel();_loadTimer=null;
    final session=_session;_session=null;_controller=null;
    if(session!=null)unawaited(_close(session));
  }
  Future<void> _close(OffscreenWebViewSession session)async{try{await session.close();}catch(e){debugPrint('ComfyUI WebView cleanup: $e');}}
  @override void dispose(){_invalidate();super.dispose();}
  Future<void> _open()async{
    final generation=++_generation,uri=widget.uri;
    bool current()=>mounted&&generation==_generation;
    _failed=false;_error=null;
    void fail(String message){
      if(!current()||_failed)return;
      _failed=true;_loadTimer?.cancel();
      setState(()=>_error=message);
      widget.onError(message);
      // Detach the controller and close its native session; late callbacks are stale.
      _invalidate();
    }
    if(!comfyWebViewOrigin491(uri,uri)){fail('不正な内部URL');return;}
    try{
      // An owning session gives deterministic native cleanup on all five targets.
      // Do not time out create() itself: a late result still needs to be closed.
      _loadTimer=Timer(const Duration(seconds:60),()=>fail('公式GUI読込タイムアウト'));
      final session=await OffscreenWebViewSession.create();
      if(!current()){await _close(session);return;}
      _session=session;
      final view=session.controller;
      await view.setJavaScriptMode(JavaScriptMode.unrestricted);
      if(!current())return;
      await view.setNavigationDelegate(NavigationDelegate(
        onNavigationRequest:(r)=>current()&&comfyWebViewOrigin491(uri,Uri.tryParse(r.url))?NavigationDecision.navigate:NavigationDecision.prevent,
        onPageFinished:(url){if(current()&&!_failed&&comfyWebViewOrigin491(uri,Uri.tryParse(url))){_loadTimer?.cancel();widget.onLoaded();}},
        onWebResourceError:(e){if(e.isForMainFrame==true)fail(e.description);},
      ));
      if(!current())return;
      setState(()=>_controller=view);
      await view.loadRequest(uri);
    }catch(e){
      final hint=platform.comfyWebViewErrorHint531;
      fail('$e$hint');
    }
  }
  @override Widget build(BuildContext context){
    final error=_error,controller=_controller;
    if(error!=null)return Center(child:SelectableText(error));
    if(controller==null)return const Center(child:CircularProgressIndicator());
    return ClipRect(child:WebViewWidget(controller:controller,gestureRecognizers:{Factory<OneSequenceGestureRecognizer>(()=>EagerGestureRecognizer())}));
  }
}
