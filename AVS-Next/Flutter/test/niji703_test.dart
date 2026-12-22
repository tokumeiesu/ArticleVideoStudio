import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/niji_mobile703.dart';

void main(){
  test('mobile frame rejects malformed numeric signals',(){
    expect(NijiMobile703.signals({'Blendshape:jawOpen':0.5,'BoneRotYaw:Head':20}),{'Blendshape:jawOpen':0.5,'BoneRotYaw:Head':20.0});
    expect(NijiMobile703.signals({}),isEmpty);
    expect(()=>NijiMobile703.signals({'Blendshape:jawOpen':double.nan}),throwsFormatException);
    expect(()=>NijiMobile703.signals({'unrelated':1}),throwsFormatException);
  });
  test('mobile RGBA frame bounds',(){
    final bytes=Uint8List(16);expect(NijiMobile703.preview({'width':2,'height':2,'rgba':bytes}),(2,2,bytes));
    expect(()=>NijiMobile703.preview({'width':321,'height':1,'rgba':Uint8List(1284)}),throwsFormatException);
    expect(()=>NijiMobile703.preview({'width':2,'height':2,'rgba':Uint8List(12)}),throwsFormatException);
  });
}
