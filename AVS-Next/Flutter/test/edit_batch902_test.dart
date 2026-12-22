import 'package:avs_next/edit_batch902.dart';
import 'package:avs_next/subtitles436.dart';
import 'package:flutter_test/flutter_test.dart';
void main(){
 final video={'id':'clip1','start':1000,'duration':8000};
 EditBatch902 parse(String text)=>parseEditBatch902(text,[video],10,2500,1000,
   style:SubtitleStyle827.mint,captionSeconds:2,folder:'scene',epoch:7);
 test('cut, caption and speech share one confirmed time, selected video, and UTF-8 request',(){
  final p=parse('まとめて：\r\n再生ヘッドで分割\r\nテロップ追加：「本編」\r\n読み上げ追加：「始めます」');
  expect(p.video.targets,['clip1']);expect(p.video.tick,2500);
  expect((p.video.command['steps'] as List).single['at'],1500);
  expect(p.caption,'本編');expect(p.style,SubtitleStyle827.mint);expect(p.captionDuration,2000);
  expect(p.speech,'始めます');expect(p.folder,'scene');expect(p.count,3);
 });
 test('two operations are supported and malformed request never partially plans',(){
  expect(parse('まとめて\n先頭を1秒カット\nテロップ追加：「見出し」').count,2);
  for(final s in ['まとめて\n再生ヘッドで分割','まとめて\n再生ヘッドで分割\n再生ヘッドで分割',
    'まとめて\n再生ヘッドで分割\n読み上げ追加：「説明」\n外部ツールを起動',
    'まとめて\n再生ヘッドで分割\nテロップ追加：「説明」\nテロップ追加：「重複」']){
   expect(()=>parse(s),throwsFormatException);
  }
 });
}
