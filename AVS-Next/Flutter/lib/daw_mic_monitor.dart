import 'dart:typed_data';
import 'package:flutter_soloud/flutter_soloud.dart';

/// A bounded PCM16 capture, independent of the playback device. Stream chunks
/// may split a sample; no partial sample can enter the WAV or monitor.
class DawMicCapture {
  static const maxFrames=48000*120;
  final _samples=BytesBuilder(copy:true);
  int? _carry;
  int get frames=>_samples.length~/2;
  bool get full=>frames==maxFrames;
  Uint8List append(Uint8List chunk){
    if(full)return Uint8List(0);
    final input=Uint8List(chunk.length+(_carry==null?0:1));
    var offset=0;if(_carry!=null){input[0]=_carry!;offset=1;}
    input.setRange(offset,input.length,chunk);
    final even=input.length&~1,remaining=(maxFrames-frames)*2;
    final count=even<remaining?even:remaining;
    final accepted=Uint8List.sublistView(input,0,count);
    _samples.add(accepted);
    _carry=!full&&input.length!=even?input.last:null;
    return accepted;
  }
  Uint8List finish(){
    if(frames==0||_carry!=null)throw StateError('録音PCMが空または不完全です');
    final size=_samples.length,header=ByteData(44);
    final bytes=header.buffer.asUint8List();
    void tag(int at,String value)=>bytes.setRange(at,at+value.length,value.codeUnits);
    tag(0,'RIFF');header.setUint32(4,36+size,Endian.little);tag(8,'WAVEfmt ');
    header.setUint32(16,16,Endian.little);header.setUint16(20,1,Endian.little);header.setUint16(22,1,Endian.little);
    header.setUint32(24,48000,Endian.little);header.setUint32(28,96000,Endian.little);
    header.setUint16(32,2,Endian.little);header.setUint16(34,16,Endian.little);tag(36,'data');header.setUint32(40,size,Endian.little);
    return (BytesBuilder(copy:false)..add(bytes)..add(_samples.takeBytes())).takeBytes();
  }
}

/// Playback is attenuated independently of the saved mono samples. Drop the
/// excess monitor data rather than allow an ever-growing delayed feedback loop.
Uint8List dawMicStereo(Uint8List pcm,int frames){
  if(frames<0||frames*2>pcm.length)throw ArgumentError('mic PCM range');
  final input=ByteData.sublistView(pcm),output=ByteData(frames*8);
  for(var i=0;i<frames;i++){
    final sample=input.getInt16(i*2,Endian.little)/32768*.25;
    output.setFloat32(i*8,sample,Endian.little);output.setFloat32(i*8+4,sample,Endian.little);
  }
  return output.buffer.asUint8List();
}
class DawMicMonitor {
  static const maxAhead=4096;
  final _engine=SoLoud.instance;
  AudioSource? _source;SoundHandle? _voice;
  int _submitted=0,_consumed=0,dropped=0;
  bool _closed=false;
  Future<void> start()async{
    if(!_engine.isInitialized)await _engine.init(sampleRate:48000,channels:Channels.stereo,bufferSize:1024);
    if(_closed)throw StateError('Monitor closed');
    _source=_engine.setBufferStream(bufferingType:BufferingType.released,sampleRate:48000,channels:Channels.stereo,format:BufferType.f32le,bufferingTimeNeeds:0.02,maxBufferSizeBytes:48000*8*2);
    _engine.addAudioDataStream(_source!,Uint8List(1024*8));_submitted=1024;
    _voice=_engine.play(_source!);
  }
  void accept(Uint8List pcm){
    if(_closed||pcm.isEmpty)return;
    if(!_engine.getIsValidVoiceHandle(_voice!))throw StateError('入力モニターが停止しました');
    final consumed=(_engine.getStreamTimeConsumed(_source!).inMicroseconds*48000~/1000000).clamp(0,_submitted).toInt();
    if(consumed>_consumed)_consumed=consumed;
    final frames=pcm.length~/2;
    final count=frames.clamp(0,maxAhead-(_submitted-_consumed)).toInt();
    dropped+=frames-count;
    if(count==0)return;
    // Prefer newest samples when the device is falling behind.
    final recent=Uint8List.sublistView(pcm,(frames-count)*2);
    _engine.addAudioDataStream(_source!,dawMicStereo(recent,count));_submitted+=count;
  }
  Future<void> close()async{
    if(_closed)return;_closed=true;
    try{final v=_voice;if(v!=null&&_engine.isInitialized&&_engine.getIsValidVoiceHandle(v))await _engine.stop(v);}
    finally{final s=_source;if(s!=null&&_engine.isInitialized)await _engine.disposeSource(s);}
  }
}
