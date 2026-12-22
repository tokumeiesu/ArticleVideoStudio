
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/caption_appearance945.dart';
import 'package:avs_next/subtitles436.dart';

void main(){
  test('nested range styling round trips and never removes an unmatched close mark',(){
    final text='a<b>b<i>c</i></b><s>d</s></u>';
    final runs=captionSpans945(text,const TextStyle());
    expect(runs[2].text,'c');expect(runs[2].style!.fontWeight,FontWeight.bold);
    expect(runs[2].style!.fontStyle,FontStyle.italic);expect(captionPlain945(text),'abcd</u>');
    final a=captionFormatSelection945(const TextEditingValue(text:'Hello World',selection:TextSelection(baseOffset:6,extentOffset:11)),'b');
    expect(a.text,'Hello <b>World</b>');expect(captionFormatSelection945(a,'b').text,'Hello World');
  });
  test('all graphic settings and previous system face survive recipe reload',(){
    const fx=CaptionAppearance945(secondStroke:4,edgeMode:1,shadowBlur:6,shadowDistance:24,
      backgroundPadding:12,backgroundRadius:21,positionX:80,positionY:-35,
      scale:150,rotation:24,opacity:75,gradientOffset:-20,tracking:11,fill:false);
    final a=SubtitleStyle827.extended942('look',Colors.blue,Colors.transparent,1,4,3,false,Colors.red,
      size:60,align:0,anchor:0,margin:45,spacing:130,strokeColor:Colors.purple,
      systemFace944:'Arial · Bold',gradientAngle944:45,appearance945:fx);
    final saved=SubtitleStyle827.restore(a.name);
    expect(saved.name,a.name);expect(saved.systemFace944,'Arial · Bold');expect(saved.appearance945?.encode(),fx.encode());
    expect(SubtitleStyle827.restore('c945~no~oops'),SubtitleStyle827.white);
  });
  testWidgets('preview renderer applies rich text, alpha, transformed position and colored shadow', (t)async{
    await t.runAsync(()async{
      SubtitleStyle827 style(CaptionAppearance945 fx)=>SubtitleStyle827.extended942('test',Colors.white,Colors.transparent,0,4,0,true,
        null,size:60,align:1,anchor:1,margin:0,spacing:120,strokeColor:Colors.black,appearance945:fx);
      Future<({int green,double center,Uint8List bytes})> measure(String text,CaptionAppearance945 fx)async{
        final bytes=await rasterCaption945(text,style827:style(fx),compact:true),codec=await ui.instantiateImageCodec(bytes);
        final im=(await codec.getNextFrame()).image,data=(await im.toByteData(format:ui.ImageByteFormat.rawRgba))!;
        var n=0,x=0,green=0;
        for(var i=0;i<data.lengthInBytes;i+=4){
          if(data.getUint8(i+3)>80){
            n++;x+=(i~/4)%320;
            if(data.getUint8(i+1)>data.getUint8(i)+40&&data.getUint8(i+1)>data.getUint8(i+2)+40)green++;
          }
        }
        im.dispose();codec.dispose();expect(n,greaterThan(0));
        return (green:green,center:x/n,bytes:bytes);
      }
      final plain=await measure('abcd',const CaptionAppearance945());
      final rich=await measure('a<b>b</b><u>cd</u>',const CaptionAppearance945());
      expect(rich.bytes,isNot(orderedEquals(plain.bytes)));
      final moved=await measure('a<b>b</b><u>cd</u>',const CaptionAppearance945(positionX:160,
         shadowColor:Colors.green,shadowDistance:32,shadowAngle:90));
      expect(moved.center,greaterThan(rich.center+30));expect(moved.green,greaterThan(0));
    });
  });
}
