import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/media_mp4_export.dart';
void main(){
 test('local lossless intermediate, both tracks, explicit codec and duration',(){
  final a=mp4EncodeArgs('/frames directory','/audio.wav','/out.mp4',120,29,3840,2160,'libx264',false);
  expect(a[a.indexOf('-i')+1],'/frames directory/frame-%06d.png');
  expect(a[a.indexOf('-framerate')+1],'120');expect(a[a.indexOf('-frames:v')+1],'29');
  expect(a[a.indexOf('-c:v')+1],'libx264');expect(a[a.indexOf('-c:a')+1],'aac');expect(a,containsAll(['0:v:0','1:a:0','apad','+faststart','-n']));
  final b=mp4EncodeArgs('/frames','/audio.wav','/out.mp4',25,21,1920,1080,'hevc_nvenc',true);expect(b[b.indexOf('-tag:v')+1],'hvc1');expect(b,contains('-b:v'));expect(b,isNot(contains('libx264')));
 });
}
