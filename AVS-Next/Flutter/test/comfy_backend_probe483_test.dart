import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/comfy_backend_probe483.dart';

void main(){
 test('API and WebSocket require real responses',()async{
  final server=await HttpServer.bind(InternetAddress.loopbackIPv4,0);
  var good=true;
  server.listen((r)async{
   if(r.uri.path=='/ws'){
    final socket=await WebSocketTransformer.upgrade(r);socket.add(jsonEncode({'type':'status','data':{}}));await socket.done;return;
   }
   if(r.uri.path=='/')r.response.write('<html></html>');
   else if(r.uri.path=='/object_info')r.response.write(jsonEncode(good?{'Test':{'input':{}}}:{}));
   else if(r.uri.path=='/system_stats')r.response.write(jsonEncode({'system':{},'devices':[]}));
   else r.response.statusCode=404;
   await r.response.close();
  });
  try{
   final uri=Uri.parse('http://127.0.0.1:${server.port}/');
   await probeComfyBackend483(uri);good=false;
   await expectLater(probeComfyBackend483(uri),throwsStateError);
  }finally{await server.close(force:true);}
 });
 test('Manager version must be distinct from generic HTML fallback',()async{
  final server=await HttpServer.bind(InternetAddress.loopbackIPv4,0);
  var good=true;
  server.listen((r)async{
   if(r.uri.path=='/v2/manager/version'&&good)r.response.write('V4.2.2');
   else r.response.write('<html>fallback</html>');
   await r.response.close();
  });
  try{
   final uri=Uri.parse('http://127.0.0.1:${server.port}/');
   await probeComfyManager489(uri);good=false;
   await expectLater(probeComfyManager489(uri),throwsStateError);
  }finally{await server.close(force:true);}
 });
 test('Manager rejects external address',()async{
  await expectLater(probeComfyManager489(Uri.parse('https://example.com:443/')),throwsStateError);
 });
 test('reject external addresses',()async{
  await expectLater(probeComfyBackend483(Uri.parse('https://example.com:443/')),throwsStateError);
 });
}
