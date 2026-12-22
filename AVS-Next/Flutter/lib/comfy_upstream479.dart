// Shared, app-private upstream source acquisition. No source execution or external server.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';

const _repo='https://api.github.com/repos/Comfy-Org/ComfyUI';
final _commitPattern=RegExp(r'^[0-9a-f]{40}$');
final _tagPattern=RegExp(r'^v?[0-9]+\.[0-9]+\.[0-9]+$');
final _hashPattern=RegExp(r'^[0-9a-f]{64}$');
const _sourceMax=512*1024*1024; // Source archive only, never model size.
class ComfyRelease479 {
  const ComfyRelease479(this.tag,this.commit,this.published);
  final String tag,commit;
  final DateTime published;
  Map<String,dynamic> toJson()=>{'tag':tag,'commit':commit,'published':published.toUtc().toIso8601String()};
  factory ComfyRelease479.fromJson(Map data){
    final tag=data['tag'],commit=data['commit'],published=data['published'];
    if(tag is! String||!_tagPattern.hasMatch(tag)||commit is! String||!_commitPattern.hasMatch(commit)||published is! String)throw const FormatException('ComfyUI release identity');
    return ComfyRelease479(tag,commit,DateTime.parse(published).toUtc());
  }
}
abstract class ComfySourceTransport479 {
  Future<Map<String,dynamic>> json(Uri uri);
  Future<void> download(Uri uri,File destination);
  void close();
}
class GithubComfyTransport479 implements ComfySourceTransport479 {
  final HttpClient _http=HttpClient()..connectionTimeout=const Duration(seconds:20)..autoUncompress=false;
  Future<HttpClientResponse> _get(Uri uri)async{
    // Only official endpoints constructed locally, never a URL from release JSON.
    if(uri.scheme!='https'||uri.userInfo.isNotEmpty||uri.hasPort||!(const {'api.github.com','codeload.github.com'}).contains(uri.host))throw const FormatException('ComfyUI upstream URL');
    final req=await _http.getUrl(uri).timeout(const Duration(seconds:30));
    req.followRedirects=false;
    req.headers.set(HttpHeaders.userAgentHeader,'AVS-Next-ComfyUI-Source');
    req.headers.set(HttpHeaders.acceptEncodingHeader,'identity');
    if(uri.host=='api.github.com')req.headers.set(HttpHeaders.acceptHeader,'application/vnd.github+json');
    final res=await req.close().timeout(const Duration(seconds:30));
    if(res.statusCode!=200)throw HttpException('ComfyUI upstream HTTP ${res.statusCode}',uri:uri);
    return res;
  }
  @override Future<Map<String,dynamic>> json(Uri uri)async{
    final res=await _get(uri);final bytes=<int>[];
    await for(final chunk in res.timeout(const Duration(seconds:30))){
      if(bytes.length+chunk.length>4*1024*1024)throw const FormatException('Release metadata too large');
      bytes.addAll(chunk);
    }
    final data=jsonDecode(utf8.decode(bytes));
    if(data is! Map<String,dynamic>)throw const FormatException('Release metadata format');
    return data;
  }
  @override Future<void> download(Uri uri,File destination)async{
    final res=await _get(uri);var count=0;
    if(res.contentLength>_sourceMax)throw const FormatException('Source archive too large');
    final out=await destination.open(mode:FileMode.write);
    try{
      await for(final chunk in res.timeout(const Duration(seconds:60))){
        count+=chunk.length;if(count>_sourceMax)throw const FormatException('Source archive too large');
        await out.writeFrom(chunk);
      }
      if(res.contentLength>=0&&count!=res.contentLength)throw const FormatException('Incomplete source archive');
      await out.flush();
    }finally{await out.close();}
  }
  @override void close()=>_http.close(force:true);
}
class ComfySourceStore479 {
  ComfySourceStore479(this.root,this.transport);
  final Directory root;
  final ComfySourceTransport479 transport;
  Future<ComfyRelease479> latest()async{
    final release=await transport.json(Uri.parse('$_repo/releases/latest'));
    final tag=release['tag_name'];
    if(release['draft']!=false||release['prerelease']!=false||tag is! String||!_tagPattern.hasMatch(tag))throw const FormatException('Unsupported non-stable release');
    final commit=await transport.json(Uri.parse('$_repo/commits/$tag'));
    return ComfyRelease479.fromJson({'tag':tag,'commit':commit['sha'],'published':release['published_at']});
  }
  Future<String> _digest(File f)async=>(await sha256.bind(f.openRead()).first).toString();
  Future<void> _checkZip(File file)async{
    final length=await file.length();
    if(length<22||length>_sourceMax)throw const FormatException('Invalid source ZIP size');
    final handle=await file.open();
    try{
      final header=await handle.read(4);
      if(header.length!=4||header[0]!=80||header[1]!=75||header[2]!=3||header[3]!=4)throw const FormatException('Invalid ZIP signature');
      final tailSize=length<65557?length:65557;
      await handle.setPosition(length-tailSize);final tail=await handle.read(tailSize);
      for(var i=tail.length-22;i>=0;i--){
        if(tail[i]==80&&tail[i+1]==75&&tail[i+2]==5&&tail[i+3]==6&&i+22+tail[i+20]+256*tail[i+21]==tail.length)return;
      }
      throw const FormatException('Missing ZIP end record');
    }finally{await handle.close();}
  }
  static String cacheLeaf(String path)=>path.split(RegExp(r'[/\\]')).where((p)=>p.isNotEmpty).lastOrNull??'';
  Future<ComfyRelease479?> _receipt(Directory dir)async{
    try{
      if(await FileSystemEntity.type(dir.path,followLinks:false)!=FileSystemEntityType.directory)return null;
      final f=File('${dir.path}/source.zip'),receipt=File('${dir.path}/receipt.json');
      if(await FileSystemEntity.type(f.path,followLinks:false)!=FileSystemEntityType.file||await FileSystemEntity.type(receipt.path,followLinks:false)!=FileSystemEntityType.file||await receipt.length()>8192)return null;
      final data=jsonDecode(await receipt.readAsString());
      if(data is! Map||data['schema']!=1||data['executed']!=false||data['sha256'] is! String||!_hashPattern.hasMatch(data['sha256'])||data['bytes']!=await f.length())return null;
      final release=ComfyRelease479.fromJson(data);
      if(cacheLeaf(dir.path)!=release.commit)return null;
      await _checkZip(f);
      if(await _digest(f)!=data['sha256'])return null;
      return release;
    }catch(_){return null;}
  }
  Future<ComfyRelease479?> cached()async{
    if(!await root.exists())return null;
    ComfyRelease479? newest;
    await for(final entry in root.list(followLinks:false)){
      if(entry is! Directory||!_commitPattern.hasMatch(cacheLeaf(entry.path)))continue;
      final v=await _receipt(entry);
      if(v!=null&&(newest==null||v.published.isAfter(newest.published)))newest=v;
    }
    return newest;
  }
  Future<ComfyRelease479> refresh(void Function(String) report)async{
    await root.create(recursive:true);
    if(await FileSystemEntity.type(root.path,followLinks:false)!=FileSystemEntityType.directory)throw const FileSystemException('Invalid source store');
    final previous=await cached();report('公式リリースを確認中');
    final release=await latest();
    if(previous!=null&&release.published.isBefore(previous.published))return previous; // Never automatically downgrade.
    final dest=Directory('${root.path}/${release.commit}');
    final existing=await _receipt(dest);if(existing!=null)return existing;
    if(await FileSystemEntity.type(dest.path,followLinks:false)!=FileSystemEntityType.notFound)throw const FileSystemException('既存ソースの検証に失敗しました（上書きしません）');
    final stage=await root.createTemp('.stage-');
    try{
      report('ComfyUI ${release.tag} のソースを取得中');
      final archive=File('${stage.path}/source.zip');
      await transport.download(Uri.parse('https://codeload.github.com/Comfy-Org/ComfyUI/zip/${release.commit}'),archive);
      await _checkZip(archive);final hash=await _digest(archive);
      await File('${stage.path}/receipt.json').writeAsString(jsonEncode({'schema':1,...release.toJson(),'sha256':hash,'bytes':await archive.length(),'executed':false,'publisherDigestVerified':false}),flush:true);
      // Atomic publication of an inert source candidate. Never replace a running runtime.
      await stage.rename(dest.path);
      return release;
    }finally{if(await stage.exists())await stage.delete(recursive:true);}
  }
}
