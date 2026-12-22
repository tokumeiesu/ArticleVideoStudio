import 'dart:convert';
import 'dart:io';
import 'core.dart';

const digestIntroMaxCharacters913=240;
String literalDigestIntro913(String raw){
  final text=raw.trim();
  if(text.isEmpty||text.runes.length>digestIntroMaxCharacters913||utf8.encode(text).length>960||
    text.runes.any((v)=>v<32||(v>=127&&v<=159))){
    throw const FormatException('導入ナレーションは240文字以内の1行で入力してください');
  }
  return text;
}

class DigestIntroFile913 {
 const DigestIntroFile913(this.folder,this.path);
 final Directory folder;
 final String path;
 Future<void> discard()async{if(await folder.exists())await folder.delete(recursive:true);}
}

Future<DigestIntroFile913> stageDigestIntro913(Directory root,List<int> wav,void Function() check)async{
  check();
  if(wav.length<44||wav.length>16*1024*1024||
    String.fromCharCodes(wav.take(4))!='RIFF'||String.fromCharCodes(wav.skip(8).take(4))!='WAVE'){
    throw const FormatException('読み上げのWAVが不正です');
  }
  await root.create(recursive:true);check();
  final dir=await root.createTemp('digest-intro913-');
  final file=DigestIntroFile913(dir,'${dir.path}/intro.wav');
  try{
    await File(file.path).writeAsBytes(wav,flush:true);
    check();
    return file;
  }catch(_){
    await file.discard();
    rethrow;
  }
}

/// Owns only the privately generated audio. The opaque token is not a path.
class PreparedDigestIntro913 {
 const PreparedDigestIntro913(this.key,this.id,this.cues,this.revision,this.tick,this.narration,
     this.preview,this.file,this.check);
 final String key,id;
 final List<String> cues;
 final int revision,tick;
 final Json narration,preview;
 final DigestIntroFile913 file;
 final void Function() check;
 Json get bundle=>Map.unmodifiable({'key':key,'preview':preview});
}
