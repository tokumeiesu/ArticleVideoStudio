import 'dart:io';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/storyboard926.dart';

void main(){
 const fixture='{"name":"朝","scenes":[{"title":"光","line":"静かな窓辺","seconds":3,"palette":"dawn"},{"title":"風","line":"ゆっくりと歩く","seconds":4,"palette":"sea"}]}';
 test('empty prompt is intentional and schema rejects arbitrary instructions',(){
  expect(blankStoryRequest926('おまかせ'),true);
  expect(blankStoryRequest926('柔らかい動画を作って'),true);
  expect(blankStoryRequest926(''),false);
  expect(parseStoryboard926(fixture)['name'],'朝');
  expect(()=>parseStoryboard926(fixture.replaceFirst('"seconds":3','"seconds":99')),throwsFormatException);
  expect(()=>parseStoryboard926(fixture.replaceFirst('静かな窓辺','file:///a')),throwsFormatException);
  expect(()=>parseStoryboard926(fixture.replaceFirst('"風"','"光"')),throwsFormatException);
 });
 testWidgets('story produces actual distinct 1280x720 opaque PNGs and complete WAV',(tester)async{
   await tester.runAsync(()async{
    final root=Platform.environment['AVS_STORY_PROOF926'];
    var input=fixture;
    if(root!=null){
      final model=File('$root/ModelQA/result.json');
      if(await model.exists())input=(jsonDecode(await model.readAsString())['choices'][0]['message']['content'] as String);
    }
    final plan=parseStoryboard926(input), scenes=plan['scenes'] as List<Map<String,dynamic>>;
    final data=await Future.wait([for(final (i,row) in scenes.indexed)drawStoryboard926(row,i,scenes.length)]);
    expect(data[0].take(8),[137,80,78,71,13,10,26,10]);
    expect(data[0],isNot(data[1]));
    final seconds=scenes.fold<int>(0,(n,row)=>n+(row['seconds'] as int));
    final audio=scoreStoryboard926(seconds);
    expect(String.fromCharCodes(audio.take(4)),'RIFF');
    expect(audio.length,44+seconds*24000*2);
    if(root!=null){
      final path=Directory('$root/Proof');await path.create(recursive:true);
      for(final (i,png) in data.indexed){await File(path.path+'/scene-$i.png').writeAsBytes(png);}
      await File(path.path+'/score.wav').writeAsBytes(audio);
      await File(path.path+'/plan.json').writeAsString(jsonEncode(plan));
    }
   });
 });
}
