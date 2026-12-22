// App-private official UI assets. Data acquisition only, no WebView or execution.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';

const _maxWheel481=512*1024*1024;
class ComfyFrontendTransport481 {
  final HttpClient _http=HttpClient()..connectionTimeout=const Duration(seconds:20)..autoUncompress=false;
  Future<HttpClientResponse> _get(Uri uri,{bool allowNotFound=false})async{
    if(uri.scheme!='https'||uri.userInfo.isNotEmpty||uri.hasPort||uri.hasQuery||uri.hasFragment||!((uri.host=='pypi.org'&&RegExp(r'^/pypi/[a-z0-9][a-z0-9-]{0,79}/(?:[A-Za-z0-9][A-Za-z0-9.!+_-]{0,63}/)?json$').hasMatch(uri.path))||(uri.host=='files.pythonhosted.org'&&uri.path.startsWith('/packages/'))))throw const FormatException('公式フロントエンドURL不正');
    final req=await _http.getUrl(uri).timeout(const Duration(seconds:30));req.followRedirects=false;
    req.headers.set(HttpHeaders.userAgentHeader,'AVS-Next-ComfyUI-Frontend');req.headers.set(HttpHeaders.acceptEncodingHeader,'identity');
    final res=await req.close().timeout(const Duration(seconds:30));
    if(res.statusCode!=200&&!(allowNotFound&&res.statusCode==404))throw HttpException('Frontend HTTP ${res.statusCode}',uri:uri);
    return res;
  }
  Future<Map<String,dynamic>> download(String version,Directory stage)async{
    if(!RegExp(r'^[A-Za-z0-9][A-Za-z0-9.!+_-]{0,79}$').hasMatch(version))throw const FormatException('Frontend version');
    final res=await _get(Uri.https('pypi.org','/pypi/comfyui-frontend-package/$version/json'));
    final bytes=<int>[];
    await for(final chunk in res.timeout(const Duration(seconds:30))){if(bytes.length+chunk.length>4*1024*1024)throw const FormatException('Frontend metadata too large');bytes.addAll(chunk);}
    final data=jsonDecode(utf8.decode(bytes));
    if(data is! Map||data['info'] is! Map||data['info']['name'] is! String|| (data['info']['name'] as String).toLowerCase().replaceAll(RegExp(r'[-_.]+'),'-')!='comfyui-frontend-package'||data['info']['version']!=version||data['urls'] is! List)throw const FormatException('Frontend metadata identity');
    final wheels=(data['urls'] as List).whereType<Map>().where((f)=>f['packagetype']=='bdist_wheel'&&f['yanked']==false&&f['filename'] is String&&RegExp(r'^comfyui_frontend_package-[A-Za-z0-9.!+_]+-py3-none-any\.whl$').hasMatch(f['filename'] as String)).toList();
    if(wheels.length!=1)throw const FormatException('公式汎用frontend wheelが一意に見つかりません');
    final f=wheels.single,filename=f['filename'] as String,size=f['size'],hash=f['digests'] is Map?f['digests']['sha256']:null,url=f['url'];
    if(size is! int||size<=0||size>_maxWheel481||hash is! String||!RegExp(r'^[a-f0-9]{64}$').hasMatch(hash)||url is! String)throw const FormatException('Frontend wheel metadata');
    final uri=Uri.parse(url);if(uri.host!='files.pythonhosted.org'||uri.pathSegments.last!=filename)throw const FormatException('Frontend wheel URL identity');
    final response=await _get(uri);if(response.contentLength>=0&&response.contentLength!=size)throw const FormatException('Frontend wheel size');
    final file=File('${stage.path}/$filename'),out=await file.open(mode:FileMode.write);var count=0;final watch=Stopwatch()..start();
    try{
      await for(final chunk in response.timeout(const Duration(seconds:60))){count+=chunk.length;if(count>size||watch.elapsed>const Duration(minutes:20))throw const FormatException('Frontend download limit');await out.writeFrom(chunk);}
      await out.flush();
    }finally{await out.close();}
    if(count!=size||(await sha256.bind(file.openRead()).first).toString()!=hash)throw const FormatException('Frontend wheel SHA-256 mismatch');
    return {'filename':filename,'size':size,'sha256':hash};
  }
  // Metadata and pure wheel bytes for the mobile dependency staging path.
  Future<String> dependencyMetadata493(String name,String? version)async{
    if(!RegExp(r'^[a-z0-9][a-z0-9-]{0,79}$').hasMatch(name)||(version!=null&&!RegExp(r'^[A-Za-z0-9][A-Za-z0-9.!+_-]{0,63}$').hasMatch(version)))throw const FormatException('依存パッケージ識別子不正');
    final res=await _get(Uri.https('pypi.org','/pypi/$name/${version==null?"":"$version/"}json'));
    final bytes=<int>[];final watch=Stopwatch()..start();
    await for(final chunk in res.timeout(const Duration(seconds:30))){if(bytes.length+chunk.length>4*1024*1024||watch.elapsed>const Duration(minutes:2))throw const FormatException('依存メタデータ取得上限');bytes.addAll(chunk);}
    return utf8.decode(bytes);
  }
  // Missing native distributions are blockers rather than failed updates.
  Future<String?> nativeMetadata494(String name)async{
    if(!RegExp(r'^[a-z0-9][a-z0-9-]{0,79}$').hasMatch(name))throw const FormatException('ネイティブ依存識別子不正');
    final res=await _get(Uri.https('pypi.org','/pypi/$name/json'),allowNotFound:true);
    final bytes=<int>[];final watch=Stopwatch()..start();
    await for(final chunk in res.timeout(const Duration(seconds:30))){if(bytes.length+chunk.length>4*1024*1024||watch.elapsed>const Duration(minutes:2))throw const FormatException('ネイティブ依存情報取得上限');bytes.addAll(chunk);}
    return res.statusCode==404?null:utf8.decode(bytes);
  }
  Future<void> dependencyWheel493(Map item,Directory stage)async{
    final filename=item['filename'],size=item['size'],hash=item['sha256'],url=item['url'];
    if(filename is! String||!RegExp(r'^[A-Za-z0-9_.+!-]{1,200}\.whl$').hasMatch(filename)||size is! int||size<1||size>_maxWheel481||hash is! String||!RegExp(r'^[a-f0-9]{64}$').hasMatch(hash)||url is! String)throw const FormatException('依存wheel情報不正');
    final uri=Uri.parse(url);if(uri.host!='files.pythonhosted.org'||uri.pathSegments.isEmpty||uri.pathSegments.last!=filename)throw const FormatException('依存wheel URL不一致');
    final response=await _get(uri);if(response.contentLength>=0&&response.contentLength!=size)throw const FormatException('依存wheel容量不一致');
    final file=File('${stage.path}/$filename');if(await file.exists())throw const FormatException('重複wheel');
    final out=await file.open(mode:FileMode.write);var count=0;final watch=Stopwatch()..start();
    try{await for(final chunk in response.timeout(const Duration(seconds:60))){count+=chunk.length;if(count>size||watch.elapsed>const Duration(minutes:20))throw const FormatException('依存wheel取得上限');await out.writeFrom(chunk);}await out.flush();}finally{await out.close();}
    if(count!=size||(await sha256.bind(file.openRead()).first).toString()!=hash)throw const FormatException('依存wheel SHA-256不一致');
  }
  void close()=>_http.close(force:true);
}
