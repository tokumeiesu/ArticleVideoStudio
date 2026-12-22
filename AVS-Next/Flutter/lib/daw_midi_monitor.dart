import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter_soloud/flutter_soloud.dart';

/// Translation of StudioDawVoices367: fixed 32 voices, weakest-voice stealing,
/// separate note-off envelope, phase continuity, 48 kHz stereo float PCM.
/// Used only for live input monitoring; saved MIDI uses the normal renderer.
class _MonitorVoice {
  _MonitorVoice(this.channel,this.key,this.velocity):hz=440*math.pow(2,(key-69)/12).toDouble();
  final int channel,key,velocity;
  final double hz;
  int age=0;
  double phase=0,envelope=0;
  bool releasing=false;
  double get level=>velocity/127*.12;
}
class DawMonitorVoices {
  final _voices=List<_MonitorVoice?>.filled(32,null);
  int get active=>_voices.whereType<_MonitorVoice>().length;
  void note(int ch,int key,int vel){
    if(ch<0||ch>15||key<0||key>127||vel<0||vel>127)throw ArgumentError('MIDI monitor event');
    var i=_voices.indexWhere((v)=>v!=null&&v.channel==ch&&v.key==key);
    if(vel==0){if(i>=0)_voices[i]!.releasing=true;return;}
    if(i<0)i=_voices.indexOf(null);
    if(i<0){i=0;for(var j=1;j<_voices.length;j++){if(_voices[j]!.envelope*_voices[j]!.level<_voices[i]!.envelope*_voices[i]!.level)i=j;}}
    _voices[i]=_MonitorVoice(ch,key,vel);
  }
  void clear()=>_voices.fillRange(0,_voices.length,null);
  // Same deterministic fallback drum family as the Next built-in MIDI renderer.
  double _drum(int key,int age){
    final t=age/48000.0,tau=2*math.pi;
    var noise=((age+1)*747796405+key*2891336453)&0xffffffff;
    noise=((noise^(noise>>16))*2246822519)&0xffffffff;noise^=noise>>13;
    final n=(noise&65535)/32767.5-1;
    if(key==35||key==36)return math.sin(tau*(48*t+3*(1-math.exp(-35*t))))*math.exp(-18*t);
    if(key==38||key==40)return (.75*n+.25*math.sin(tau*180*t))*math.exp(-24*t);
    if(key==42||key==44||key==46)return n*math.sin(tau*6800*t)*math.exp(-(key==46?12:65)*t);
    if([49,51,57,59].contains(key))return n*math.sin(tau*4200*t)*math.exp(-9*t);
    return math.sin(tau*(85+(key-41)*7)*t)*math.exp(-18*t);
  }
  Uint8List render(int frames){
    if(frames<1||frames>4096)throw ArgumentError('monitor frames');
    final mix=Float64List(frames);
    for(var k=0;k<_voices.length;k++){
      final v=_voices[k];if(v==null)continue;
      for(var i=0;i<frames;i++){
        v.age++;
        v.envelope=v.releasing?v.envelope-1/960:math.min(1.0,v.envelope+1/96);
        if(v.envelope<=0&&v.releasing){_voices[k]=null;break;}
        final h=2*v.hz<24000?math.sin(2*v.phase)*((24000-2*v.hz)/2400).clamp(0.0,1.0):0.0;
        final x=v.channel==9?_drum(v.key,v.age):(math.sin(v.phase)+.2*h)*(.35+.65*math.exp(-v.age/24000));
        if(v.channel==9&&v.age>24000)v.releasing=true;
        mix[i]+=x*v.level*v.envelope;
        v.phase=(v.phase+2*math.pi*v.hz/48000)%(2*math.pi);
      }
    }
    final out=ByteData(frames*8);
    for(var i=0;i<frames;i++){final s=mix[i].clamp(-.95,.95).toDouble();out.setFloat32(i*8,s,Endian.little);out.setFloat32(i*8+4,s,Endian.little);}
    return out.buffer.asUint8List();
  }
}

/// Exclusive device lease is owned by recordDawMidi. Device-consumption paced,
/// bounded 2048-frame lookahead, no file generation or subprocess per note.
class DawMidiMonitor {
  final voices=DawMonitorVoices();
  final _engine=SoLoud.instance;
  AudioSource? _source;SoundHandle? _voice;Timer? _timer;
  int _submitted=0,_consumed=0;
  bool _closed=false;
  String? error;
  Future<void> start()async{
    if(!_engine.isInitialized)await _engine.init(sampleRate:48000,channels:Channels.stereo,bufferSize:1024);
    _source=_engine.setBufferStream(bufferingType:BufferingType.released,sampleRate:48000,channels:Channels.stereo,format:BufferType.f32le,bufferingTimeNeeds:0.02,maxBufferSizeBytes:48000*8*2);
    _fill();_voice=_engine.play(_source!);
    _timer=Timer.periodic(const Duration(milliseconds:8),(_){
      if(_closed||error!=null)return;
      try{
        if(!_engine.getIsValidVoiceHandle(_voice!))throw StateError('モニター音声が停止しました');
        final n=(_engine.getStreamTimeConsumed(_source!).inMicroseconds*48000~/1000000).clamp(0,_submitted).toInt();
        if(n>_consumed)_consumed=n;_fill();
      }catch(e){error='$e';voices.clear();_timer?.cancel();}
    });
  }
  void _fill(){while(!_closed&&_submitted-_consumed+256<=2048){_engine.addAudioDataStream(_source!,voices.render(256));_submitted+=256;}}
  void accept(List events){if(_closed||error!=null)return;for(final e in events){final n=e as List;voices.note(n[0] as int,n[1] as int,n[2] as int);}}
  void silence()=>voices.clear();
  Future<void> close()async{
    if(_closed)return;_closed=true;_timer?.cancel();voices.clear();
    try{final v=_voice;if(v!=null&&_engine.isInitialized&&_engine.getIsValidVoiceHandle(v))await _engine.stop(v);}
    finally{final s=_source;if(s!=null&&_engine.isInitialized)await _engine.disposeSource(s);}
  }
}
