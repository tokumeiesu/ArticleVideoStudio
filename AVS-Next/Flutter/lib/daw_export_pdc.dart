import 'dart:io';
import 'dart:typed_data';
import 'daw_live_plugin.dart';

// Same project tick bound as Rust (minimum tick rate = 1). No separate FX duration cap.
const dawFxExportMaxFrames=48000*3600000000;

/// Translation of StudioNativeExport388: a stage receives chronological input
/// followed by silence and its fixed reported delay is removed exactly once.
/// The next stage receives aligned input, so automation retains timeline time.
(int,int) dawPdcSlice(int offset,int latency,int frames){
  if(offset<0||offset%256!=0||latency<0||latency>48000||frames<=0||frames>dawFxExportMaxFrames)throw RangeError('PDC range');
  final lo=offset<latency?latency:offset;
  final hi=offset+256<latency+frames?offset+256:latency+frames;
  if(hi<=lo)return (0,0);
  return (lo-offset,hi-lo);
}
Future<void> renderDawCompensatedStage(File input,File output,int frames,DawLiveEffectSession fx,{void Function()? check})async{
  final latency=fx.latencyFrames;
  if(frames<=0||frames>dawFxExportMaxFrames||latency<0||latency>48000||await input.length()!=frames*8||await output.exists())throw StateError('PDC stage bounds');
  final source=await input.open();RandomAccessFile? sink;
  try{
    final dest=await output.open(mode:FileMode.write);sink=dest;var written=0;
    for(var offset=0;offset<frames+latency;offset+=256){
      check?.call();final n=(frames-offset).clamp(0,256).toInt();final block=Uint8List(2048);
      if(n>0){final bytes=await source.read(n*8);if(bytes.length!=n*8)throw StateError('PDC input length');block.setRange(0,bytes.length,bytes);}
      final wet=await fx.process(block);if(wet.length!=2048)throw StateError('PDC output block length');
      final (skip,take)=dawPdcSlice(offset,latency,frames);
      if(take>0){await dest.writeFrom(wet,skip*8,(skip+take)*8);written+=take;}
    }
    if(written!=frames||await dest.length()!=frames*8)throw StateError('PDC stage sample count');
    await dest.flush();
  }finally{try{await sink?.close();}finally{await source.close();}}
}
