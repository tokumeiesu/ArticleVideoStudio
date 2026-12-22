import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import '../lib/core.dart';
import '../lib/digest_caption_publish912.dart';
import '../lib/digest_heading_publish916.dart';
import '../lib/subtitles436.dart';

List<Json> titles916()=>[{'cue_id':'C','title':'最初の章 ことばの配置'},{'cue_id':'A','title':'次の章 字幕の同期'},{'cue_id':'B','title':'最後の章 編集の確認'}];

Future<(int,int)> alphaRows916(File file) async{
 final c=await ui.instantiateImageCodec(await file.readAsBytes());
 try{
  final img=(await c.getNextFrame()).image;
  try{
   expect((img.width,img.height),(1280,720));
   final rgba=(await img.toByteData(format:ui.ImageByteFormat.rawRgba))!;
   var lo=720,hi=-1;
   for(var y=0;y<720;y++){
     for(var x=0;x<1280;x++){
       if(rgba.getUint8((y*1280+x)*4+3)>0){if(y<lo)lo=y;hi=y;break;}
     }
   }
   return (lo,hi);
  }finally{img.dispose();}
 }finally{c.dispose();}
}
void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 test('top heading raster and both existing subtitle zones are disjoint with real PNG bytes',()async{
  final temp=await Directory.systemTemp.createTemp('digest-heads916-');
  addTearDown(()=>temp.delete(recursive:true));
  var applied=false;
  await publishDigestHeadings916(temp,titles916(),SubtitleStyle827.amber,check:(){},commit:(rows)async{
    expect(rows.map((r)=>r['cue_id']),['C','A','B']);
    expect(rows.every((r)=>r['style']=='amber'),true);
    final fixture=Platform.environment['AVS_916_HEADING_FIXTURES'];
    final out=fixture==null?null:await Directory(fixture).create(recursive:true);
    for(var i=0;i<rows.length;i++){
      final png=File(rows[i]['path'] as String),bounds=await alphaRows916(png);
      expect(bounds.$1,inInclusiveRange(45,70));
      expect(bounds.$2,lessThan(180));
      if(out!=null)await png.copy('${out.path}/heading-${i+1}.png');
    }
    applied=true;
  });
  expect(applied,true);
  for(final style in [SubtitleStyle827.white,SubtitleStyle827.paper]){
    final caption=File('${temp.path}/${style.name}.png');
    await renderSubtitle437('予定している説明を字幕にしています。映像を見ながら流れを確認しましょう。',caption.path,style827:style);
    expect((await alphaRows916(caption)).$1,greaterThan(180));
  }
 });
 test('nested caption and heading staging leaves no assets after atomic native rejection',()async{
   final temp=await Directory.systemTemp.createTemp('digest-head-clear916-');
   addTearDown(()=>temp.delete(recursive:true));
   await expectLater(publishDigestCaptionPaths912(temp,['音声字幕'],check:(){},
     paint:(text,path)=>renderSubtitle437(text,path),
     commit:(_)=>publishDigestHeadings916(temp,titles916(),SubtitleStyle827.paper,check:(){},
       commit:(_)=>throw StateError('atomic fixture failure'))),throwsStateError);
   expect(await temp.list().toList(),isEmpty);
 });
}
