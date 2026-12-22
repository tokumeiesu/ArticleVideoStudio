import 'dart:async';
import 'dart:isolate';
import 'core.dart';

/// Serial caller owns lifecycle. Reuse an isolate for successive frames, not
/// a new isolate for every decoded RGBA transfer. GPU ownership stays native.
class GpuReadbackWorker433 {
 SendPort? _commands;Isolate? _worker;ReceivePort? _events;
 Future<SendPort>? _starting;
 final _waiting=<int,Completer<Json>>{};int _next=0;
 Future<SendPort> _start()=>_starting??=_spawn();
 Future<SendPort> _spawn()async{
  final events=ReceivePort(),ready=Completer<SendPort>();_events=events;
  events.listen((dynamic message){
    if(message is SendPort){_commands=message;if(!ready.isCompleted)ready.complete(message);return;}
    if(message is List&&message.length==3&&message[0] is int){final done=_waiting.remove(message[0]);if(done==null)return;if(message[1]==true){final result=(message[2] as Map).cast<String,dynamic>();result['rgba']=(result['rgba'] as TransferableTypedData).materialize().asUint8List();done.complete(result);}else{done.completeError(StateError(message[2].toString()));}return;}
    final error=StateError('GPU worker terminated: $message');if(!ready.isCompleted)ready.completeError(error);for(final c in _waiting.values){c.completeError(error);}_waiting.clear();_commands=null;_starting=null;_worker=null;events.close();
  });
  try{_worker=await Isolate.spawn(_readbackMain433,events.sendPort,onError:events.sendPort,onExit:events.sendPort,errorsAreFatal:true);return await ready.future;}
  catch(_){events.close();_starting=null;rethrow;}
 }
 Future<Json> render(String request,int w,int h)async{final commands=_commands??await _start(),id=++_next,done=Completer<Json>();_waiting[id]=done;commands.send([id,request,w,h]);return done.future;}
 void close(){_worker?.kill(priority:Isolate.immediate);_worker=null;_events?.close();_events=null;_commands=null;_starting=null;for(final c in _waiting.values){c.completeError(StateError('GPU worker closed'));}_waiting.clear();}
}
void _readbackMain433(SendPort out){final commands=ReceivePort();out.send(commands.sendPort);commands.listen((dynamic raw){final r=raw as List,id=r[0] as int;try{final result=renderGpuFrameTransfer767(r[1] as String,r[2] as int,r[3] as int);out.send([id,true,result]);}catch(e){out.send([id,false,e.toString()]);}});}
