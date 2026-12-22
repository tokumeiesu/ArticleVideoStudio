import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/pcm_buffer_budget.dart';
void main(){
  test('startup needs only three blocks, steady queue keeps eight',(){
    final b=PcmBufferBudget();
    while(b.canPullTo(PcmBufferBudget.startupFrames)){b.submit(PcmBufferBudget.blockFrames);}
    expect(b.pending,3072);expect(b.canPull,isTrue);
    while(b.canPull){b.submit(PcmBufferBudget.blockFrames);}
    expect(b.pending,8192);expect(b.canPull,isFalse);
    b.observe(const Duration(milliseconds:64));expect(b.pending,5120);
    expect(b.canPullTo(PcmBufferBudget.startupFrames),isFalse);
    expect(b.canPull,isTrue);
  });
  test('bounded producer over long timeline and stalled consumer',(){
    final b=PcmBufferBudget();
    for(var i=0;i<8;i++){expect(b.canPull,isTrue);b.submit(1024);}
    expect(b.canPull,isFalse);expect(()=>b.submit(1),throwsStateError);
    for(var t=1;t<=12000;t++){
      b.observe(Duration(microseconds:t*21334));
      while(b.canPull){b.submit(1024);}
      expect(b.pending,lessThanOrEqualTo(8192));
      expect(b.pending,greaterThanOrEqualTo(0));
    }
    expect(b.submitted,greaterThan(48000*30));
  });
  test('live input limits queued output to four blocks',(){final b=PcmBufferBudget()..limitFrames=4096;for(var i=0;i<4;i++){expect(b.canPull,isTrue);b.submit(1024);}expect(b.canPull,isFalse);b.observe(const Duration(milliseconds:22));expect(b.canPull,isTrue);});
  test('position monotonic, consumed never above submitted',(){
    final b=PcmBufferBudget();b.submit(1024);
    b.observe(const Duration(seconds:1));expect(b.consumed,1024);
    b.observe(Duration.zero);expect(b.consumed,1024);
    expect(b.position.inMicroseconds,21333);
  });
}
