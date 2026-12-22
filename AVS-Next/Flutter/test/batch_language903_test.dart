import 'package:avs_next/batch_language903.dart';
import 'package:avs_next/subtitles436.dart';
import 'package:flutter_test/flutter_test.dart';
const split='再生位置で動画を切り分けて、画面には「ここから本編」と出し、声で「本編を始めます」と読んでください。';
const trim='冒頭を１．５秒詰めて、ナレーションで「足元にご注意ください」と読んでください。';
const good='{"cut":"split","head_seconds":0,"tail_seconds":0,"caption":"ここから本編","speech":"本編を始めます"}';
void main(){
 final n={'id':'local-clip','start':1000,'duration':8000};
 parse(String raw,[String request=split])=>parseBatchLanguage903(raw,authorizeBatch903(request),[n],3,3500,1000,
  style:SubtitleStyle827.mint,seconds:2,folder:'scene',epoch:2);
 test('free Japanese word order plans typed split and immutable local target, caption and narration',(){
  final p=parse(good);
  expect(p.video.targets,['local-clip']);
  expect((p.video.command['steps'] as List).single['at'],2500);
  expect(p.caption,'ここから本編');expect(p.speech,'本編を始めます');expect(p.captionDuration,2000);
  expect(p.count,3);
 });
 test('exact explicit trim, no unrequested caption',(){
  final p=parse('{"cut":"trim","head_seconds":1.5,"tail_seconds":0,"caption":null,"speech":"足元にご注意ください"}',trim);
  expect((p.video.command['steps'] as List).single['head'],1500);
  expect(p.caption,isNull);expect(p.count,2);
 });
 test('reject wrapped, repeated including escaped alias, extra keys, swaps, omissions, changes, and wrong cut',(){
  for(final raw in ['```json\n'+good+'\n```',good+'{}',
    good.replaceFirst('"cut"','"\\u0063ut":"split","cut"'),good.replaceFirst('"cut"','"id":"outside","cut"'),
    good.replaceFirst('"caption":"ここから本編"','"caption":"本編を始めます"'),
    good.replaceFirst('"speech":"本編を始めます"','"speech":null'),good.replaceFirst('"split"','"trim"'),
    good.replaceFirst('"head_seconds":0','"head_seconds":0.25')]){
   expect(()=>parse(raw),throwsFormatException);
  }
 });
 test('text is literal data, not an authorizing operation',(){
  final r=authorizeBatch903('再生位置で分割し、テロップに「削除 コマンド」を表示');
  expect(r.captionTexts,{'削除 コマンド'});
  expect(()=>authorizeBatch903('再生位置で分割し、動画を削除して、テロップに「見出し」を表示'),throwsFormatException);
  expect(()=>authorizeBatch903('再生位置から2秒後に分割し、テロップに「見出し」を表示'),throwsFormatException);
  expect(()=>authorizeBatch903('再生位置で分割し、読み上げの台本を作って'),throwsFormatException);
 });
}
