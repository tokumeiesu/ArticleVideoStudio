
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:flutter/services.dart';

typedef CaptionInstalledFace944=({String family,String style,String path});
String captionFaceName944(CaptionInstalledFace944 f)=>'${f.family} · ${f.style}';
Future<List<CaptionInstalledFace944>>? _captionFonts944;
Future<List<CaptionInstalledFace944>> installedCaptionFonts944()=>_captionFonts944??=Isolate.run(_scanCaptionFonts944);
int _captionFontSerial944=0;
final _loadedCaptionFonts944=<String,Future<String?>>{};

List<Directory> _captionFontDirs944(){
  final env=Platform.environment,home=env['HOME']??env['USERPROFILE']??'';
  if(Platform.isWindows)return [Directory('${env['WINDIR']??r'C:\Windows'}/Fonts'),
    if(env['LOCALAPPDATA'] case final path?) Directory('$path/Microsoft/Windows/Fonts')];
  if(Platform.isMacOS)return [Directory('/System/Library/Fonts'),Directory('/Library/Fonts'),if(home.isNotEmpty)Directory('$home/Library/Fonts')];
  if(Platform.isLinux||Platform.isAndroid)return [Directory('/usr/share/fonts'),Directory('/usr/local/share/fonts'),
    if(Platform.isAndroid)Directory('/system/fonts'),
    if(home.isNotEmpty)...[Directory('$home/.local/share/fonts'),Directory('$home/.fonts')]];
  return [];
}
List<CaptionInstalledFace944> _scanCaptionFonts944(){
  final faces=<String,CaptionInstalledFace944>{};
  var checked=0;
  for(final root in _captionFontDirs944()){
    try{
      for(final f in root.listSync(recursive:true,followLinks:false)){
        if(f is! File||!RegExp(r'\.(?:ttf|otf|ttc|otc)$',caseSensitive:false).hasMatch(f.path))continue;
        if(++checked>2500)break;
        try{
          final font=f.openSync();
          try{
            var head=font.readSync(12);
            if(head.length!=12)continue;
            if(ByteData.sublistView(head).getUint32(0)==0x74746366){
              final entry=font.readSync(4);if(entry.length!=4)continue;
              final first=ByteData.sublistView(entry).getUint32(0);
              if(first>font.lengthSync()-12)continue;
              font.setPositionSync(first);head=font.readSync(12);
            }
            if(head.length!=12)continue;
            final count=ByteData.sublistView(head).getUint16(4);
            if(count>192)continue;
            final dir=font.readSync(count*16);
            final info=ByteData.sublistView(dir);
            for(var i=0;i+16<=dir.length;i+=16){
              if(info.getUint32(i)!=0x6e616d65)continue;
              final off=info.getUint32(i+8),len=info.getUint32(i+12);
              if(len<6||len>1048576||off+len>font.lengthSync())break;
              font.setPositionSync(off);final table=font.readSync(len);
              final names=captionSfntName944(table);
              if(names!=null){
                final entry=(family:names.$1,style:names.$2,path:f.path);
                faces.putIfAbsent(captionFaceName944(entry),()=>entry);
              }
              break;
            }
          }finally{font.closeSync();}
        }catch(_){}
      }
    }catch(_){}
  }
  return faces.values.toList()..sort((a,b)=>captionFaceName944(a).toLowerCase().compareTo(captionFaceName944(b).toLowerCase()));
}

(String,String)? captionSfntName944(Uint8List table){
  if(table.length<6)return null;
  final bytes=ByteData.sublistView(table),count=bytes.getUint16(2),storage=bytes.getUint16(4),names=<int,(int,String)>{};
  for(var i=0;i<count;i++){
    final at=6+12*i;if(at+12>table.length)break;
    final os=bytes.getUint16(at),lang=bytes.getUint16(at+4),id=bytes.getUint16(at+6);
    if(os!=0&&os!=3||!const [1,2,16,17].contains(id))continue;
    final length=bytes.getUint16(at+8),from=storage+bytes.getUint16(at+10);
    if(length<2||length>240||length.isOdd||from+length>table.length)continue;
    final rank=lang==0x0411?4:lang==0x0409?3:os==0?2:1;
    if((names[id]?.$1??0)>=rank)continue;
    final value=String.fromCharCodes([for(var pos=from;pos<from+length;pos+=2)bytes.getUint16(pos)]).trim();
    if(value.isNotEmpty&&!value.runes.any((r)=>r<32))names[id]=(rank,value);
  }
  final f=names[16]?.$2??names[1]?.$2;
  return f==null?null:(f,names[17]?.$2??names[2]?.$2??'Regular');
}

Future<String?> loadCaptionSystemFont944(String key)=>_loadedCaptionFonts944.putIfAbsent(key,()async{
  final alias='AVSCaptionSystem${_captionFontSerial944++}';
  try{
    final found=(await installedCaptionFonts944()).where((s)=>captionFaceName944(s)==key).firstOrNull;
    if(found==null)return null;
    final file=File(found.path),size=await file.length();
    if(size<=0||size>64*1024*1024)return null;
    final loader=FontLoader(alias)..addFont(file.readAsBytes().then(ByteData.sublistView));
    await loader.load();return alias;
  }catch(_){return null;}
});
