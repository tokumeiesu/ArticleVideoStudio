import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import '../lib/core.dart';

void main() {
 final libraryPath=Platform.environment['AVS_GPU_TEST_LIBRARY767'];
 test('readback into owned transferable bytes from the real FFI', () async {
  final dir=Directory.systemTemp.createTempSync('avs-gpu767-');
  try {
   // Opaque red PNG, 1x1 input, odd target row width.
   final png=File('${dir.path}/red.png')..writeAsBytesSync(base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4z8DwHwAFAAH/iZk9HQAAAABJRU5ErkJggg=='));
   final request=jsonEncode({'width':65,'height':33,'layers':[{'path':png.path,'transform':{'x':0,'y':0,'scale':1,'rotation':0,'opacity':1}}]});
   final result=renderGpuFrameTransfer767(request,65,33,library:DynamicLibrary.open(libraryPath!));
   final parent=ReceivePort();
   final returned=await Isolate.spawn(_decodeAndSend,(parent.sendPort,result['rgba'] as TransferableTypedData));
   final bytes=await parent.first as Uint8List;parent.close();returned.kill();
   expect(bytes.length,65*33*4);
   final center=(16*65+32)*4;expect(bytes.sublist(center,center+4),[255,0,0,255]);
   expect(()=>renderGpuFrameTransfer767('{}',65,33,library:DynamicLibrary.open(libraryPath)),throwsStateError);
  } finally {dir.deleteSync(recursive:true);}
 },skip:libraryPath==null?'AVS GPU test library unavailable':false);
}
void _decodeAndSend((SendPort,TransferableTypedData) transfer) =>
 transfer.$1.send(transfer.$2.materialize().asUint8List());