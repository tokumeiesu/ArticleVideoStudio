import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import '../lib/live_recording.dart';

List<int> box(String name)=>[0,0,0,8,...name.codeUnits];
void main(){
  test('CFR inverse is exact for rounded PTS',(){
    for(final fps in [24,25,30,50,60]){
      for(var n=0;n<6000;n++)expect(recordVideoSlot(n*1000000~/fps,fps),n);
    }
  });
  test('FFmpeg args choose exact codec, local sockets and no overwrite',(){
    for(final hevc in [true,false]){
      final args=liveRecordArgs(12345,12346,'local.mp4',hevc,768,432,30);
      expect(args,contains(hevc?'libx265':'libaom-av1'));
      expect(args,contains('-n'));
      expect(args,contains('+hybrid_fragmented+frag_keyframe'));
      expect(args.where((a)=>a.startsWith('tcp://')).toList(),['tcp://127.0.0.1:12345','tcp://127.0.0.1:12346']);
    }
  });
  test('structural finalization check rejects fragments and truncated boxes',()async{
    final dir=await Directory.systemTemp.createTemp('avs-recording-test');
    try{
      final f=File('${dir.path}/test.mp4');
      await f.writeAsBytes([...box('ftyp'),...box('mdat'),...box('moov')]);
      await verifyFinalHybrid(f);
      await f.writeAsBytes([...box('ftyp'),...box('moof'),...box('mdat'),...box('moov')]);
      await expectLater(verifyFinalHybrid(f),throwsStateError);
      await f.writeAsBytes(Uint8List.fromList([...box('ftyp'),0,0,0,16,109,100,97,116]));
      await expectLater(verifyFinalHybrid(f),throwsStateError);
    }finally{await dir.delete(recursive:true);}
  });
}
