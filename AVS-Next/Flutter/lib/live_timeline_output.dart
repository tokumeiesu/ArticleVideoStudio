import 'dart:async';
import 'dart:isolate';
import 'core.dart';

/// A fixed project snapshot. Output advances independently of the editor.
class LiveTimelineRange {
  LiveTimelineRange(this.project,this.start,this.end,this.rate){
    if(rate<1||rate>1000000||start<0||end<=start||end>3600000000||audioFrames<=0)throw ArgumentError('有効なタイムライン範囲がありません');
  }
  final Json project;
  final int start,end,rate;
  int get seconds=>(end-start+rate-1)~/rate;
  int get audioFrames=>(end*48000+rate-1)~/rate-(start*48000+rate-1)~/rate;
  // Rational frame ordinal, not rounded microseconds (avoids boundary errors).
  int? tickAtSlot(int slot,int fps){
    if(slot<0||fps<1)throw ArgumentError('映像時刻');
    final tick=start+slot*rate~/fps;
    return tick<end?tick:null;
  }
}

void _timelinePlanWorker(List<Object?> args)async{
  final reply=args[0] as SendPort;final input=ReceivePort();Core? core;
  try{
    final engine=Core();core=engine;engine.call({'op':'load','project':args[1]});reply.send(input.sendPort);
    await for(final message in input){
      if(message=='close')break;
      final state=engine.call({'op':'composite_at','tick':message as int});
      reply.send(state['composite_preview']);
    }
  }catch(e){reply.send('映像プラン: $e');}
  finally{core?.close();input.close();}
}

/// One owner and one request at a time. Never mutate the editor's engine.
class LiveTimelinePlanReader {
  final _port=ReceivePort();late final _events=StreamIterator<dynamic>(_port);
  SendPort? _commands;bool _closed=false,_busy=false,_exited=false;
  Future<dynamic> _next()async{
    if(!await _events.moveNext())throw StateError('映像プラン終了');
    final value=_events.current;
    if(value==null){_exited=true;throw StateError('映像プラン終了');}
    if(value is String||value is List&&value.length==2&&value.first is String)throw StateError('$value');
    return value;
  }
  Future<void> open(Json project)async{
    if(_closed||_busy||_commands!=null)throw StateError('映像プラン使用中');
    _busy=true;
    try{await Isolate.spawn(_timelinePlanWorker,[_port.sendPort,project],onExit:_port.sendPort,onError:_port.sendPort,errorsAreFatal:true);_commands=await _next() as SendPort;}
    finally{_busy=false;}
  }
  Future<List<Json>> read(int tick)async{
    if(_closed||_busy||_commands==null)throw StateError('映像プラン使用不可');
    _busy=true;
    try{_commands!.send(tick);return (await _next() as List).cast<Json>();}finally{_busy=false;}
  }
  Future<void> close()async{
    if(_busy)throw StateError('映像プラン処理中');if(_closed)return;_closed=true;
    try{if(!_exited&&_commands!=null){_commands!.send('close');while(await _events.moveNext()){if(_events.current==null)break;}}}
    finally{await _events.cancel();_port.close();}
  }
}
