// Common loopback-only, read-only asset server. Not an implementation of ComfyUI APIs.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';

class ComfyFrontendHost482 {
  ComfyFrontendHost482._(this._server,this._tree,this._assets);
  final HttpServer _server;
  final Directory _tree;
  final Map<String,String> _assets;
  bool _closed=false;
  int _active=0;
  Uri get uri=>Uri.parse('http://127.0.0.1:${_server.port}/');
  static bool safeName(String name)=>name.isNotEmpty&&name.length<=1024&&name.split('/').every((s)=>s.isNotEmpty&&s!='.'&&s!='..'&&!s.endsWith('.')&&!s.endsWith(' ')&&!RegExp(r'[\\:<>"|?*\x00-\x1f]').hasMatch(s));
  static Future<ComfyFrontendHost482> start(Directory root,Map<String,dynamic> receipt)async{
    final commit=receipt['commit'],assets=receipt['assets'];
    if(commit is! String||!RegExp(r'^[a-f0-9]{40}$').hasMatch(commit)||receipt['executed']!=false||receipt['runtime_ready']!=false||assets is! Map||assets.isEmpty||assets.length>30000)throw const FormatException('公式GUI配信記録不正');
    final files=<String,String>{};
    for(final e in assets.entries){if(e.key is! String||!safeName(e.key as String)||e.value is! String||!RegExp(r'^[a-f0-9]{64}$').hasMatch(e.value as String))throw const FormatException('GUIファイル記録不正');files[e.key as String]=e.value as String;}
    if(!files.containsKey('index.html'))throw const FormatException('公式GUI index不足');
    // Resolve root once, reject links in every candidate path component.
    var path=await root.resolveSymbolicLinks();
    for(final part in [commit,'frontend481','static']){path='$path/$part';if(await FileSystemEntity.type(path,followLinks:false)!=FileSystemEntityType.directory)throw const FormatException('公式GUI保管先不正');}
    final server=await HttpServer.bind(InternetAddress.loopbackIPv4,0,shared:false);server.idleTimeout=const Duration(seconds:15);
    final host=ComfyFrontendHost482._(server,Directory(path),Map.unmodifiable(files));
    server.listen((r)=>unawaited(host._handle(r)));return host;
  }
  static ContentType contentType(String name){
    final ext=name.split('.').last.toLowerCase();
    final types=<String,String>{'html':'text/html; charset=utf-8','js':'text/javascript; charset=utf-8','mjs':'text/javascript; charset=utf-8','css':'text/css; charset=utf-8','json':'application/json','svg':'image/svg+xml','png':'image/png','jpg':'image/jpeg','jpeg':'image/jpeg','gif':'image/gif','webp':'image/webp','ico':'image/x-icon','woff':'font/woff','woff2':'font/woff2','ttf':'font/ttf','wasm':'application/wasm','mp4':'video/mp4','webm':'video/webm','avif':'image/avif','txt':'text/plain; charset=utf-8','map':'application/json'};
    return ContentType.parse(types[ext]??'application/octet-stream');
  }
  bool sameOrigin(Uri address)=>address.scheme=='http'&&address.host=='127.0.0.1'&&address.port==uri.port&&address.userInfo.isEmpty;
  Future<void> _handle(HttpRequest r)async{
    final response=r.response;
    response.headers.set('X-Content-Type-Options','nosniff');response.headers.set('Cache-Control','no-store');response.headers.set('Referrer-Policy','no-referrer');
    response.headers.set('Content-Security-Policy',"default-src 'self'; script-src 'self' 'unsafe-inline' 'unsafe-eval' blob:; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; media-src 'self' data: blob:; font-src 'self' data:; connect-src 'self'; worker-src 'self' blob:; frame-src 'none'; frame-ancestors 'none'; object-src 'none'; base-uri 'self'; form-action 'none'");
    if(_closed||_active>=16){response.statusCode=503;await response.close();return;}
    _active++;
    try{
      if(r.connectionInfo?.remoteAddress.isLoopback!=true||r.headers.value('host')!='127.0.0.1:${_server.port}'||(r.headers.value('origin')!=null&&r.headers.value('origin')!=uri.origin)){response.statusCode=403;return;}
      final segments=r.uri.pathSegments;
      final name=r.uri.path=='/'?'index.html':segments.join('/');
      if(name=='api'||name.startsWith('api/')||name=='ws'||name=='prompt'||(!_assets.containsKey(name)&&const {'ws','prompt','object_info','system_stats','queue','history','extensions','models','embeddings','view','upload','userdata','interrupt','free','settings','features'}.contains(segments.isEmpty?'':segments.first))){
        response.statusCode=503;response.headers.contentType=ContentType.json;response.write(jsonEncode({'error':'AVS_COMFY_BACKEND_NOT_CONNECTED','runtime_ready':false}));return;
      }
      if(r.method!='GET'&&r.method!='HEAD'){response.statusCode=405;return;}
      if(!safeName(name)||segments.any((s)=>s.contains('/'))||!_assets.containsKey(name)){response.statusCode=404;return;}
      var path=_tree.path;final bits=name.split('/');
      for(var i=0;i<bits.length;i++){path='$path/${bits[i]}';final type=await FileSystemEntity.type(path,followLinks:false);if(type!=(i==bits.length-1?FileSystemEntityType.file:FileSystemEntityType.directory)){response.statusCode=404;return;}}
      final file=File(path),length=await file.length();
      if(length>256*1024*1024||(await sha256.bind(file.openRead()).first).toString()!=_assets[name]){response.statusCode=409;return;}
      response.headers.contentType=contentType(name);response.contentLength=length;
      if(r.method=='GET')await response.addStream(file.openRead());
    }catch(_){try{response.statusCode=500;}catch(_) {}}
    finally{_active--;try{await response.close();}catch(_) {}}
  }
  // The preview must not hang if a socket connects but headers/body never finish.
  Future<void> verifyPreview555()async{
    if(_closed)throw StateError('公式GUI配信は停止済みです');
    final http=HttpClient()..connectionTimeout=const Duration(seconds:5);
    http.findProxy=(_)=>'DIRECT';
    Future<int> status(Uri address,Duration limit)async{
      final request=await http.getUrl(address).timeout(limit);
      request.followRedirects=false;
      final response=await request.close().timeout(limit);
      final code=response.statusCode;
      await response.drain<void>().timeout(limit);
      return code;
    }
    try{
      final index=await status(uri,const Duration(seconds:15));
      final api=await status(uri.resolve('object_info'),const Duration(seconds:5));
      if(index!=200||api!=503)throw StateError('公式GUI配信検査不一致: $index / $api');
    }finally{http.close(force:true);}
  }
  Future<void> close()async{if(_closed)return;_closed=true;await _server.close(force:true);}
}
