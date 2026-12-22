import 'dart:io';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';

/// License notices ship with AVS; the signed release never packages font files.
/// Independent of project data, fixed source revisions, checked on every open.
class JizuraFonts840 {
 static const faces = <String,({String url,int bytes,String sha})>{
  'sans': (
   url:'https://raw.githubusercontent.com/google/fonts/66a36c8c94b1a5d992ee4e7f392fccfe4945767c/ofl/notosansjp/NotoSansJP%5Bwght%5D.ttf',
   bytes:9589900,sha:'c2f3b4d463500a2ddcd3849cded1fceeb9fd6d1c32e6cbecd568453ba50fc68f'),
  'serif': (
   url:'https://raw.githubusercontent.com/google/fonts/8b0a1d0f5983c89bc2b93f1b5fb55f9e252744b5/ofl/notoserifjp/NotoSerifJP%5Bwght%5D.ttf',
   bytes:13574352,sha:'2fd527ba12b6a44ec30d796d633360da0aeba6c5d4af1304ce12bb4dc15a7dfc'),
 };
 static String cacheName(String id)=>'$id-${faces[id]!.sha}.ttf';
 static Future<Uint8List> read(String id,Directory cache)async{
  final spec=faces[id];if(spec==null)throw ArgumentError('Unknown JIZURA font');
  await cache.create(recursive:true);
  final dest=File('${cache.path}/${cacheName(id)}');
  Future<Uint8List?> valid(File file)async{
   if(!await file.exists()||await file.length()!=spec.bytes)return null;
   final bytes=await file.readAsBytes();
   return bytes.length==spec.bytes&&sha256.convert(bytes).toString()==spec.sha?bytes:null;
  }
  final there=await valid(dest);if(there!=null)return there;
  final stage=await cache.createTemp('font840-');
  final partial=File('${stage.path}/download.ttf');
  final client=HttpClient()..connectionTimeout=const Duration(seconds:12);
  try{
   final request=await client.getUrl(Uri.parse(spec.url)).timeout(const Duration(seconds:15));
   request.followRedirects=false;
   final response=await request.close().timeout(const Duration(seconds:15));
   if(response.statusCode!=200||response.contentLength>spec.bytes)throw StateError('JIZURA public font download');
   final sink=partial.openWrite();
   var count=0;
   try{
    await for(final chunk in response.timeout(const Duration(seconds:15))){
     count+=chunk.length;
     if(count>spec.bytes)throw StateError('JIZURA font size');
     sink.add(chunk);
     await sink.flush();
    }
   }finally{await sink.close();}
   final bytes=await valid(partial);
   if(bytes==null)throw StateError('JIZURA font hash mismatch');
   // Another editor session may have populated the identical cache meantime.
   final already=await valid(dest);if(already!=null)return already;
   if(await dest.exists())await dest.delete();
   await partial.rename(dest.path);
   return bytes;
  }finally{
   client.close(force:true);
   if(await partial.exists())await partial.delete();
   try{await stage.delete();}catch(_){}
  }
 }
}

