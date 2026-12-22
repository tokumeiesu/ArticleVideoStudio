import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import '../lib/daw_export_pdc.dart';
import '../lib/daw_live_plugin.dart';
class _Delay extends DawLiveEffectSession{
  _Delay(int delay):ring=Uint8List(delay*8),super(DawLiveInsert(python:'unused',plugin:'unused',name:'unused',parameters:[]),allowExportLatency:true){latencyFrames=delay;}
  final Uint8List ring;int cursor=0;
  @override Future<Uint8List> process(Uint8List pcm)async{
    final out=Uint8List(pcm.length);if(ring.isEmpty)return Uint8List.fromList(pcm);
    for(var i=0;i<pcm.length;i++){out[i]=ring[cursor];ring[cursor]=pcm[i];cursor=(cursor+1)%ring.length;}return out;
  }
}
void main(){
  test('PDC offset selection',(){for(final n in [1,255,256,257,481,48000,1440001]){for(final d in [0,1,255,256,273,48000]){var cursor=0;for(var offset=0;offset<n+d;offset+=256){final (skip,take)=dawPdcSlice(offset,d,n);if(take>0){expect(offset+skip-d,cursor);cursor+=take;}}expect(cursor,n);}}});
  test('unaligned final block and serial delays preserve exact input length',()async{
    final dir=await Directory.systemTemp.createTemp('avs-pdc-test-');try{
      final input=File('${dir.path}/input.raw'),a=File('${dir.path}/a.raw'),b=File('${dir.path}/b.raw');final raw=Uint8List.fromList(List.generate(481*8,(i)=>i%251));await input.writeAsBytes(raw);
      await renderDawCompensatedStage(input,a,481,_Delay(273));await renderDawCompensatedStage(a,b,481,_Delay(511));expect(await b.readAsBytes(),raw);
    }finally{await dir.delete(recursive:true);}
  });
}
