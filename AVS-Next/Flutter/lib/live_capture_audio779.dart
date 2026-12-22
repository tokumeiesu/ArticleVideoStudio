import 'dart:typed_data';

/// Shared Android/Apple playback receiver. It may fail independently of
/// the video source, and never requests a different capture scope.
class NativePlaybackPump779 {
  NativePlaybackPump779({
    required this.read, required this.closed, required this.publish,
    required this.state, this.deadline=const Duration(milliseconds:750),
  });
  final Future<Map<Object?,Object?>> Function() read;
  final bool Function() closed;
  final void Function(Uint8List) publish;
  final void Function(String) state;
  final Duration deadline;
  bool _busy=false, _failed=false;

  Future<void> poll() async {
    if(_busy||_failed||closed())return;
    _busy=true;
    try {
      final reply=await read().timeout(deadline);
      if(closed())return;
      final status=reply['state'];
      if(status=='failed'){_fail();return;}
      if(status!='starting'&&status!='waiting'&&status!='receiving'){
        throw const FormatException('Invalid playback state');
      }
      final blocks=reply['blocks'];
      if(blocks is! List||blocks.length>6||
          blocks.any((b)=>b is! Uint8List||b.isEmpty||b.length>3840||b.length%4!=0)){
        throw const FormatException('Invalid playback PCM');
      }
      for(final block in blocks){publish(block as Uint8List);}
      state(status as String);
    }catch(_){
      if(!closed())_fail();
    }finally{
      _busy=false;
    }
  }

  void _fail(){
    _failed=true;
    state('failed');
  }
}

