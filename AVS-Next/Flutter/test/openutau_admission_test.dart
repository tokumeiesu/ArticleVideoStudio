import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/inference_memory.dart';
import 'package:avs_next/openutau_admission.dart';
void main(){
 final raw=utf8.encode('{"schema":1,"engine":"OpenUtau 0.1.565","files":{"host/a":{"bytes":10},"voicebanks/b":{"bytes":100}}}');
 final hash=sha256.convert(raw).toString();
 test('legacy R141c1 exact estimate',(){expect(estimateOpenUtauMemory(raw,hash,render:true),3072*memoryMiB+200);expect(estimateOpenUtauMemory(raw,hash,render:false),1024*memoryMiB+200);});
 test('manifest identity required',(){expect(()=>estimateOpenUtauMemory(raw,List.filled(64,'0').join(),render:true),throwsFormatException);});
 test('case collision and invalid payload rejected',(){final bytes=utf8.encode('{"schema":1,"engine":"OpenUtau 0.1.565","files":{"voicebanks/a":{"bytes":10},"voicebanks/A":{"bytes":10}}}');expect(()=>estimateOpenUtauMemory(bytes,sha256.convert(bytes).toString(),render:true),throwsFormatException);});
}
