import 'package:flutter_test/flutter_test.dart';
import '../lib/environment_whisper.dart';
import '../lib/whisper_language797.dart';
void main(){
 test('default auto; every common choice is an immutable language',(){
  expect(WhisperJob().language,'auto');
  for(final code in whisperLanguages797.keys){expect(WhisperJob(language:code).language,code);}
 });
 test('reject unsupported or malformed commands before loading a model',(){
  for(final invalid in ['', 'JA', 'ja\nen','--translate','en-US','unknown']){
   expect(()=>WhisperJob(language:invalid),throwsFormatException);
  }
 });
}

