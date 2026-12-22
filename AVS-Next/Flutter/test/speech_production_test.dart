import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/speech_production.dart';

void main(){
 test('local endpoint only; provider style IDs are namespaced',(){
   expect(speechEndpoint('http://127.0.0.1:50021').path,'/');
   for(final raw in ['https://127.0.0.1:50021','http://localhost:50021','http://example.com:50021','http://127.0.0.1:50021/api','http://a@127.0.0.1:50021','http://127.0.0.1:50021/?x=1']){
     expect(()=>speechEndpoint(raw),throwsFormatException);
   }
   final rows=[{'name':'テスト','styles':[{'name':'ノーマル','id':2}]}];
   expect(parseSpeechVoices('VOICEVOX',rows).single.key,isNot(parseSpeechVoices('AivisSpeech',rows).single.key));
   expect(()=>parseSpeechVoices('VOICEVOX',[...rows,...rows]),throwsFormatException);
 });
 test('external speech cannot contact a loopback server',()async{
   final server=await HttpServer.bind(InternetAddress.loopbackIPv4,0);int calls=0;
   final loop=server.listen((r)async{calls++;await r.response.close();});final client=LocalSpeechClient();
   try{await expectLater(client.voices('VOICEVOX',speechEndpoint('http://127.0.0.1:${server.port}')),throwsUnsupportedError);await expectLater(client.voices('AivisSpeech',speechEndpoint('http://127.0.0.1:${server.port}')),throwsUnsupportedError);expect(calls,0);}
   finally{await client.close();await server.close(force:true);await loop.cancel();}
 });
 test('draft cannot remove referenced speaker; stable turn IDs across editing',(){
   final p=SpeechProduction();p.setCount(6);p.addTurn(5);final id=p.turns.single.id;p.editTurn(0,'テスト');expect(p.turns.single.id,id);expect(()=>p.setCount(1),throwsStateError);expect(p.ready,false);p.resetDraft();expect(p.turns,isEmpty);expect(p.cast.length,1);p.dispose();
 });
}
