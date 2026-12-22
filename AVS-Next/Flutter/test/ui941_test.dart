import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/workspace_shortcuts.dart';
import 'package:avs_next/subtitles436.dart';

void main(){
  testWidgets('early route handles Space on focused button, not editor or repeats',(t)async{
    final control=FocusNode(),editor=FocusNode();
    int plays=0,clicks=0;
    KeyEventResult route(KeyEvent e)=>handleWorkspaceTransport941(e,()=>plays++);
    FocusManager.instance.addEarlyKeyEventHandler(route);
    try{
      await t.pumpWidget(MaterialApp(home:Scaffold(body:Column(children:[
        ElevatedButton(focusNode:control,onPressed:()=>clicks++,child:const Text('Action')),
        TextField(focusNode:editor),
      ]))));
      control.requestFocus();await t.pump();
      await t.sendKeyDownEvent(LogicalKeyboardKey.space);
      await t.sendKeyRepeatEvent(LogicalKeyboardKey.space);
      await t.sendKeyUpEvent(LogicalKeyboardKey.space);
      expect(plays,1);expect(clicks,0);
      editor.requestFocus();await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.space);expect(plays,1);
      control.requestFocus();await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.space);expect(plays,2);
    }finally{
      FocusManager.instance.removeEarlyKeyEventHandler(route);
      await t.pumpWidget(const SizedBox());control.dispose();editor.dispose();
    }
  });
  test('caption styles preserve export settings in clip metadata',(){
    final s=SubtitleStyle827.custom('test',Colors.amber,Colors.transparent,2,6,5,true,Colors.blue);
    final restored=SubtitleStyle827.restore(s.name);
    expect(restored.name,s.name);expect(restored.foreground.toARGB32(),Colors.amber.toARGB32());
    expect(restored.background,Colors.transparent);expect(restored.fontFamily,'serif');
    expect(restored.weight,6);expect(restored.stroke,5);expect(restored.outside,isTrue);expect(restored.gradient?.toARGB32(),Colors.blue.toARGB32());
    expect(SubtitleStyle827.restore('c941_0_0_7_0_0_1_0_1'),SubtitleStyle827.white);
  });

  testWidgets('caption export really draws gradient and excludes background',(t)async{
    await t.runAsync(()async{
      final dir=await Directory.systemTemp.createTemp('avs-style-');
      try{
        final path='${dir.path}/caption.png';
        await renderSubtitle437('Aa',path,style827:SubtitleStyle827.custom('sample',Colors.red,Colors.transparent,0,7,3,true,Colors.blue));
        final codec=await ui.instantiateImageCodec(await File(path).readAsBytes());final picture=(await codec.getNextFrame()).image;
        final raw=(await picture.toByteData(format:ui.ImageByteFormat.rawRgba))!;
        expect(raw.getUint8(3),0);
        var red=0,blue=0,black=0;
        for(var i=0;i<raw.lengthInBytes;i+=4){
          final r=raw.getUint8(i),g=raw.getUint8(i+1),b=raw.getUint8(i+2),a=raw.getUint8(i+3);
          if(a>220){if(r>105&&r>b+18)red++;if(b>105&&b>r+18)blue++;if(r<16&&g<16&&b<16)black++;}
        }
        expect(red,greaterThan(0),reason:"red=$red blue=$blue black=$black");expect(blue,greaterThan(0),reason:"red=$red blue=$blue black=$black");expect(black,greaterThan(0));
        picture.dispose();codec.dispose();
      }finally{await dir.delete(recursive:true);}
    });
  });
}
