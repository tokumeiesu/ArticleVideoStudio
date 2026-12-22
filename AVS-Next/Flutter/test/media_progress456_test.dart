import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/media_cancel455.dart';
import 'package:avs_next/media_progress456.dart';

void main(){
 test('phase mailbox accepts only complete bounded known records',()async{
   final dir=await Directory.systemTemp.createTemp('avs456-');
   try{final token=MediaCancel455('${dir.path}/cancel');final w=MediaProgressWriter456(token);
    w.report('direct',completed:30,total:100);expect(MediaProgress456.read(token)?.fraction,.3);
    w.report('pcm',total:5);expect(MediaProgress456.read(token)?.phase,'pcm');
    w.report('pcm',completed:10,total:5,force:true);expect(MediaProgress456.read(token)?.percent,99);
    w.report('verify');expect(MediaProgress456.read(token)?.fraction,isNull);
    for(final raw in ['direct:1','direct:100\n','bad:10\n','direct:1\nmore','direct:-2\n']){expect(MediaProgress456.parse(raw),isNull);}
    expect(MediaProgress456.estimate(0,0),isNull);
   }finally{await dir.delete(recursive:true);}
 });
 test('buffered header and JPEG payload cross arbitrary buffer boundaries',()async{
   final dir=await Directory.systemTemp.createTemp('avs456-');
   try{final file=File('${dir.path}/multipart');final bytes=List<int>.generate(200000,(i)=>i%251);
     await file.writeAsBytes([... '--ffmpeg\r\nContent-length: 200000\r\n\r\n'.codeUnits,...bytes,...'\r\n--ffmpeg\r\n'.codeUnits]);
     for(final size in [1,7,64,65536]){final f=file.openSync();try{final r=MultipartReader456(f,bufferBytes:size);expect(r.readLine(),'--ffmpeg');expect(r.readLine(),'Content-length: 200000');expect(r.readLine(),'');expect(r.readExact(bytes.length),bytes);expect(r.readLine(),'');expect(r.readLine(),'--ffmpeg');expect(r.readByte(),-1);expect(()=>r.readExact(1),throwsFormatException);}finally{f.closeSync();}}
   }finally{await dir.delete(recursive:true);}
 });
}
