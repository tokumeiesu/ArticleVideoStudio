import 'dart:async';
import 'dart:convert';
import 'dart:io';

// Real official endpoints, including the initial WebSocket status message.
// Successful transport checks do not establish inference compatibility.
Future<void> probeComfyBackend483(Uri uri)async{
 if(uri.scheme!='http'||uri.host!='127.0.0.1'||!uri.hasPort||uri.userInfo.isNotEmpty)throw StateError('不正な内部接続先');
 final http=HttpClient()..connectionTimeout=const Duration(seconds:5);http.findProxy=(_)=>'DIRECT';
 try{
  Future<List<int>> get(String path)async{
   final request=await http.getUrl(uri.resolve(path));request.followRedirects=false;
   final response=await request.close().timeout(const Duration(seconds:15));
   if(response.statusCode!=200)throw StateError('$path HTTP ${response.statusCode}');
   final bytes=<int>[];
   await for(final b in response.timeout(const Duration(seconds:15))){if(bytes.length+b.length>64*1024*1024)throw StateError('API応答容量超過');bytes.addAll(b);}
   return bytes;
  }
  final html=utf8.decode(await get(''));if(!html.toLowerCase().contains('<html'))throw StateError('公式GUI HTML不正');
  final nodes=jsonDecode(utf8.decode(await get('object_info')));if(nodes is! Map||nodes.isEmpty||!nodes.values.any((v)=>v is Map&&v.containsKey('input')))throw StateError('公式ノード情報不正');
  final stats=jsonDecode(utf8.decode(await get('system_stats')));if(stats is! Map||stats['system'] is! Map||stats['devices'] is! List)throw StateError('公式システム情報不正');
  final socket=await WebSocket.connect(uri.replace(scheme:'ws',path:'/ws').toString(),customClient:http).timeout(const Duration(seconds:10));
  try{
   final event=await socket.first.timeout(const Duration(seconds:10));
   if(event is! String)throw StateError('公式WebSocket初期応答不正');
   final status=jsonDecode(event);if(status is! Map||status['type']!='status'||status['data'] is! Map)throw StateError('公式WebSocket状態応答不正');
  }finally{await socket.close().timeout(const Duration(seconds:5));}
 }finally{http.close(force:true);}
}

// A Manager-specific response is required; generic backend readiness is insufficient.
Future<void> probeComfyManager489(Uri uri)async{
 if(uri.scheme!='http'||uri.host!='127.0.0.1'||!uri.hasPort||uri.userInfo.isNotEmpty)throw StateError('不正なManager接続先');
 final http=HttpClient()..connectionTimeout=const Duration(seconds:5);http.findProxy=(_)=>'DIRECT';
 try{
  for(final path in ['v2/manager/version','manager/version','api/manager/version']){
   final request=await http.getUrl(uri.resolve(path));request.followRedirects=false;
   final response=await request.close().timeout(const Duration(seconds:10));
   final bytes=<int>[];
   await for(final b in response.timeout(const Duration(seconds:10))){if(bytes.length+b.length>8192)throw StateError('Manager応答容量超過');bytes.addAll(b);}
   if(response.statusCode!=200)continue;
   final body=utf8.decode(bytes).trim();
   if(RegExp(r'^"?[vV]?[0-9]+\.[0-9]+(?:\.[0-9]+)?(?:[-+][a-zA-Z0-9.]+)?"?$').hasMatch(body))return;
   try{final obj=jsonDecode(body);if(obj is Map&&obj['version'] is String&&RegExp(r'^[vV]?[0-9]+\.[0-9]+').hasMatch(obj['version']))return;}catch(_){}
  }
  throw StateError('公式ManagerのバージョンAPI未確認');
 }finally{http.close(force:true);}
}
