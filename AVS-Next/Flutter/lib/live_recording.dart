import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/widgets.dart';
import 'core.dart';
import 'gpu_frame.dart';
import 'audio_preview.dart';
import 'live_output.dart';
import 'live_timeline_output.dart';
import 'media_import.dart' show findMediaFfmpeg;
import 'preview_geometry.dart';
import 'youtube_setup.dart' show youtubeDestination;
import 'platform/native_library.dart' as platform;
import 'platform/live_encoder.dart';
import 'platform/android_live_recording.dart';
import 'platform/ios_live_recording.dart';
import 'platform/native_live_recording.dart';

bool get liveStreamingSupported=>nativeIosRecording||nativeAndroidRecording||platform.mediaFfmpegCandidates().isNotEmpty;
bool get nativeAndroidRecording=>platform.nativeAndroidRecording534;
bool get nativeIosRecording=>platform.nativeIosRecording534;
bool get liveRecordingSupported=>nativeIosRecording||nativeAndroidRecording||liveStreamingSupported;
String get liveRecordingFormat=>nativeIosRecording?'MP4 / Hybrid MP4':nativeAndroidRecording?'MP4 / Hybrid MP4':'MP4 / Hybrid MP4';
/// Validated once before any encoder/device/file operation. Even dimensions
/// are required by 4:2:0 encoders. Keep the current GPU output limit explicit.
class LiveRecordSettings {
  const LiveRecordSettings._(this.width,this.height,this.fps,this.bitrate);
  static const standard=LiveRecordSettings._(768,432,30,null);
  static const frameRates=[24,25,30,50,60];
  final int width,height,fps;
  /// null preserves the existing automatic quality / hardware bitrate policy.
  final int? bitrate;
  static LiveRecordSettings? tryCreate(int? width,int? height,int fps,int? bitrate,{bool manual=false}){
    if(width==null||height==null||width<64||height<64||width>1920||height>1920||width.isOdd||height.isOdd||!frameRates.contains(fps))return null;
    if(manual&&(bitrate==null||bitrate<400||bitrate>50000))return null;
    return LiveRecordSettings._(width,height,fps,manual?bitrate:null);
  }
}
const liveRecordPrefix=<String>['-hide_banner','-loglevel','error','-nostdin','-n','-xerror'];
const liveRecordVideoInput=<String>['-nofind_stream_info','-protocol_whitelist','tcp','-f','rawvideo','-pixel_format','rgba'];
const liveRecordAudioInput=<String>['-nofind_stream_info','-protocol_whitelist','tcp','-f','f32le','-ar','48000','-ac','2'];
const liveRecordHevc=<String>['-c:v','libx265','-preset','ultrafast','-tune','zerolatency','-x265-params','pools=2:frame-threads=1','-crf','25','-tag:v','hvc1'];
const liveRecordAv1=<String>['-c:v','libaom-av1','-cpu-used','8','-row-mt','1','-lag-in-frames','0','-threads:v','2','-crf','36','-b:v','0'];
const liveRecordMux=<String>['-c:a','aac','-b:a','192k','-ar','48000','-ac','2','-movflags','+hybrid_fragmented+frag_keyframe','-flush_packets','1','-f','mp4'];
const liveStandardRecordMux787=<String>['-c:a','aac','-b:a','192k','-ar','48000','-ac','2','-movflags','+faststart','-flush_packets','1','-f','mp4'];
List<String> liveRecordArgs(int videoPort,int audioPort,String output,bool hevc,int width,int height,int fps,{LiveEncoderPlan? encoder,int? bitrate,bool hybrid=true})=>[
  ...liveRecordPrefix,...?encoder?.inputOptions,...liveRecordVideoInput,'-video_size','${width}x$height','-framerate','$fps','-i','tcp://127.0.0.1:$videoPort',
  ...liveRecordAudioInput,'-i','tcp://127.0.0.1:$audioPort','-map','0:v:0','-map','1:a:0',
  ...liveRecordOutputOptions(hevc,width,height,fps,encoder,bitrate:bitrate,hybrid:hybrid),output];
List<String> liveRecordOutputOptions(bool hevc,int width,int height,int fps,LiveEncoderPlan? encoder,{int? bitrate,bool hybrid=true})=>[
  if(encoder?.hardware==true)...encoder!.hardwareOptions(hevc,false,bitrate??(width*height*fps/5000).round().clamp(1500,50000).toInt())
  else if(!hevc&&encoder?.name=='libsvtav1')...[
    ...liveSvtAv1Options783(bitrateMode:bitrate!=null),
    if(bitrate!=null)...['-b:v','${bitrate}k','-bufsize','${bitrate*2}k'],
  ]
  else if(bitrate==null)...[...(hevc?liveRecordHevc:liveRecordAv1),'-pix_fmt','yuv420p']
  else ...[...(hevc?liveStreamHevc:liveStreamAv1),'-pix_fmt','yuv420p','-b:v','${bitrate}k','-maxrate','${bitrate}k','-bufsize','${bitrate*2}k',if(hevc)...['-tag:v','hvc1']],
  '-g','$fps',...(hybrid?liveRecordMux:liveStandardRecordMux787)];

// Enhanced RTMP uses the same raw inputs as recording but separate codec/mux
// options. No CRF or MP4 tags/flags leak into the live encoder.
const liveStreamHevc=<String>['-c:v','libx265','-preset','ultrafast','-tune','zerolatency','-x265-params','pools=2:frame-threads=1:scenecut=0'];
const liveStreamAv1=<String>['-c:v','libaom-av1','-cpu-used','8','-row-mt','1','-lag-in-frames','0','-threads:v','2'];
const liveStreamMux=<String>['-c:a','aac','-b:a','192k','-ar','48000','-ac','2','-flvflags','no_duration_filesize','-flush_packets','1','-f','flv'];
const liveStreamTls=<String>['-tls_verify','1','-verifyhost','a.rtmps.youtube.com','-rw_timeout','5000000','-tcp_nodelay','1'];
class LiveStreamTarget {
  LiveStreamTarget({required String key,required this.height,required this.bitrate,required this.hevc}):_destination=youtubeDestination(key){
    if(![360,480,720,1080].contains(height)||bitrate<400||bitrate>50000)throw ArgumentError('配信設定範囲外');
  }
  final String _destination;
  String get _androidKey=>Uri.parse(_destination).pathSegments.last;
  final int height,bitrate;final bool hevc;
  int get width=>switch(height){360=>640,480=>854,720=>1280,1080=>1920,_=>throw StateError('配信解像度')};
  List<String> args(int videoPort,int audioPort,{LiveEncoderPlan? encoder})=>[
    ...liveRecordPrefix,...?encoder?.inputOptions,...liveRecordVideoInput,'-video_size','${width}x$height','-framerate','30','-i','tcp://127.0.0.1:$videoPort',
    ...liveRecordAudioInput,'-i','tcp://127.0.0.1:$audioPort','-map','0:v:0','-map','1:a:0',
    ...outputOptions(encoder),...liveStreamTls,'-rtmp_enhanced_codecs',hevc?'hvc1':'av01',_destination];
  List<String> encodeOptions(LiveEncoderPlan? encoder)=>[
    if(encoder?.hardware==true)...encoder!.hardwareOptions(hevc,true,bitrate)
    else if(!hevc&&encoder?.name=='libsvtav1')...liveSvtAv1Options783(bitrateMode:true)
    else ...[...(hevc?liveStreamHevc:liveStreamAv1),'-pix_fmt','yuv420p'],
    '-g','60','-keyint_min','60',
    '-b:v','${bitrate}k',if(encoder?.name!='libsvtav1')...['-minrate','${bitrate}k','-maxrate','${bitrate}k'],'-bufsize','${bitrate*2}k',
    ...liveStreamMux.take(8)];
  List<String> outputOptions(LiveEncoderPlan? encoder)=>[...encodeOptions(encoder),...liveStreamMux.skip(8)];
  List<String> dualOutputOptions(LiveEncoderPlan encoder,String recording,String network,{bool localProbe=false,bool hybrid=true})=>[
    ...encodeOptions(encoder),'-flags','+global_header','-f','tee','-fifo_options',liveNetworkFifoOptions,liveDualMux(recording,network,hevc:hevc,localProbe:localProbe,resilient:true,hybrid:hybrid)];
  List<String> dualArgs(int videoPort,int audioPort,String recording,LiveEncoderPlan encoder,{bool hybrid=true})=>[
    ...liveRecordPrefix,'-loglevel','info','-nostats',...encoder.inputOptions,...liveRecordVideoInput,'-video_size','${width}x$height','-framerate','30','-i','tcp://127.0.0.1:$videoPort',
    ...liveRecordAudioInput,'-i','tcp://127.0.0.1:$audioPort','-map','0:v:0','-map','1:a:0',
    ...dualOutputOptions(encoder,recording,_destination,hybrid:hybrid)];
}

// FFmpeg's outer tee parser consumes quotes and backslash escapes. Quote the
// entire path/URL token, escaping apostrophes outside the quoted segments.
String liveTeeQuote(String value)=>"'${value.replaceAll("'","'\\''")}'";
const liveDualMp4='[f=mp4:movflags=+hybrid_fragmented+frag_keyframe:flush_packets=1:onfail=abort]';
const liveDualFlv='f=flv:flvflags=no_duration_filesize:flush_packets=1:onfail=abort';
const liveNetworkFifoOptions='queue_size=120:drop_pkts_on_overflow=1:attempt_recovery=1:recovery_wait_time=1:max_recovery_attempts=5:restart_with_keyframe=1:recover_any_error=0';
String liveDualMux(String recording,String network,{required bool hevc,bool localProbe=false,bool resilient=false,bool hybrid=true}){
  final path=liveTeeQuote('file:$recording');
  final target=liveTeeQuote(localProbe?'file:$network':network);
  final tls=localProbe?'':':tls_verify=1:verifyhost=a.rtmps.youtube.com:rw_timeout=5000000:tcp_nodelay=1:rtmp_enhanced_codecs=${hevc?'hvc1':'av01'}';
  final networkOptions=resilient?'${localProbe?liveDualFlv:liveDualFlv.replaceAll("onfail=abort","onfail=ignore")}:use_fifo=1':liveDualFlv;
  final mp4=hybrid?liveDualMp4:'[f=mp4:movflags=+faststart:flush_packets=1:onfail=abort]';
  return '$mp4$path|[$networkOptions$tls]$target';
}

/// Network FIFO messages are advisory, not a YouTube delivery receipt.
/// Do not retain/forward raw encoder diagnostics (may contain stream key).
enum LiveNetworkEvent { retrying, recovered, overflow, detached }
class LiveNetworkHealth {
  LiveNetworkHealth({this.onEvent});
  final void Function(LiveNetworkEvent)? onEvent;
  int retryEvents=0,recoveries=0,overflowEvents=0;
  bool detached=false;
  bool get disrupted=>retryEvents>0||overflowEvents>0||detached;
  final _line=<int>[];
  bool _discard=false,_recovering=false;
  void add(List<int> chunk){
    for(final byte in chunk){
      if(byte==10||byte==13){
        if(!_discard&&_line.isNotEmpty)_inspect(String.fromCharCodes(_line));
        _line.clear();_discard=false;
      }else if(!_discard){
        if(_line.length>=4096){_line.clear();_discard=true;}else{_line.add(byte);}
      }
    }
  }
  void finish(){add(const [10]);}
  void markDetached(){if(!detached){detached=true;onEvent?.call(LiveNetworkEvent.detached);}}
  void _inspect(String line){
    if(line.startsWith('[tee @')&&line.contains('Slave muxer #1 failed')){
      if(!detached){detached=true;onEvent?.call(LiveNetworkEvent.detached);}return;
    }
    if(!line.startsWith('[fifo @'))return;
    if(line.contains('Recovery successful')){recoveries++;_recovering=false;onEvent?.call(LiveNetworkEvent.recovered);}
    else if(line.contains('FIFO queue full')){overflowEvents++;if(overflowEvents==1)onEvent?.call(LiveNetworkEvent.overflow);}
    else if(line.contains('Recovery failed')||line.contains('Error opening')||line.contains('Error writing')){
      retryEvents++;if(!_recovering){_recovering=true;onEvent?.call(LiveNetworkEvent.retrying);}
    }
  }
}

/// Raw inputs have implicit CFR timestamps. Convert rational packet PTS to
/// slot indices by ceiling (PTS was rounded down), never compress gaps.
int recordVideoSlot(int ptsUs,int fps)=>(ptsUs*fps+999999)~/1000000;

Future<Map<String,dynamic>> exportAndroidJournalFlv(File source,File destination)async{
  return AndroidLiveRecording.exportFlv(source.path,destination.path);
}
Future<Map<String,dynamic>> recoverAndroidRecording(File source,File destination)async{
  if(!nativeAndroidRecording||!source.path.endsWith('.mp4.avsrec')||await destination.exists())throw StateError('復旧先が無効です');
  final result=await AndroidLiveRecording.recover(source.path,destination.path);
  await verifyFinalHybrid(destination);return result;
}

Future<void> verifyFinalHybrid(File file)async{
  final f=await file.open();
  try{
    final length=await f.length();var offset=0;bool ftyp=false,moov=false,mdat=false;
    while(offset<length){
      if(length-offset<8)throw StateError('MP4 box header incomplete');
      await f.setPosition(offset);final h=await f.read(8);if(h.length!=8)throw StateError('MP4 header read incomplete');final b=ByteData.sublistView(h);var size=b.getUint32(0);final kind=String.fromCharCodes(h.sublist(4));var header=8;
      if(size==1){final extra=await f.read(8);if(extra.length!=8)throw StateError('MP4 extended size incomplete');size=ByteData.sublistView(extra).getUint64(0);header=16;}
      if(size==0)size=length-offset;
      if(size<header||size>length-offset)throw StateError('MP4 box size invalid');
      if(kind=='moof')throw StateError('MP4 still fragmented');
      ftyp=ftyp||kind=='ftyp';moov=moov||kind=='moov';mdat=mdat||kind=='mdat';offset+=size;
    }
    if(!ftyp||!moov||!mdat)throw StateError('MP4 final boxes missing');
  }finally{await f.close();}
}

/// First usable recording path: continuous frozen timeline composite,
/// active live PCM (or explicit silence). FFmpeg consumes two private loopback
/// raw streams, no external destination, no temp PNG/WAV. The OS TCP buffers
/// and bounded encoder queues provide backpressure. Never overwrite or delete
/// a user's output on failure: completed hybrid fragments may be recoverable.
Future<LiveOutputStats> recordLiveOutput(List<Json> layers,Json audioSnapshot,int rate,bool Function() current,File destination,{required bool hevc,required LiveOutputStop stop,LiveTimelineRange? timeline,LiveRecordSettings settings=LiveRecordSettings.standard,LiveEncoderMode encoderMode=LiveEncoderMode.automatic,void Function(String)? onEncoder,bool androidHybrid=false,bool iosDirectAudio=false,bool iosHybrid=false,bool desktopHybrid=true})async{
  if(!destination.path.toLowerCase().endsWith('.mp4')||await destination.exists())throw StateError('新規MP4ファイルを指定してください（上書き不可）');
  return _encodeLiveOutput(layers,audioSnapshot,rate,current,destination:destination,hevc:hevc,stop:stop,timeline:timeline,settings:settings,encoderMode:encoderMode,onEncoder:onEncoder,androidHybrid:androidHybrid,iosDirectAudio:iosDirectAudio,iosHybrid:iosHybrid,desktopHybrid:desktopHybrid);
}
/// Only the explicitly confirmed YouTube target is accepted; no RTMP fallback.
/// FFmpeg argv contains the key. Never surface its stderr, exceptions or argv.
Future<LiveOutputStats> streamLiveOutput(List<Json> layers,Json audioSnapshot,int rate,bool Function() current,LiveStreamTarget target,{required LiveOutputStop stop,LiveTimelineRange? timeline,LiveEncoderMode encoderMode=LiveEncoderMode.automatic,void Function(String)? onEncoder,File? simultaneousRecording,LiveNetworkHealth? networkHealth,bool androidHybrid=false,bool iosHybrid=false,bool desktopHybrid=true})async{
  if(simultaneousRecording!=null&&(!simultaneousRecording.path.toLowerCase().endsWith('.mp4')||await simultaneousRecording.exists()))throw StateError('新規MP4ファイルを指定してください（上書き不可）');
  try{return await _encodeLiveOutput(layers,audioSnapshot,rate,current,destination:simultaneousRecording,stream:target,hevc:target.hevc,stop:stop,timeline:timeline,encoderMode:encoderMode,onEncoder:onEncoder,networkHealth:networkHealth,androidHybrid:androidHybrid,iosDirectAudio:nativeIosRecording,iosHybrid:iosHybrid,desktopHybrid:desktopHybrid);}
  catch(_){throw StateError('配信が終了または失敗しました。エンコーダー、証明書、接続、YouTube Studioを確認してください。キーを含む詳細は表示しません。${simultaneousRecording==null?'':nativeIosRecording?'保存先候補: ${simultaneousRecording.path}（保存・再生は未確認）。':'生成済みMP4は復旧用に保持します。'}');}
}
Future<LiveOutputStats> _encodeLiveOutput(List<Json> layers,Json audioSnapshot,int rate,bool Function() current,{File? destination,LiveStreamTarget? stream,required bool hevc,required LiveOutputStop stop,LiveTimelineRange? timeline,LiveRecordSettings settings=LiveRecordSettings.standard,LiveEncoderMode encoderMode=LiveEncoderMode.automatic,void Function(String)? onEncoder,LiveNetworkHealth? networkHealth,bool androidHybrid=false,bool iosDirectAudio=false,bool iosHybrid=false,bool desktopHybrid=true})async{
  final width=stream?.width??settings.width,height=stream?.height??settings.height,fps=stream==null?settings.fps:30;
  if(!liveRecordingSupported)throw UnsupportedError('録画・配信環境が未対応');
  GpuFrameSpec? specFor(List<Json> items){
    if(items.length>32||items.any((v)=>v['kind']!='image'&&v['kind']!='photo_adjustment'&&v['source_time']==null&&(!['vector','model3d','scene'].contains(v['kind'])||PreviewGeometry.sourceSize(v)==null)))throw StateError('未対応素材または32素材超過');
    return GpuFrameSpec.from(items,Size(width.toDouble(),height.toDouble()),maxSide:width>=height?width:height);
  }
  final android=nativeAndroidRecording;final ios=nativeIosRecording;
  if(ios&&(!hevc||encoderMode==LiveEncoderMode.software||(stream!=null&&(encoderMode!=LiveEncoderMode.hardware||!iosDirectAudio))))throw UnsupportedError('iOSはHEVC録画または直接エンコードによるHEVC配信のみ対応');
  if(stream!=null&&!liveStreamingSupported)throw UnsupportedError('このOSのライブ配信は未接続');
  final exe=android||ios?null:await findMediaFfmpeg();
  final spec=timeline==null?specFor(layers):null;
  final encoder=android||ios?null:await selectLiveEncoder(exe:exe!,hevc:hevc,mode:encoderMode,width:width,height:height,fps:fps,streaming:stream!=null,
    outputOptions:(plan)=>stream==null?liveRecordOutputOptions(hevc,width,height,fps,plan,bitrate:settings.bitrate,hybrid:desktopHybrid):stream.outputOptions(plan),
    dualOutputArgs:stream!=null&&destination!=null?(plan,mp4,flv)=>stream.dualOutputOptions(plan,mp4,flv,localProbe:true,hybrid:desktopHybrid):null,
    current:()=>current()&&!stop.requested);
  if(encoder!=null)onEncoder?.call(encoder.label);
  final gpu=LiveOutputGpuReader(),pcm=LiveOutputPcmReader();
  final planner=timeline==null?null:LiveTimelinePlanReader();
  final nodes=(audioSnapshot['nodes'] as List).cast<Json>();final hasAudio=timeline!=null||nodes.isNotEmpty;
  Future<GpuFrameSpec?> readSpec(int slot)async{
    if(timeline==null)return spec;
    final at=timeline.tickAtSlot(slot,fps);
    return at==null?null:specFor(await planner!.read(at));
  }
  Future<Uint8List> readSlot(int slot)async=>gpu.read(await readSpec(slot),width,height);
  ServerSocket? videoServer,audioServer;Socket? videoSocket,audioSocket;Process? process;
  final NativeLiveRecording? native=android?AndroidLiveRecording():ios?IosLiveRecording(directAudio:iosDirectAudio):null;
  void check(){if(!current())throw StateError('録画が中止されました');}
  Future<Socket> accept(ServerSocket server,Process encoder)async{
    final s=await Future.any<Socket>([
      server.first,
      encoder.exitCode.then<Socket>((code)=>throw StateError('FFmpeg exited before opening an input ($code)')),
    ]).timeout(const Duration(seconds:8));
    // The client is FFmpeg on this machine; never bind a non-loopback address.
    if(!s.remoteAddress.isLoopback){s.destroy();throw StateError('非ローカル入力接続');}
    unawaited(s.done.then<void>((_) {},onError:(Object e,StackTrace st){}));
    await server.close();return s;
  }
  Future<void> write(Socket s,Uint8List bytes)async{check();s.add(bytes);await s.flush().timeout(const Duration(seconds:3));}
  try{
    if(timeline!=null){await planner!.open(timeline.project);await pcm.openTimeline(timeline.project,timeline.start,timeline.end,timeline.rate);}
    else if(hasAudio)await pcm.open(audioSnapshot,rate,repeat:true);
    check();final gpuCandidate=(ios||android)&&encoderMode==LiveEncoderMode.hardware;
    // Keep raw preflight for all existing paths. Native GPU input instead primes
    // the same encoder with a pixel buffer before the shared output clock starts.
    final rawInitial=gpuCandidate?null:await readSlot(0);check();
    if(native!=null){
      if(stop.requested)throw StateError('録画開始を取り消しました');
      final androidFirstGpu816=native is AndroidLiveRecording&&gpuCandidate?await readSpec(0):null;
      if(native is AndroidLiveRecording&&gpuCandidate)native.firstGpuRequest816=androidFirstGpu816?.request??'';
      check();if(stop.requested)throw StateError('Recording start cancelled');
      native.onDetached=networkHealth?.markDetached;
      final name=await native.open(path:destination?.path,streamKey:android?stream?._androidKey:null,width:width,height:height,fps:fps,bitrate:stream?.bitrate??settings.bitrate??(width*height*fps/5000).round().clamp(1500,50000).toInt(),hevc:hevc,mode:encoderMode.name,hybrid:(android&&androidHybrid)||(ios&&iosHybrid&&destination!=null));
      onEncoder?.call(name);check();
      if(ios&&stream!=null){await (native as IosLiveRecording).startPublication(stream._androidKey,()=>current()&&!stop.requested);check();if(stop.requested)throw StateError('配信開始を取り消しました');}
      final Future<bool> Function(String?,int)? gpuSend=ios&&gpuCandidate?(native as IosLiveRecording).gpuVideo:
        native is AndroidLiveRecording&&native.gpuInput?native.gpuVideo:null;
      if(gpuSend!=null){
        final first=android?androidFirstGpu816:await readSpec(0);check();
        if(await gpuSend(first?.request??'',0)){
          onEncoder?.call(ios?'$name / GPU IOSurface入力（試験版）':name);check();
          var nextGpuSlot=1;
          Future<void> fillGpu(int target)async{
            if(target-nextGpuSlot>fps)throw StateError('映像遅延が1秒を超えました');
            while(nextGpuSlot<target){check();if(!await gpuSend(null,LiveOutputClock.pts(nextGpuSlot,fps)))throw StateError('GPU映像再送失敗');nextGpuSlot++;}
          }
          final stats=await runLiveOutput(fps:fps,seconds:null,stop:stop,current:current,width:width,height:height,liveAudio:hasAudio,
            readVideo:()=>throw StateError('GPU専用経路'),videoSink:(_)=>throw StateError('GPU専用経路'),maxSeconds:timeline?.seconds,
            nativeVideoAt:(slot)async{if(slot==0)return;if(slot<nextGpuSlot)throw StateError('録画映像PTS不正');await fillGpu(slot);final frame=await readSpec(slot);check();if(!await gpuSend(frame?.request??'',LiveOutputClock.pts(slot,fps)))throw StateError('GPU映像入力失敗');nextGpuSlot++;},
            readAudio:(n)=>hasAudio?pcm.pull(n):Future.value(Uint8List(n*8)),audioSink:(packet)=>native.audio(packet.bytes,packet.ptsUs));
          if(stats.audioFrames%48000!=0)throw StateError('録画終了時刻不正');
          await fillGpu(stats.audioFrames~/48000*fps);check();await native.finish();
          if(destination!=null){await verifyFinalHybrid(destination);
            if(android&&!androidHybrid)try{final journal=File('${destination.path}.avsrec');if(await journal.exists())await journal.delete();}on FileSystemException{/* Preserve recovery journal. */}
          }
          return stats;
        }
        // No sample was accepted; keep the old RGBA encoder path and PTS zero.
        onEncoder?.call('$name / RGBA互換入力');
      }
      final initial=rawInitial??await readSlot(0);check();
      var nextSlot=0;Uint8List last=initial;
      // Direct VideoToolbox needs the first real sample to establish the MP4
      // format before audio starts. Prime before starting the live clock.
      final primed=ios&&encoderMode==LiveEncoderMode.hardware;
      if(primed){await native.video(initial,0);check();nextSlot=1;}
      Future<void> fillNative(int target)async{
        if(target-nextSlot>fps)throw StateError('映像遅延が1秒を超えました');
        while(nextSlot<target){check();await native.video(last,LiveOutputClock.pts(nextSlot,fps));nextSlot++;}
      }
      final stats=await runLiveOutput(fps:fps,seconds:null,stop:stop,current:current,width:width,height:height,liveAudio:hasAudio,
        readVideo:()=>readSlot(0),maxSeconds:timeline?.seconds,readVideoAt:(slot)=>slot==0?Future.value(initial):readSlot(slot),
        readAudio:(n)=>hasAudio?pcm.pull(n):Future.value(Uint8List(n*8)),
        videoSink:(packet)async{final slot=recordVideoSlot(packet.ptsUs,fps);if(primed&&slot==0)return;if(slot<nextSlot)throw StateError('録画映像PTS不正');await fillNative(slot);await native.video(packet.bytes,LiveOutputClock.pts(slot,fps));last=packet.bytes;nextSlot++;},
        audioSink:(packet)=>native.audio(packet.bytes,packet.ptsUs));
      if(stats.audioFrames%48000!=0)throw StateError('録画終了時刻不正');
      await fillNative(stats.audioFrames~/48000*fps);check();await native.finish();
      if(destination!=null){await verifyFinalHybrid(destination);
      // Only remove the journal after native finalization AND the final box check.
      if(android&&!androidHybrid)try{final journal=File('${destination.path}.avsrec');if(await journal.exists())await journal.delete();}on FileSystemException{/* Keep the journal if cleanup is unavailable. */}}
      return stats;
    }
    final initial=rawInitial!;
    final vs=videoServer=await ServerSocket.bind(InternetAddress.loopbackIPv4,0);
    final aus=audioServer=await ServerSocket.bind(InternetAddress.loopbackIPv4,0);
    // tee does not enforce the top-level -n for its children. Atomically
    // reserve a new file before launching; never truncate an existing file.
    if(stop.requested)throw StateError('出力開始を取り消しました');
    if(stream!=null&&destination!=null){check();await destination.create(exclusive:true);check();if(stop.requested)throw StateError('出力開始を取り消しました');}
    final p=process=await Process.start(exe!,stream==null?liveRecordArgs(vs.port,aus.port,destination!.path,hevc,width,height,fps,encoder:encoder,bitrate:settings.bitrate,hybrid:desktopHybrid):destination==null?stream.args(vs.port,aus.port,encoder:encoder):stream.dualArgs(vs.port,aus.port,destination.absolute.path,encoder!,hybrid:desktopHybrid),runInShell:false,environment:stream==null?null:(Map<String,String>.of(Platform.environment)..removeWhere((k,_)=>k.toUpperCase()=='FFREPORT')),includeParentEnvironment:stream==null);
    final errors=<int>[];final out=p.stdout.drain<void>();final err=p.stderr.forEach((chunk){final left=8192-errors.length;if(stream==null&&left>0)errors.addAll(chunk.take(left));if(stream!=null&&destination!=null)networkHealth?.add(chunk);});
    // FFmpeg probes video before opening audio; prime exactly slot zero.
    final v=videoSocket=await accept(vs,p);await write(v,initial);
    final a=audioSocket=await accept(aus,p);check();
    var nextSlot=1;Uint8List last=initial;
    Future<void> fillTo(int target)async{
      if(target-nextSlot>fps)throw StateError('映像遅延が1秒を超えました');
      while(nextSlot<target){await write(v,last);nextSlot++;}
    }
    final stats=await runLiveOutput(fps:fps,seconds:null,stop:stop,current:current,width:width,height:height,liveAudio:hasAudio,
      readVideo:()=>readSlot(0),maxSeconds:timeline?.seconds,readVideoAt:(slot)=>slot==0?Future.value(initial):readSlot(slot),
      readAudio:(n)=>hasAudio?pcm.pull(n):Future.value(Uint8List(n*8)),
      videoSink:(packet)async{final slot=recordVideoSlot(packet.ptsUs,fps);if(slot==0)return;if(slot<nextSlot)throw StateError('録画映像PTS不正');await fillTo(slot);await write(v,packet.bytes);last=packet.bytes;nextSlot++;},
      audioSink:(packet)=>write(a,packet.bytes),onAudioEnd:()async{await a.close().timeout(const Duration(seconds:5));});
    if(stats.audioFrames%48000!=0)throw StateError('録画終了時刻不正');
    await fillTo(stats.audioFrames~/48000*fps);
    await v.close().timeout(const Duration(seconds:5));
    final status=await p.exitCode.timeout(Duration(seconds:stream!=null&&destination!=null?60:30));
    await Future.wait([out,err]).timeout(const Duration(seconds:3));networkHealth?.finish();
    if(status!=0)throw StateError('エンコード失敗 ($status): ${String.fromCharCodes(errors)}');
    if(destination!=null){await verifyFinalHybrid(destination);}return stats;
  }catch(e){if(stream!=null)throw StateError('配信エンコーダー終了');throw StateError(ios?'iOS録画失敗: $e。通常MP4のため異常終了時の復旧は保証されません。':'録画失敗: $e。生成済みのMP4は保持します（異常終了時は再生できない場合があります）。');}
  finally{
    videoSocket?.destroy();audioSocket?.destroy();
    try{await videoServer?.close();await audioServer?.close();}finally{
      final p=process;if(p!=null){p.kill();try{await p.exitCode.timeout(const Duration(seconds:3));}on TimeoutException{/* OS process shutdown pending */}}
      try{await native?.abort();}finally{try{await pcm.close();}finally{try{await planner?.close();}finally{gpu.close();}}}
    }
  }
}
