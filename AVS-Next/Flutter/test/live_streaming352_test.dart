import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/live_recording.dart';
void main(){
  const key='test-0000-fake-1111';
  test('stream profile and separate recording options',(){
    for(final hevc in [true,false]){
      for(final h in [360,480,720,1080]){
        final t=LiveStreamTarget(key:key,height:h,bitrate:2000,hevc:hevc);
        final a=t.args(12345,12346);
        expect(a.last,'rtmps://a.rtmps.youtube.com:443/live2/$key');
        expect(a[a.indexOf('-video_size')+1],'${t.width}x$h');
        expect(a[a.indexOf('-rtmp_enhanced_codecs')+1],hevc?'hvc1':'av01');
        expect(a[a.indexOf('-tls_verify')+1],'1');
        expect(a[a.indexOf('-verifyhost')+1],'a.rtmps.youtube.com');
        expect(a[a.indexOf('-b:v')+1],'2000k');
        expect(a[a.indexOf('-g')+1],'60');
        expect(a, isNot(contains('-movflags')));
        expect(a, isNot(contains('-crf')));
      }
    }
    expect(()=>LiveStreamTarget(key:'https://other.invalid/a',height:360,bitrate:2000,hevc:true),throwsFormatException);
    expect(()=>LiveStreamTarget(key:key,height:432,bitrate:2000,hevc:true),throwsArgumentError);
    expect(()=>LiveStreamTarget(key:key,height:360,bitrate:0,hevc:true),throwsArgumentError);
  });
}
