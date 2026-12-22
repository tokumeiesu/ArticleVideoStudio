import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import '../lib/daw_live_plugin.dart';
import '../lib/daw_stream_pdc.dart';

class _Delay extends DawLiveEffectSession {
  _Delay(int delay):ring=Uint8List(delay*8),super(DawLiveInsert(python:'unused',plugin:'unused',name:'unused',parameters:[]),allowMainPreviewLatency:true){latencyFrames=delay;}
  final Uint8List ring;int cursor=0,calls=0;
  @override Future<Uint8List> process(Uint8List pcm)async{
    expect(pcm.length,2048);calls++;final out=Uint8List(pcm.length);
    for(var i=0;i<pcm.length;i++){out[i]=ring[cursor];ring[cursor]=pcm[i];cursor=(cursor+1)%ring.length;}return out;
  }
}
void main(){
  test('MAIN PDC chronological source, arbitrary alignment and short EOF',()async{
    for(final n in [1,17,255,256,257,481,1024,1025,4801]){
      for(final d in [1,17,255,256,273,1024,48000]){
        final fx=_Delay(d),pdc=DawMainStreamPdc(n,fx),raw=Uint8List.fromList(List.generate(n*8,(i)=>i%251)),out=BytesBuilder();var fed=0;
        while(!pdc.inputEnded){final count=pdc.nextInputFrames;final got=await pdc.push(Uint8List.sublistView(raw,fed*8,(fed+count)*8));expect(got.length,lessThanOrEqualTo(8192));out.add(got);fed+=count;}
        while(!pdc.ended){final got=await pdc.drain();expect(got.length,lessThanOrEqualTo(8192));out.add(got);}
        expect(out.takeBytes(),raw);expect(fx.calls,(n+d+255)~/256);
      }
    }
  });
  test('reject source mismatch and early drain',()async{
    final pdc=DawMainStreamPdc(1025,_Delay(273));
    await expectLater(pdc.push(Uint8List(8)),throwsStateError);
    await expectLater(pdc.drain(),throwsStateError);
  });
}
