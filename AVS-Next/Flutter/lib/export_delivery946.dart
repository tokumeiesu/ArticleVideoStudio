
import 'dart:io';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';

const _saveExport946=MethodChannel('avs.export.documents946');
const mimeByExtension946={
  'mp4':'video/mp4','avi':'video/x-msvideo','srt':'application/x-subrip','vtt':'text/vtt','txt':'text/plain',
};

String publishedMovie946(String destination,{required bool mp4})=>mp4?destination:'$destination/movie.avi';

Future<List<String>> publishedExportFiles946(String destination,{
  required bool movie,required bool mp4,File? sidecar,Directory? digestRoot,
})async{
  if(!movie)return const [];
  final main=digestRoot==null?File(publishedMovie946(destination,mp4:mp4)):
    File('${digestRoot.path}/Bundle/${mp4?'digest.mp4':'movie.avi'}');
  final files=[main,if(sidecar!=null)sidecar];
  if(digestRoot!=null){
    files.add(File('${main.parent.path}/${mp4?'digest':'movie'}.srt'));
    files.add(File('${main.parent.path}/chapters.txt'));
  }
  final ready=<String>{};
  for(final file in files)if(await file.exists()&&await file.length()>0)ready.add(file.path);
  return ready.toList(growable:false);
}

Future<bool> savePublishedExport946(String path)async{
  final f=File(path),name=f.uri.pathSegments.last;
  final ext=name.split('.').last.toLowerCase(),mime=mimeByExtension946[ext];
  if(mime==null||!await f.exists()||await f.length()<=0)throw StateError('書き出し済みファイルが見つかりません');
  if(Platform.isAndroid||Platform.isIOS){
    return await _saveExport946.invokeMethod<bool>('save',{'path':f.path,'mime':mime})??false;
  }
  final dest=await getSaveLocation(suggestedName:name,acceptedTypeGroups:[
    XTypeGroup(label:ext.toUpperCase(),extensions:[ext],uniformTypeIdentifiers:const ['public.data']),
  ]);
  if(dest==null)return false;
  final to=File(dest.path);
  if(!to.path.toLowerCase().endsWith('.$ext'))throw FormatException('保存名は .$ext で終えてください');
  if(await to.exists())throw StateError('既存ファイルは上書きしません。別の名前を選んでください。');
  return copyExportExclusive946(f,to);
}

Future<bool> copyExportExclusive946(File from,File to)async{
  await to.create(exclusive:true);
  try{
    final expected=await from.length();
    final sink=to.openWrite();
    try{await sink.addStream(from.openRead());await sink.flush();}
    finally{await sink.close();}
    if(expected<=0||await to.length()!=expected)throw const FileSystemException('Incomplete export copy');
    return true;
  }catch(_){
    try{await to.delete();}on FileSystemException{/* Failed file remains visible to the user. */}
    rethrow;
  }
}
