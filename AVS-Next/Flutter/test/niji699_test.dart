import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/niji_embedded696.dart';

void main(){
  test('Preview rejects malformed frame dimensions and byte lengths',(){
    expect(NijiPreviewFrame699(320,240,Uint8List(320*240*4)).rgba.length,307200);
    expect(()=>NijiPreviewFrame699(321,240,Uint8List(321*240*4)),throwsFormatException);
    expect(()=>NijiPreviewFrame699(320,241,Uint8List(320*241*4)),throwsFormatException);
    expect(()=>NijiPreviewFrame699(0,1,Uint8List(0)),throwsFormatException);
    expect(()=>NijiPreviewFrame699(1,1,Uint8List(3)),throwsFormatException);
  });
  test('Stopping an unopened tracker never emits a preview or opens a camera',()async{
    final tracker=NijiEmbedded696((){});final events=<NijiPreviewFrame699?>[];
    final sub=tracker.previewFrames699.listen(events.add);
    tracker.stop();expect(tracker.previewAvailable699,isFalse);expect(tracker.active,isFalse);expect(events,isEmpty);
    tracker.close();await sub.cancel();
  });
}
