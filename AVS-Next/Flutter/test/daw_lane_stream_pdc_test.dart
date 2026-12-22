import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import '../lib/daw_live_plugin.dart';
import '../lib/daw_lane_stream_pdc.dart';

class _Delay extends DawLiveEffectSession {
  _Delay(int delay):ring=Uint8List(delay*8),super(DawLiveInsert(python:'unused',plugin:'unused',name:'unused',parameters:[]),allowLanePreviewLatency:true){latencyFrames=delay;}
  final Uint8List ring;int cursor=0;
  @override Future<Uint8List> process(Uint8List pcm)async{
    expect(pcm.length,2048);if(ring.isEmpty)return pcm;
    final out=Uint8List(pcm.length);
    for(var i=0;i<pcm.length;i++){out[i]=ring[cursor];ring[cursor]=pcm[i];cursor=(cursor+1)%ring.length;}
    return out;
  }
}
void main(){
  test('aligned independent lane chains, short blocks, no duplicate capture',()async{
    for(final n in [1,255,256,257,481,1025,4801]){
      final rawA=Uint8List.fromList(List.generate(n*8,(i)=>i%251)),rawB=Uint8List.fromList(List.generate(n*8,(i)=>(i+13)%251));var captured=0;
      final pdc=DawLaneStreamPdc(n,{'a':[_Delay(273),_Delay(511)],'b':[_Delay(17),_Delay(0)]},(emit)async{
        final k=(n-captured).clamp(0,1024).toInt();expect(k,greaterThan(0));
        emit('a',Uint8List.sublistView(rawA,captured*8,(captured+k)*8));emit('b',Uint8List.sublistView(rawB,captured*8,(captured+k)*8));captured+=k;return k;
      });
      for(var at=0;at<n;at+=1024){final k=(n-at).clamp(0,1024).toInt();expect(await pdc.read('a',k),rawA.sublist(at*8,(at+k)*8));expect(await pdc.read('b',k),rawB.sublist(at*8,(at+k)*8));}
      expect(captured,n);
    }
  });
  test('missing capture lane is rejected',()async{
    final pdc=DawLaneStreamPdc(1,{'a':[_Delay(1)],'b':[_Delay(0)]},(emit)async{emit('a',Uint8List(8));return 1;});
    await expectLater(pdc.read('a',1),throwsStateError);
  });
}
