import 'dart:ffi';
import 'dart:math' as math;
import 'package:ffi/ffi.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/niji_embedded696.dart';
import 'package:avs_next/niji_vmc676.dart';
import 'niji676_test.dart' as vmc;

void main(){
  test('Native frame ABI and same head quaternion convention as VMC',(){
    expect(sizeOf<NtConfig696>(),88);expect(sizeOf<NtFrame696>(),8496);expect(sizeOf<NtBlend696>(),132);
    final p=calloc<NtFrame696>();try{
      p.ref.facePresent=1;p.ref.blendCount=1;
      final name='GazeRightX'.codeUnits;
      for(var i=0;i<name.length;i++)p.ref.blends[0].name[i]=name[i];
      p.ref.blends[0].value=-.5;p.ref.position[0]=1;p.ref.position[1]=2;p.ref.position[2]=3;
      p.ref.quaternion[0]=.5;p.ref.quaternion[3]=math.sqrt(.75);
      final a=NijiEmbeddedFrame696.decode(p.ref),b=NijiVmc676.decode(vmc.bone([1,2,3,.5,0,0,math.sqrt(.75)]));
      expect(a['Blendshape:GazeRightX'],-.5);for(final key in b.keys){expect(a[key],closeTo(b[key]!,1e-5));}
      p.ref.facePresent=0;expect(NijiEmbeddedFrame696.decode(p.ref),isEmpty);
    }finally{calloc.free(p);}
  });
  test('Native frame rejects invalid count, quaternion and unterminated names',(){
    final p=calloc<NtFrame696>();try{
      p.ref.facePresent=1;p.ref.blendCount=65;expect(()=>NijiEmbeddedFrame696.decode(p.ref),throwsFormatException);
      p.ref.blendCount=0;expect(()=>NijiEmbeddedFrame696.decode(p.ref),throwsFormatException);
      p.ref.blendCount=1;p.ref.quaternion[3]=1;
      for(var i=0;i<128;i++)p.ref.blends[0].name[i]=65;
      expect(()=>NijiEmbeddedFrame696.decode(p.ref),throwsFormatException);
    }finally{calloc.free(p);}
  });
}
