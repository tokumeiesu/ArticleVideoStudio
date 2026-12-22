import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';
import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';
import 'core.dart' show Json;
import 'platform/native_library.dart' show openNativeLibrary,dawNativeMidiTransport;

/// Native device access only. Same byte-stream and take semantics as StudioMidiStream375
/// and the existing Windows/Linux worker. No Python or external application on mobile.
class NativeMidiPort {
  static const _channel=MethodChannel('avs.daw.midi');
  static bool get supported=>dawNativeMidiTransport!='none';
  Future<Json> call(String method,[String? id]) async {
    if(dawNativeMidiTransport=='channel'){
      final value=await _channel.invokeMethod<Map<dynamic,dynamic>>(method,ifId(id)).timeout(const Duration(seconds:8));
      if(value==null)throw StateError('MIDI adapter returned no data');
      return Map<String,dynamic>.from(value);
    }
    if(dawNativeMidiTransport!='ffi')throw UnsupportedError('Native MIDI adapter');
    final lib=openNativeLibrary();
    final invoke=lib.lookupFunction<Pointer<Utf8> Function(Int32,Uint32),Pointer<Utf8> Function(int,int)>('avs_next_apple_midi');
    final free=lib.lookupFunction<Void Function(Pointer<Utf8>),void Function(Pointer<Utf8>)>('avs_next_free');
    final op=const {'list':0,'start':1,'poll':2,'stop':3,'cancel':4}[method];
    if(op==null)throw ArgumentError('MIDI operation');
    final source=id==null?0:int.parse(id);
    if(source<0||source>0xffffffff)throw ArgumentError('MIDI source');
    final ptr=invoke(op,source);
    if(ptr==nullptr)throw StateError('CoreMIDI reply missing');
    try{final result=jsonDecode(ptr.toDartString()) as Json;if(result['ok']!=true)throw StateError('${result['error']}');return result['data'] as Json;}
    finally{free(ptr);}
  }
  Map<String,String>? ifId(String? id)=>id==null?null:{'id':id};
}

class DawMidiTake {
  DawMidiTake(double bpm,{this.onNote}){if(!bpm.isFinite||bpm<20||bpm>300)throw ArgumentError('BPM range');tempo=(60000000/bpm).round();}
  late final int tempo;
  final void Function(int,int,int)? onNote;
  int _status=0,_needed=0,_count=0,_first=0,_noteCount=0;
  bool _sysex=false;
  int _lastUs=0;
  final _active=<int,(int,int)>{};
  final _notes=<(int,int,int,int)>[];
  int get noteCount=>_noteCount;
  int _tick(int us){final n=us.clamp(0,120000000).toInt()*480;final q=n~/tempo,r=n%tempo;return q+(r*2>tempo||(r*2==tempo&&q.isOdd)?1:0);}
  void feed(List<int> data,int us){
    if(us<_lastUs||us>120000000)throw StateError('MIDI timestamp invalid');_lastUs=us;
    for(final b in data){
      if(b<0||b>255)throw StateError('MIDI byte invalid');
      if(b>=0xf8)continue;
      if(b>=0x80){_count=0;_sysex=b==0xf0;_status=b<0xf0?b:0;_needed=_status==0?0:((_status&0xe0)==0xc0?1:2);continue;}
      if(_sysex||_status==0)continue;
      if(_count==0)_first=b;
      if(++_count<_needed)continue;_count=0;
      final kind=_status&0xf0;
      if(kind==0x80||kind==0x90)_note(_status&15,_first,kind==0x90?b:0,us);
    }
  }
  void _note(int ch,int key,int vel,int us){
    var t=_tick(us);final id=ch*128+key,old=_active.remove(id);
    if(old!=null){if(t<=old.$1)t=old.$1+1;_notes.add((old.$1,t,id,old.$2));}
    if(vel>0){if(++_noteCount>4096)throw StateError('MIDI note limit (4096)');_active[id]=(t,vel);}
    if(vel>0||old!=null)onNote?.call(ch,key,vel);
  }
  static List<int> _vlq(int n){if(n<0||n>0xfffffff)throw StateError('MIDI time range');final r=[n&127];n>>=7;while(n>0){r.add(128|(n&127));n>>=7;}return r.reversed.toList();}
  Uint8List finish(int us){
    if(us<_lastUs||us>120000000)throw StateError('MIDI end timestamp invalid');
    final t=_tick(us);
    for(final id in _active.keys.toList())_note(id~/128,id%128,0,us);
    if(_notes.isEmpty)throw StateError('音符を記録できませんでした');
    final events=<(int,int,List<int>)>[(0,0,[0xff,0x51,3,(tempo>>16)&255,(tempo>>8)&255,tempo&255])];
    for(final n in _notes){final ch=n.$3~/128,key=n.$3%128;events.add((n.$1,2,[0x90|ch,key,n.$4]));events.add((n.$2,1,[0x80|ch,key,0]));}
    events.sort((a,b){var c=a.$1.compareTo(b.$1);if(c!=0)return c;c=a.$2.compareTo(b.$2);if(c!=0)return c;for(var i=0;i<a.$3.length&&i<b.$3.length;i++){c=a.$3[i].compareTo(b.$3[i]);if(c!=0)return c;}return a.$3.length.compareTo(b.$3.length);});
    final body=BytesBuilder();var last=0;
    for(final e in events){body.add(_vlq(e.$1-last));body.add(e.$3);last=e.$1;}
    body.add(_vlq((t>last?t:last)-last));body.add([255,47,0]);
    final header=ByteData(22);header.setUint32(0,0x4d546864);header.setUint32(4,6);header.setUint16(8,0);header.setUint16(10,1);header.setUint16(12,480);header.setUint32(14,0x4d54726b);header.setUint32(18,body.length);
    return (BytesBuilder()..add(header.buffer.asUint8List())..add(body.takeBytes())).takeBytes();
  }
}

abstract class DawMidiCapture {
  Stream<Json> get status;
  Future<void> stopTake();
  Future<void> cancelTake();
}

class NativeMidiCapture implements DawMidiCapture {
  NativeMidiCapture(this.port,this.id,this.bpm,this.path,{this.monitor=false}){_finished=_run();}
  final NativeMidiPort port;final String id,path;final double bpm;final bool monitor;
  final _status=StreamController<Json>();
  late final Future<void> _finished;
  bool _stop=false,_cancel=false;
  @override Stream<Json> get status=>_status.stream;
  @override Future<void> stopTake()async{_stop=true;}
  @override Future<void> cancelTake()async{_cancel=true;await _finished;}
  Future<void> _run()async{
    var released=false,ready=false;final pending=<List<int>>[];
    final take=DawMidiTake(bpm,onNote:monitor?(ch,key,vel)=>pending.add([ch,key,vel]):null),wall=Stopwatch()..start();
    int apply(Json batch){
      final us=batch['us'] as int;
      for(final value in batch['events'] as List){final e=value as Map;take.feed((e['bytes'] as List).cast<int>(),e['us'] as int);}
      if(pending.isNotEmpty){if(!_cancel)_status.add({'monitor':List<List<int>>.of(pending)});pending.clear();}
      return us;
    }
    try{
      await port.call('start',id);
      while(!_cancel){
        final batch=await port.call('poll');final now=apply(batch);
        if(!ready&&batch['ready']!=false){ready=true;_status.add({'ready':true,'elapsed_us':now});}
        if(!ready&&wall.elapsed.inSeconds>=10)throw TimeoutException('MIDI connection timeout');
        if(ready&&(_stop||now>=120000000)){
          final finalBatch=await port.call('stop');released=true;
          final end=apply(finalBatch);if(_cancel)return;
          final data=take.finish(end);
          final file=File(path);if(await file.exists())throw StateError('MIDI output already exists');
          await file.writeAsBytes(data,flush:true);
          if(!_cancel)_status.add({'notes':take.noteCount});
          return;
        }
        await Future<void>.delayed(const Duration(milliseconds:20));
      }
    }catch(e,st){if(!_cancel)_status.addError(e,st);}
    finally{if(!released){try{await port.call('cancel');}catch(e,st){if(!_cancel)_status.addError(e,st);}}unawaited(_status.close());}
  }
}
