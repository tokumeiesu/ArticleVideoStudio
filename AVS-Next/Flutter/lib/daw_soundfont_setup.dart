import 'avs_language822.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'audio_jobs.dart';
import 'core.dart';
import 'dock_services.dart';
import 'daw_instruments.dart';
import 'environment_tasks.dart';
import 'platform/native_library.dart' show applicationDataRoot;

// Port of StudioAudioSetupR141ifix8.BankAsync / Blob. Only the official repo,
// immutable commit URLs, bounded files, Git blob verification and local SHA256.
const _repo='mrbumpy409/GeneralUser-GS';
const _bank='GeneralUser-GS.sf2';
const _license='documentation/LICENSE.txt';
final _hex40=RegExp(r'^[0-9a-f]{40}$');
class _Blob {
  const _Blob(this.path,this.sha,this.size);final String path,sha;final int size;
  factory _Blob.read(String path,Json m,int limit){final sha=m['sha'],size=m['size'];if(m['type']!='file'||m['path']!=path||sha is! String||!_hex40.hasMatch(sha)||size is! int||size<1||size>limit)throw const FormatException('音源配布情報不正');return _Blob(path,sha,size);}
}
Future<HttpClientResponse> _get(HttpClient c,Uri uri)async{
  final req=await c.getUrl(uri).timeout(const Duration(seconds:30));req.followRedirects=false;req.headers.set('User-Agent','AVS-Next');final res=await req.close().timeout(const Duration(seconds:30));if(res.statusCode!=200)throw HttpException('HTTP ${res.statusCode}',uri:uri);return res;
}
Future<Json> _api(HttpClient c,String path)async{final res=await _get(c,Uri.parse('https://api.github.com/repos/$_repo/$path'));final data=<int>[];await for(final bytes in res.timeout(const Duration(seconds:30))){if(data.length+bytes.length>1024*1024)throw const FormatException('配布情報の容量超過');data.addAll(bytes);}return Map<String,dynamic>.from(jsonDecode(utf8.decode(data)) as Map);}
Stream<List<int>> _gitBytes(File f,int length)async*{yield ascii.encode('blob $length\u0000');yield* f.openRead();}
Future<void> _verifyBlob(File file,_Blob blob) async{final path=file.path,size=blob.size,hash=blob.sha;await Isolate.run(()=>_verifyBlobWorker585(path,size,hash));}
Future<void> _verifyBlobWorker585(String path,int size,String hash)async{final file=File(path);if(await FileSystemEntity.type(file.path,followLinks:false)!=FileSystemEntityType.file||await file.length()!=size|| (await sha1.bind(_gitBytes(file,size)).first).toString()!=hash)throw const FormatException('Git blob照合失敗');}
Future<void> _fetch(HttpClient c,String commit,_Blob blob,File file,void Function(int,int) progress)async{
  final res=await _get(c,Uri.parse('https://raw.githubusercontent.com/$_repo/$commit/${blob.path}'));if(res.contentLength>=0&&res.contentLength!=blob.size)throw const FormatException('配布サイズ不一致');final sink=file.openWrite();var count=0,flushed=0;try{await for(final bytes in res.timeout(const Duration(seconds:30))){count+=bytes.length;if(count>blob.size)throw const FormatException('音源容量超過');sink.add(bytes);if(count-flushed>=1024*1024){await sink.flush();flushed=count;progress(count,blob.size);}}await sink.flush();progress(count,blob.size);}finally{await sink.close();}await _verifyBlob(file,blob);
}
// Reuse verified installed objects offline, including the original license blob.
Future<Json?> _localBank(Directory root)async{
  if(!await root.exists())return null;
  await for(final entry in root.list(followLinks:false)){
    if(entry is! Directory)continue;
    try{final receipt=File('${entry.path}/source.json');if(await receipt.length()>8192)continue;final m=jsonDecode(await receipt.readAsString()) as Json;
      final commit=m['commit'],bank=m['bank_blob'],license=m['license_blob'];if(m['repo']!=_repo||commit is! String||!_hex40.hasMatch(commit)||!entry.path.endsWith('/gm-$commit')&&!entry.path.endsWith('\\gm-$commit')||bank is! String||!_hex40.hasMatch(bank)||license is! String||!_hex40.hasMatch(license))continue;
      final sf=File('${entry.path}/$_bank'),lf=File('${entry.path}/LICENSE.txt'),size=await sf.length(),ls=await lf.length();if(size<1||size>256*1024*1024||ls<1||ls>256*1024)continue;
      await _verifyBlob(sf,_Blob(_bank,bank,size));await _verifyBlob(lf,_Blob(_license,license,ls));final info=await runAudioJob({'op':'inspect_daw_sound_font','path':sf.path});if(info['sha256']!=m['sha256'])continue;return {'path':sf.path,'sha256':info['sha256']};
    }catch(_){/* incomplete or changed object, never overwrite */}
  }return null;
}
Future<Json?> ensureGeneralUser(BuildContext context)async{
  try{return await environmentTasks.run<Json>(soundfontEnvironment,(report)async{
    final root=Directory('${(await applicationDataRoot()).path}/daw/soundfonts');final existing=await _localBank(root);if(existing!=null)return existing;if(!context.mounted)return null;
    report('音源の配布情報・利用条件確認');return await showDialog<Json>(context:context,barrierDismissible:false,builder:(_)=>_BankSetup(root:root));
  });}catch(e){if(context.mounted)reportDaw(context,e);return null;}
}
Future<void> installGeneralUser(BuildContext context,DockServices s,Json asset)async{
  final result=await ensureGeneralUser(context);
  if(result!=null&&context.mounted)await setDaw(context,s,asset,{...dawSettings(asset),'soundfont':result['path'],'soundfont_sha256':result['sha256']});
}
class _BankSetup extends StatefulWidget{const _BankSetup({required this.root});final Directory root;@override State<_BankSetup> createState()=>_BankSetupState();}
class _BankSetupState extends State<_BankSetup>{
  final client=HttpClient()..connectionTimeout=const Duration(seconds:30);Directory? stage;String? error,commit,licenseText;_Blob? bank,license;String status='配布情報・ライセンス確認中';bool busy=true;double? progress;
  @override void initState(){super.initState();unawaited(prepare());}
  void update(VoidCallback fn){if(mounted)setState(fn);}
  Future<void> prepare()async{try{final head=await _api(client,'commits/main');final id=head['sha'];if(id is! String||!_hex40.hasMatch(id))throw const FormatException('配布コミット不正');commit=id;bank=_Blob.read(_bank,await _api(client,'contents/$_bank?ref=$id'),256*1024*1024);license=_Blob.read(_license,await _api(client,'contents/$_license?ref=$id'),256*1024);await widget.root.create(recursive:true);stage=await widget.root.createTemp('.stage-gm-');final file=File('${stage!.path}/LICENSE.txt');await _fetch(client,id,license!,file,(_,_){});final text=await file.readAsString();update((){licenseText=text;status='利用条件を確認してください';});}catch(e){update(()=>error='$e');}finally{update(()=>busy=false);}}
  Future<void> install()async{if(busy||bank==null||licenseText==null)return;update((){busy=true;error=null;status='音源の導入中';});try{final id=commit!,meta=bank!,dir=Directory('${widget.root.path}/gm-$id');File sf; if(await dir.exists()){sf=File('${dir.path}/$_bank');await _verifyBlob(sf,meta);await _verifyBlob(File('${dir.path}/LICENSE.txt'),license!);}else{sf=File('${stage!.path}/$_bank');await _fetch(client,id,meta,sf,(n,total)=>update(()=>progress=n/total));}final info=await runAudioJob({'op':'inspect_daw_sound_font','path':sf.path});if(!await dir.exists()){await File('${stage!.path}/source.json').writeAsString(jsonEncode({'repo':_repo,'commit':id,'bank_blob':meta.sha,'license_blob':license!.sha,'sha256':info['sha256']}),flush:true);await stage!.rename(dir.path);stage=null;}else{await _verifyBlob(File('${dir.path}/$_bank'),meta);await _verifyBlob(File('${dir.path}/LICENSE.txt'),license!);}if(mounted)Navigator.pop(context,{'path':'${dir.path}/$_bank','sha256':info['sha256']});}catch(e){update((){error='$e';busy=false;});}}
  @override void dispose(){client.close(force:true);final dir=stage;if(dir!=null){unawaited(dir.delete(recursive:true).then<void>((_){}).catchError((Object _){}));}super.dispose();}
  @override Widget build(BuildContext context)=>PopScope(canPop:!busy,child:AlertDialog(title: Text(avsMessage822(context,'gui.14e5764b3b390abf')),content:SizedBox(width:510,height:340,child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[Text(status),if(bank!=null)Text(avsFormat822(context,'format.fe2f8f1a78aa9d67',{'v1': ((bank!.size / 1048576).toStringAsFixed(1)).toString(), 'v2': (commit!.substring(0, 12)).toString()})),if(licenseText!=null)Flexible(child:SingleChildScrollView(child:SelectableText(licenseText!))),if(busy)LinearProgressIndicator(value:progress),if(error!=null)Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error))])),actions:[TextButton(onPressed:busy?null:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.603bc62f3f34e958'))),FilledButton(onPressed:busy||licenseText==null?null:install,child: Text(avsMessage822(context,'gui.7cf9b233e3dd25cb')))]));
}
