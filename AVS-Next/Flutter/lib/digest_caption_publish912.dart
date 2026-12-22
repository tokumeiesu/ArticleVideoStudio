import 'dart:async';
import 'dart:convert';
import 'dart:io';

typedef PaintDigestCaption912 = Future<void> Function(String text,String path);

bool sameDigestReceipt912(Object? a,Object? b){
  if(a is Map&&b is Map){
    return a.length==b.length&&a.keys.every((k)=>b.containsKey(k)&&sameDigestReceipt912(a[k],b[k]));
  }
  if(a is List&&b is List){
    if(a.length!=b.length)return false;
    for(var i=0;i<a.length;i++){
      if(!sameDigestReceipt912(a[i],b[i]))return false;
    }
    return true;
  }
  return a==b;
}

/// Renders display text, never commands. Only the single typed commit can
/// edit the timeline. Keep generated artwork only if that commit succeeds.
Future<void> publishDigestCaptionPaths912(Directory root,List<String> texts,
  {required void Function() check,required PaintDigestCaption912 paint,
   required FutureOr<void> Function(List<String>) commit})async{
  if(texts.isEmpty||texts.length>3||texts.any((text)=>text.trim().isEmpty||text.runes.length>512||utf8.encode(text).length>2048||text.contains('\u0000'))){
    throw const FormatException('ダイジェストのテロップ原文が不正です');
  }
  final captured=List<String>.unmodifiable(texts);
  check();
  await root.create(recursive:true);
  check();
  final dir=await root.createTemp('digest-transcript912-');
  var committed=false;
  try{
    final paths=<String>[];
    for(var i=0;i<captured.length;i++){
      check();
      final path='${dir.path}/caption-$i.png';
      await paint(captured[i],path);
      final stat=await File(path).stat();
      if(stat.type!=FileSystemEntityType.file||stat.size<=8){
        throw StateError('テロップ画像を作成できませんでした');
      }
      paths.add(path);
    }
    check();
    await commit(List<String>.unmodifiable(paths));
    committed=true;
  }finally{
    if(!committed&&await dir.exists())await dir.delete(recursive:true);
  }
}