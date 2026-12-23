import 'avs_language822.dart';
import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:flutter_soloud/flutter_soloud.dart';
import 'generation_analysis.dart';

// A three-minute WAV must not block the GUI while converting to the existing stereo preview format.
Uint8List previewPcm471(GeneratedAudio470 a){
 final pcm=ByteData.sublistView(a.bytes,44),stereo=ByteData(a.frames*8);
 for(var i=0;i<a.frames;i++){final left=pcm.getInt16(i*a.channels*2,Endian.little)/32768.0;final right=a.channels==1?left:pcm.getInt16(i*4+2,Endian.little)/32768.0;stereo.setFloat32(i*8,left,Endian.little);stereo.setFloat32(i*8+4,right,Endian.little);}
 return stereo.buffer.asUint8List();
}

/// Audition is transient: the verified WAV remains unchanged and no project is edited.
class GeneratedAudioPreview470 extends StatefulWidget {
 const GeneratedAudioPreview470({super.key,required this.audio,required this.enabled,this.compact598=false});
 final GeneratedAudio470 audio;final bool enabled,compact598;
 @override State<GeneratedAudioPreview470> createState()=>_GeneratedAudioPreview470State();
}
class _GeneratedAudioPreview470State extends State<GeneratedAudioPreview470>{
 final engine=SoLoud.instance;Future<void> queue=Future.value();AudioSource? source;SoundHandle? voice;Timer? timer;
 bool active=false,closed=false;int epoch=0;String error='';late final AppLifecycleListener lifecycle;
 @override void initState(){super.initState();lifecycle=AppLifecycleListener(onInactive:stop,onPause:stop);}
 Future<void> release()async{timer?.cancel();timer=null;final h=voice,s=source;voice=null;source=null;if(!engine.isInitialized)return;try{if(h!=null&&engine.getIsValidVoiceHandle(h))await engine.stop(h);}finally{if(s!=null)await engine.disposeSource(s);}}
 void stop(){epoch++;if(mounted&&!closed)setState(()=>active=false);queue=queue.then((_)=>release()).catchError((Object e){if(mounted&&!closed)setState(()=>error='$e');});}
 void play(){if(!widget.enabled||active||closed)return;final ticket=++epoch,a=widget.audio;setState((){active=true;error='';});
  bool valid()=>mounted&&!closed&&widget.enabled&&epoch==ticket&&identical(widget.audio,a);
  queue=queue.then((_)async{await release();if(!valid())return;if(!engine.isInitialized)await engine.init(sampleRate:48000,channels:Channels.stereo,bufferSize:1024);if(!valid())return;
   final stereo=await compute(previewPcm471,a);
   if(!valid())return;final s=engine.setBufferStream(bufferingType:BufferingType.released,sampleRate:a.rate,channels:Channels.stereo,format:BufferType.f32le,bufferingTimeNeeds:.05,maxBufferSizeBytes:stereo.lengthInBytes);source=s;engine.addAudioDataStream(s,stereo);engine.setDataIsEnded(s);voice=engine.play(s);
   timer=Timer.periodic(const Duration(milliseconds:100),(_){final h=voice;if(!valid()||h==null||!engine.isInitialized||!engine.getIsValidVoiceHandle(h))stop();});
  }).catchError((Object e)async{try{await release();}catch(_){}if(mounted&&!closed&&epoch==ticket)setState((){active=false;error='$e';});});
 }
 @override void didUpdateWidget(covariant GeneratedAudioPreview470 oldWidget){super.didUpdateWidget(oldWidget);if(!widget.enabled||!identical(widget.audio,oldWidget.audio))stop();}
 @override void dispose(){closed=true;lifecycle.dispose();stop();super.dispose();}
 @override Widget build(BuildContext context)=>widget.compact598?IconButton(tooltip:error.isNotEmpty?error:active?avsMessage822(context,'gui.1a1aef736e915b20'):avsMessage822(context,'gui.a49d236afc2b57a4'),onPressed:active?stop:widget.enabled?play:null,icon:Icon(active?Icons.stop:Icons.headphones)):Column(children:[TextButton.icon(onPressed:active?stop:widget.enabled?play:null,icon:Icon(active?Icons.stop:Icons.play_arrow),label:Text(active?avsMessage822(context,'gui.547d9023bf9a4eef'):avsMessage822(context,'gui.ce78166e33e2731d'))),if(error.isNotEmpty)Text(error)]);
}
