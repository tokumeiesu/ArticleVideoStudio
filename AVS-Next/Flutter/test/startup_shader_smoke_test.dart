import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import '../lib/photo_tone_programs.dart';

Future<ui.Image> solid(ui.Color color) async {
  final recorder=ui.PictureRecorder();
  ui.Canvas(recorder).drawColor(color,ui.BlendMode.src);
  final picture=recorder.endRecording();
  try{return await picture.toImage(1,1);}finally{picture.dispose();}
}

void main(){
  test('PhotoCraft mode routing rejects unsupported modes',(){
    expect(List.generate(19,(i)=>PhotoTonePrograms.indexForMode(i+1)),
      [0,0,0,1,1,2,2,2,2,2,3,3,3,4,4,4,5,6,7]);
    expect(()=>PhotoTonePrograms.indexForMode(0),throwsArgumentError);
    expect(()=>PhotoTonePrograms.indexForMode(20),throwsArgumentError);
  });
  testWidgets('all PhotoCraft shader stages load and render on the Flutter test backend',(tester)async{
    await tester.runAsync(()async{
      final programs=await photoToneProgram();
      final image=await solid(const ui.Color(0xff4080c0));
      final atlas=await solid(const ui.Color(0xff646464));
      final mask=await solid(const ui.Color(0xffffffff));
      try{
        for(var mode=1;mode<=19;mode++){
          final shader=programs.fragmentShader(mode);
          try{
            // 19 float slots and three samplers: the ABI is identical in every shard.
            final values=List<double>.filled(19,0);
            values[0]=1;values[1]=1;values[2]=mode.toDouble();values[7]=1;
            values[8]=1;values[11]=1;values[12]=1;
            void tone(double a,double b,[double c=0,double d=0]){
              values[3]=a;values[4]=b;values[5]=c;values[6]=d;
            }
            var expected=<int>[64,128,192];
            switch(mode){
              case 3: expected=[191,127,63]; break;
              case 4: case 11:
                tone(0,255,0,255);
                for(var i=13;i<19;i+=2){values[i]=16711680;values[i+1]=255100;}
                break;
              case 5: case 12:
                tone(1/3,1/3,2/3,2/3);
                for(var i=13;i<19;i+=2){values[i]=21845;values[i+1]=43690;}
                break;
              case 6: tone(0,20200);break;
              case 7: tone(0,1000100);break;
              case 8: tone(6579300,6579300);expected=[64,64,64];break;
              case 9: tone(256,0);break;
              case 10: tone(128,0);expected=[0,0,0];break;
              case 13: expected=[100,100,100];break;
              case 15: tone(0x646464,0x646464);expected=[100,100,100];break;
              case 16:
                for(var i=0;i<3;i++){
                  values[13+i*2]=(200+(i==0?100:0)+(200+(i==1?100:0))*401).toDouble();
                  values[14+i*2]=(200+(i==2?100:0)+200*401).toDouble();
                }break;
              case 17: tone(0,0);break;
              case 18: tone(0,0);break;
              case 19: tone(2,1);expected=[100,100,100];break;
            }
            for(var i=0;i<values.length;i++){shader.setFloat(i,values[i]);}
            shader.setImageSampler(0,image);shader.setImageSampler(1,mask);shader.setImageSampler(2,atlas);
            for(final masked in [false,true]){
              shader.setFloat(9,masked?1:0);shader.setFloat(10,masked?1:0);
              final recorder=ui.PictureRecorder();
              ui.Canvas(recorder).drawRect(const ui.Rect.fromLTWH(0,0,1,1),ui.Paint()..shader=shader);
              final picture=recorder.endRecording();final ui.Image out;
              try{out=await picture.toImage(1,1);}finally{picture.dispose();}
              try{
                final bytes=(await out.toByteData(format:ui.ImageByteFormat.rawStraightRgba))!;
                for(var i=0;i<3;i++){expect(bytes.getUint8(i),closeTo(expected[i],3),reason:'mode $mode channel $i mask $masked');}
                expect(bytes.getUint8(3),255,reason:'mode $mode alpha');
              }finally{out.dispose();}
            }
          }finally{shader.dispose();}
        }
      }finally{image.dispose();atlas.dispose();mask.dispose();}
    });
  });
}
