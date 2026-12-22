import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import '../lib/audio_preview.dart';
import '../lib/daw_live_plugin.dart';
void main(){
  test('export snapshots isolate live parameter and curve changes',(){
    final param=DawLiveParameter.fromJson({'id':42,'name':'Gain','minimum':0.0,'maximum':1.0,'value':1.0});
    final live=DawLiveInsert(python:'python',plugin:'gain.clap',name:'gain',parameters:[param],savedState:Uint8List.fromList([1,2,3]));
    live.setValue(param,.5);live.setCurve(DawFxCurve(param,'linear',[const DawFxPoint(0,.5),const DawFxPoint(100,.75)]));
    final copy=live.exportSnapshot();live.setValue(param,.2);live.setCurve(null);copy.savedState![0]=9;
    expect(copy.value(param),.5);expect(copy.curve!.at(100),.75);expect(copy.savedState,[1,2,3]);
  });
  test('Float32 stereo WAV exact RIFF fact and partial-frame byte count',(){
    final bytes=dawFxWaveHeader(261),d=ByteData.sublistView(bytes);
    expect(bytes.length,56);expect(String.fromCharCodes(bytes.sublist(0,4)),'RIFF');expect(d.getUint32(4,Endian.little),48+261*8);
    expect(d.getUint16(20,Endian.little),3);expect(d.getUint16(22,Endian.little),2);expect(d.getUint32(24,Endian.little),48000);expect(d.getUint16(34,Endian.little),32);
    expect(String.fromCharCodes(bytes.sublist(36,40)),'fact');expect(d.getUint32(44,Endian.little),261);expect(d.getUint32(52,Endian.little),261*8);
    expect(()=>dawFxWaveHeader(0),throwsRangeError);expect(dawFxWaveHeader(1440001).length,56);expect(dawFxWaveHeader(14400000).length,56);expect(dawFxWaveHeader(14400001).length,56);final large=dawFxWaveHeader(536870912),ds=ByteData.sublistView(large);expect(large.length,92);expect(String.fromCharCodes(large.sublist(0,4)),'RF64');expect(ds.getUint64(28,Endian.little),4294967296);expect(ds.getUint64(36,Endian.little),536870912);expect(ds.getUint32(88,Endian.little),0xffffffff);
  });
}
