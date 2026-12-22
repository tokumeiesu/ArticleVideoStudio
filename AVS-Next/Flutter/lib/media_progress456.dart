import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'media_cancel455.dart';

/// A best-effort, job-local progress mailbox. No effect on publication or
/// cancellation. Only one worker writes it; a reader may see a partial record.
class MediaProgress456 {
  const MediaProgress456(this.phase,this.percent);
  final String phase;
  final int? percent;
  static const phases={'direct':'動画索引生成（時刻基準）','pcm':'PCM索引書き込み','vfr':'互換動画変換（時刻基準）','pack':'互換動画の格納','audio':'互換音声変換','compat':'互換形式へ変換','verify':'再生形式の検査'};
  String get label=> '${phases[phase]}${percent==null?'':' $percent%'}';
  double? get fraction=>percent==null?null:percent!/100;
  static int? estimate(int completed,int total)=>total<=0||completed<0?null:(completed*100~/total).clamp(0,99).toInt();
  static MediaProgress456? parse(String raw){
    final m=RegExp(r'^([a-z]+):(-1|[0-9]{1,2})\n$').firstMatch(raw);
    if(m==null||m.end!=raw.length||!phases.containsKey(m[1]))return null;
    final p=int.parse(m[2]!);return MediaProgress456(m[1]!,p<0?null:p);
  }
  static String path(MediaCancel455 cancel)=> '${cancel.path}.progress456';
  static MediaProgress456? read(MediaCancel455 cancel){
    try{final f=File(path(cancel));if(f.lengthSync()>64)return null;return parse(f.readAsStringSync());}catch(_){return null;}
  }
}
class MediaProgressWriter456 {
  MediaProgressWriter456(this.cancel);
  final MediaCancel455? cancel;
  final Stopwatch _clock=Stopwatch()..start();
  String? _phase;
  int? _percent;
  void report(String phase,{int completed=0,int total=0,bool force=false}){
    final token=cancel;if(token==null||!MediaProgress456.phases.containsKey(phase))return;
    final percent=MediaProgress456.estimate(completed,total);
    if(!force&&phase==_phase&&(_clock.elapsedMilliseconds<500||percent==_percent))return;
    try{File(MediaProgress456.path(token)).writeAsStringSync('$phase:${percent??-1}\n');_phase=phase;_percent=percent;_clock.reset();}catch(_){/* Progress is optional. */}
  }
}

/// Bounded buffered reader for multipart JPEG. Reading each header byte from
/// RandomAccessFile individually costs dozens of synchronous calls per frame.
class MultipartReader456 {
  MultipartReader456(this.file,{int bufferBytes=65536}):_buffer=Uint8List(bufferBytes){if(bufferBytes<=0)throw ArgumentError('bufferBytes');}
  final RandomAccessFile file;
  final Uint8List _buffer;
  int _at=0,_end=0;
  bool _fill(){_at=0;_end=file.readIntoSync(_buffer);return _end>0;}
  int readByte(){if(_at==_end&&!_fill())return -1;return _buffer[_at++];}
  String readLine(){final bytes=<int>[];while(bytes.length<1024){final b=readByte();if(b<0)throw const FormatException('JPEG multipart EOF');if(b==10){if(bytes.isEmpty||bytes.last!=13)throw const FormatException('JPEG multipart line');return ascii.decode(bytes.sublist(0,bytes.length-1));}bytes.add(b);}throw const FormatException('JPEG multipart header too long');}
  Uint8List readExact(int n){
    if(n<0||n>128*1024*1024)throw const FormatException('JPEG multipart size');
    final out=Uint8List(n);var written=0;
    while(written<n){
      if(_at<_end){final available=_end-_at;final remaining=n-written;final take=available<remaining?available:remaining;out.setRange(written,written+take,_buffer,_at);_at+=take;written+=take;}
      else if(n-written>=_buffer.length){final got=file.readIntoSync(out,written,n);if(got==0)throw const FormatException('JPEG multipart EOF');written+=got;}
      else if(!_fill()){throw const FormatException('JPEG multipart EOF');}
    }
    return out;
  }
}
