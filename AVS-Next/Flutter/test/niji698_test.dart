import 'dart:io';
import 'dart:ffi';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/niji_camera698.dart';

void main(){
  test('Head neutral: zero reference, wrapped rotation, face values unchanged',(){
    final raw={for(final key in NijiHeadNeutral698.position)key:0.2,for(final key in NijiHeadNeutral698.rotation)key:179.0,'Blendshape:eyeBlinkLeft':.3,'Blendshape:GazeRightX':.7};
    final neutral=NijiHeadNeutral698.capture(raw)!;
    final zero=NijiHeadNeutral698.apply(raw,neutral);
    for(final key in neutral.keys){expect(zero[key],0);}
    expect(zero['Blendshape:eyeBlinkLeft'],.3);
    final next=NijiHeadNeutral698.apply({...raw,'BoneRotYaw:Head':-179.0,'BonePosX:Head':.5},neutral);
    expect(next['BoneRotYaw:Head'],2);expect(next['BonePosX:Head'],closeTo(.3,1e-12));expect(next['Blendshape:GazeRightX'],.7);
    expect(NijiHeadNeutral698.capture({'BonePosX:Head':0}),isNull);
    expect(NijiHeadNeutral698.apply({},neutral),isEmpty);
    expect(NijiHeadNeutral698.apply(raw,{}),raw);
  });
  test('Synchronous camera ABI copies borrowed names and releases SDL on errors',(){
    final temp=Directory.systemTemp.createTempSync('niji698-test-');
    try{
      final fixture=File('../Tests/niji698_fixture.c');
      final so='${temp.path}/fixture.so';
      final result=Process.runSync('cc',['-shared','-fPIC',fixture.absolute.path,'-o',so]);
      expect(result.exitCode,0,reason:'${result.stderr}');
      final native=DynamicLibrary.open(so);
      final mode=native.lookupFunction<Void Function(Int32),void Function(int)>('fixture_mode');
      final refs=native.lookupFunction<Int32 Function(),int Function()>('fixture_refs');
      for(var i=0;i<20;i++){
        mode(0);expect(NijiCamera698.enumerate(so,so).map((c)=>'${c.index}:${c.name}').toList(),['0:Integrated Camera','1:USB Camera']);expect(refs(),0);
        mode(1);expect(NijiCamera698.enumerate(so,so),isEmpty);expect(refs(),0);
        mode(2);expect(()=>NijiCamera698.enumerate(so,so),throwsStateError);expect(refs(),0);
        mode(3);expect(()=>NijiCamera698.enumerate(so,so),throwsFormatException);expect(refs(),0);
      }
    }finally{temp.deleteSync(recursive:true);}
  },skip:!Platform.isLinux?'Linux C compiler fixture only':false);
}
