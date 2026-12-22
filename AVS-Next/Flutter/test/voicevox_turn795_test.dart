import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import '../lib/voice_score295.dart';
import '../lib/voicevox_turn795.dart';

void main() {
  final a = List.filled(330,'あ').join();
  final b = List.filled(90,'い').join();
  test('Japanese long turn, preferred break and UTF-8 budget', () {
    final segments = voicevoxTurnSegments795('$a。$b');
    expect(segments, ['$a。', b]);
    expect(segments.every((s)=>utf8.encode(s).length<=1024), isTrue);
  });
  test('ASCII limit and supplementary Unicode remain intact', () {
    final text = List.filled(600,'𠮷').join();
    final segments = voicevoxTurnSegments795(text);
    expect(segments.map((s)=>s.runes.length), [256,256,88]);
    expect(segments.join(),text);
    expect(voicevoxTurnSegments795(List.filled(450,'a').join()).map((s)=>s.length),[400,50]);
    expect(voicevoxTurnSegments795(' 一\r\n\t二 '), ['一 二']);
    expect(()=>voicevoxTurnSegments795('一\u0000二'),throwsFormatException);
  });
  test('PCM joins exact in order including muted PCM', () async {
    final result = await synthesizeVoicevoxTurn795('$a。$b',(s) async {
      return voiceScoreWave(Uint8List.fromList(s==b?[0,0,0,0]:[1,2]));
    },(){});
    expect(result,voiceScoreWave(Uint8List.fromList([1,2,0,0,0,0])));
  });
  test('one short turn returns original WAV without rewriting', () async {
    final wav = voiceScoreWave(Uint8List.fromList([1,2]));
    expect(identical(await synthesizeVoicevoxTurn795('短い文',(s) async=>wav,(){}),wav),isTrue);
  });
  test('talk has no 30-second singing header limit', () async {
    final part=voiceScoreWave(Uint8List(800000));
    final wave=await synthesizeVoicevoxTurn795('$a。$b',(_) async=>part,(){});
    expect(wave.length,1600044);
    expect(ByteData.sublistView(wave).getUint32(40,Endian.little),1600000);
  });
  test('wrong rate aborts before another native call', () async {
    final bad = voiceScoreWave(Uint8List(2));
    ByteData.sublistView(bad).setUint32(24,48000,Endian.little);
    var calls=0;
    await expectLater(synthesizeVoicevoxTurn795('$a。$b',(s) async {calls++;return bad;},(){}),throwsFormatException);
    expect(calls,1);
  });
  test('cancellation during chunk stops remaining work', () async {
    var calls=0;
    await expectLater(synthesizeVoicevoxTurn795('$a。$b',(s) async {
      calls++;return voiceScoreWave(Uint8List(2));
    },(){if(calls!=0)throw StateError('cancel');}),throwsStateError);
    expect(calls,1);
  });
}


