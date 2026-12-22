import 'dart:typed_data';
import 'daw_live_plugin.dart';

/// Bounded MAIN lookahead: the complete upstream mix is already aligned.
/// Keep the old 256-frame IPC quantum even at the final partial input block.
/// No file spool, no full-timeline buffer, no sample-position shift at output.
class DawMainStreamPdc {
  DawMainStreamPdc(this.frames,this.fx):latency=fx.latencyFrames {
    if(frames<=0||latency<=0||latency>48000)throw RangeError('MAIN PDC range');
  }
  final int frames,latency;
  final DawLiveEffectSession fx;
  int _input=0,_offset=0,_output=0;
  bool get inputEnded=>_input==frames;
  bool get ended=>_output==frames;
  int get nextInputFrames=>(frames-_input).clamp(0,1024).toInt();

  Future<Uint8List> _block(Uint8List input)async{
    if(input.length>2048||input.length%8!=0||ended)throw StateError('MAIN PDC block');
    final block=Uint8List(2048)..setRange(0,input.length,input);
    final wet=await fx.process(block);
    if(wet.length!=2048)throw StateError('MAIN PDC output block');
    final lo=_offset<latency?latency:_offset;
    final hi=_offset+256<latency+frames?_offset+256:latency+frames;
    _offset+=256;
    if(hi<=lo)return Uint8List(0);
    final first=lo-(_offset-256),count=hi-lo;
    if(lo-latency!=_output||count>frames-_output)throw StateError('MAIN PDC sample continuity');
    _output+=count;
    return Uint8List.sublistView(wet,first*8,(first+count)*8);
  }

  Future<Uint8List> push(Uint8List input)async{
    if(inputEnded||input.length!=nextInputFrames*8)throw StateError('MAIN PDC input count');
    final output=BytesBuilder(copy:false);
    for(var i=0;i<input.length;i+=2048){
      final end=(i+2048).clamp(0,input.length).toInt();
      output.add(await _block(Uint8List.sublistView(input,i,end)));
    }
    _input+=input.length~/8;
    return output.takeBytes();
  }

  Future<Uint8List> drain()async{
    if(!inputEnded)throw StateError('MAIN PDC drain before EOF');
    final output=BytesBuilder(copy:false);
    for(var i=0;i<4&&!ended;i++){
      if(_offset>=frames+latency)throw StateError('MAIN PDC incomplete output');
      output.add(await _block(Uint8List(0)));
    }
    return output.takeBytes();
  }
}
