import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import '../lib/daw_runtime.dart';
import '../lib/voice_score295.dart';

void main(){
 test('vocal worker accepts PCM/path only even from a caller with a pending Future',()async{
  final dir=await Directory.systemTemp.createTemp('avs-vocal594-');
  final pending=Completer<void>();
  try{
   final wav=voiceScoreWave(Uint8List.fromList([1,0,2,0,3,0,4,0]));
   final path='${dir.path}/render.wav';
   final output=await (()async{final result=await finishVocalAudio594(wav,.1,path);expect(pending.isCompleted,isFalse);return result;})();
   final bytes=await File(path).readAsBytes();
   expect(ByteData.sublistView(bytes).getUint16(22,Endian.little),2);
   expect(bytes.sublist(44,52),[1,0,1,0,2,0,2,0]);
   expect(output['peaks'],isNotEmpty);
   expect(output['pitch588'],isNotEmpty);
  }finally{pending.complete();await dir.delete(recursive:true);}
 });
}
