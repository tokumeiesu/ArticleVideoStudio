import 'dart:io';

import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/installed_caption_fonts944.dart';
import 'package:avs_next/photo_stroke_reuse944.dart';
import 'package:avs_next/subtitles436.dart';

void main(){
 test('native paint reuses only the exact stroke and sample count',(){
   final memo=PhotoStrokeReuse944(),s=Object(),other=Object();
   memo.begin(s,4);expect(memo.pending(s,4),isTrue);expect(memo.pending(s,5),isFalse);
   memo.publish(s,4);memo.complete(s);
   expect(memo.ready(s,4),isTrue);expect(memo.ready(s,5),isFalse);expect(memo.ready(other,4),isFalse);
   memo.reset();expect(memo.ready(s,4),isFalse);
 });
 test('preview and commit reuse one source and selection readback per stroke',()async{
   final memo=PhotoStrokeReadback944<int>(),first=Object();var reads=0;
   Future<int> load()async=>++reads;
   final a=memo.get(first,load),b=memo.get(first,load);
   expect(identical(a,b),isTrue);expect(await a,1);expect(await b,1);
   expect(await memo.get(Object(),load),2);
   memo.clear();expect(await memo.get(first,load),3);
 });
 test('SFNT catalog uses real font family and face names',(){
   final raw=Uint8List(28),b=ByteData.sublistView(raw);
   b.setUint16(2,1);b.setUint16(4,18);
   b.setUint16(6,3);b.setUint16(10,0x409);b.setUint16(12,16);b.setUint16(14,10);
   for(final (i,c) in 'Arial'.codeUnits.indexed){b.setUint16(18+i*2,c);}
   expect(captionSfntName944(raw),('Arial','Regular'));
   expect(captionSfntName944(Uint8List(5)),isNull);
 });
 test('system installed face and angle persist independently of bundled style',(){
   final s=SubtitleStyle827.extended942('face',Colors.white,Colors.transparent,0,5,0,true,Colors.red,
      size:50,align:0,anchor:2,margin:70,spacing:120,strokeColor:Colors.black,
      systemFace944:'Arial · Bold',gradientAngle944:25);
   final copy=SubtitleStyle827.restore(s.name);
   expect(copy.name,s.name);expect(copy.systemFace944,'Arial · Bold');expect(copy.gradientAngle944,25);
 });

 testWidgets('Windows installed faces really render different caption pixels',(t)async{
   await t.runAsync(()async{
     final installed=await installedCaptionFonts944();
     CaptionInstalledFace944 face(String name)=>installed.firstWhere((x)=>x.family.toLowerCase()==name&&
       (x.style.toLowerCase().contains('regular')||x.style.toLowerCase().contains('normal')),orElse:()=>installed.firstWhere((x)=>x.family.toLowerCase()==name));
     final chosen=[face('arial'),face('courier new')];
     final folder=await Directory.systemTemp.createTemp('avs-installed-face944-');
     try{
       final outputs=<List<int>>[];
       for(final (i,font) in chosen.indexed){
         final family=captionFaceName944(font);expect(await loadCaptionSystemFont944(family),isNotNull);
         final recipe=SubtitleStyle827.extended942(family,Colors.white,Colors.transparent,0,5,0,true,null,
           size:52,align:1,anchor:1,margin:24,spacing:120,strokeColor:Colors.black,systemFace944:family);
         final path='${folder.path}/font-$i.png';
         await renderSubtitle437('Www iii 123',path,style827:recipe);outputs.add(await File(path).readAsBytes());
       }
       expect(outputs[0],isNot(orderedEquals(outputs[1])));
     }finally{await folder.delete(recursive:true);}
   });
 },skip:!Platform.isWindows||Platform.environment['AVS_TEST_SYSTEM_FONTS944']!='1');
}
