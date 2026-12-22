import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/photocraft_clipboard.dart';
import 'package:avs_next/image_canvas.dart';

void main(){
  final src=Uint8List.fromList([255,0,0,255,0,255,0,128,0,0,255,255]);
  test('cut and copy preserve selected alpha, holes, and immutable input',(){
    final result=photoExtractPixels({'pixels':src,'width':3,'height':1,'mask':Uint8List.fromList([255,0,255]),'cut':true})!;
    expect(result['width'],3);expect(result['pixels'],[255,0,0,255,0,0,0,0,0,0,255,255]);
    expect(result['remaining'],[0,0,0,0,0,255,0,128,0,0,0,0]);expect(src[3],255);
    expect(photoExtractPixels({'pixels':src,'width':3,'height':1,'mask':Uint8List(3)}),isNull);
    final half=photoExtractPixels({'pixels':src,'width':3,'height':1,'mask':Uint8List.fromList([0,128,0]),'cut':true})!;
    expect(half['pixels'],[0,255,0,64]);expect((half['remaining'] as Uint8List)[7],64);
  });
  test('paste at document center without scaling',(){
    final out=photoPasteCentered({'pixels':src,'clipWidth':3,'clipHeight':1,'width':5,'height':3});
    expect(out.sublist(24,36),src);expect(out.sublist(0,24),List.filled(24,0));
    expect(()=>photoPasteCentered({'pixels':src,'clipWidth':3,'clipHeight':1,'width':2,'height':3}),throwsArgumentError);
  });
  test('selected move reads original and composites on destination',(){
    final moved=photoMovePixels({'pixels':src,'width':3,'height':1,'mask':Uint8List.fromList([255,255,0]),'dx':1,'dy':0});
    expect(moved,[0,0,0,0,255,0,0,255,0,128,127,255]);
    expect(photoMovePixels({'pixels':src,'width':3,'height':1,'mask':Uint8List(3),'dx':1,'dy':0}),src);
  });
  test('pixel clipboard cleared on project reset',(){final c=RasterControls();addTearDown(c.dispose);c.setPixelClipboard({'pixels':src,'width':3,'height':1});expect(c.pixelClipboard,isNotNull);c.resetProject();expect(c.pixelClipboard,isNull);});
}
