import 'dart:async';
import 'dart:typed_data';
import 'package:avs_next/speech_check_widget757.dart';
import 'package:avs_next/speech_production.dart';
import 'package:avs_next/speech_sample757.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List wav({bool silent=false,bool metadata=false}){
  final bytes=Uint8List(metadata?58:46);
  final d=ByteData.sublistView(bytes);
  void tag(int at,String v)=>bytes.setRange(at,at+4,v.codeUnits);
  void u16(int at,int v)=>d.setUint16(at,v,Endian.little);
  void u32(int at,int v)=>d.setUint32(at,v,Endian.little);
  tag(0,'RIFF');u32(4,bytes.length-8);tag(8,'WAVE');tag(12,'fmt ');
  u32(16,16);u16(20,1);u16(22,1);u32(24,24000);u32(28,48000);u16(32,2);u16(34,16);
  final at=metadata?48:36;
  if(metadata){tag(36,'JUNK');u32(40,3);}
  tag(at,'data');u32(at+4,2);u16(at+8,silent?0:550);
  return bytes;
}

class FakeDiagnostics implements SpeechDiagnosticsClient757{
  FakeDiagnostics(this.render);
  final Future<Uint8List> Function(SpeechVoice) render;
  int cancellations=0;
  @override Future<List<SpeechVoice>> voices(String provider,Uri uri)async=>[SpeechVoice(provider,42,'検証用')];
  @override Future<Uint8List> synthesize(Uri uri,SpeechVoice voice,String text,double speed,double volume){
    expect(uri.host,'127.0.0.1');
    expect((text.isNotEmpty,speed,volume),(true,1.0,1.0));
    return render(voice);
  }
  @override void cancel(){cancellations++;}
  @override Future<void> close()async{}
}

void main(){
  test('normalises padded metadata; rejects silent/truncated and duplicate input',(){
    final s=checkedSpeechSample757(wav(metadata:true),'VOICEVOX');
    expect((s.rate,s.channels,s.frames,s.bytes.length),(24000,1,1,46));
    expect(()=>checkedSpeechSample757(wav(silent:true),'VOICEVOX'),throwsFormatException);
    expect(()=>checkedSpeechSample757(wav(metadata:true).sublist(0,57),'VOICEVOX'),throwsFormatException);
    final dup=wav(metadata:true)..setRange(36,40,'data'.codeUnits);
    expect(()=>checkedSpeechSample757(dup,'VOICEVOX'),throwsFormatException);
  });
  test('all provider choices use same local check; catalogue never proves rendering',()async{
    final captured=<String>[];
    final p=SpeechProduction(createDiagnosticsClient:()=>FakeDiagnostics((v)async{captured.add(v.provider);return wav();}));
    addTearDown(p.dispose);
    for(final name in speechProviders){
      expect(p.canCheckAudio757(name),isFalse);
      await p.probe(name);
      expect(p.checkedAudio757(name),isNull);
      expect(p.status(name),contains('合成未確認'));
      await p.checkAudio757(name);
      expect(p.audioCheckStatus757(name),'音声生成を確認済み');
      expect(p.checkedAudio757(name)?.channels,1);
    }
    expect(captured,speechProviders);
    expect(p.turns,isEmpty);
  });
  test('cancel does not publish even if the adapter races and returns bytes',()async{
    final wave=Completer<Uint8List>();
    final adapter=FakeDiagnostics((_)=>wave.future);
    final p=SpeechProduction(createDiagnosticsClient:()=>adapter);
    addTearDown(p.dispose);
    await p.probe('VOICEVOX');
    final check=p.checkAudio757('VOICEVOX');
    p.cancelAudioCheck757('VOICEVOX');wave.complete(wav());await check;
    expect(adapter.cancellations,1);
    expect(p.checkedAudio757('VOICEVOX'),isNull);
    expect(p.audioCheckStatus757('VOICEVOX'),'試し生成を中止');
  });
  testWidgets('common GUI reveals audition only after the adapter returns a wave',(tester)async{
    var out=wav(silent:true);
    final p=SpeechProduction(createDiagnosticsClient:()=>FakeDiagnostics((_)async=>out));
    addTearDown(p.dispose);
    await p.probe('AivisSpeech');
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:SpeechSampleCheck757(production:p,provider:'AivisSpeech',enabled:true))));
    expect(find.text('合成未確認'),findsOneWidget);
    await tester.tap(find.text('試し生成'));await tester.pumpAndSettle();
    expect(find.text('合成エラー詳細'),findsOneWidget);
    expect(find.text('生成音声を試聴'),findsNothing);
    out=wav();
    await tester.tap(find.text('試し生成'));await tester.pumpAndSettle();
    expect(find.text('音声生成を確認済み'),findsOneWidget);
    expect(find.text('生成音声を試聴'),findsOneWidget);
  });
}

