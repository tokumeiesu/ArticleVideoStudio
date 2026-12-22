import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'native_library.dart' as platform;
bool get desktopEncoderProbeSupported=>platform.desktopEncoderProbeSupported;
class EncoderProbeResult {
  const EncoderProbeResult({required this.localFlv,required this.rtmps,required this.tlsVerify});
  final bool localFlv,rtmps,tlsVerify;
  bool get ready=>localFlv&&rtmps&&tlsVerify;
}
// No user media, secret, destination or network access in any probe arguments.
const localFlvProbeArgs=<String>['-hide_banner','-loglevel','error','-nostdin','-f','lavfi','-i','color=c=black:s=64x64:r=30','-f','lavfi','-i','anullsrc=r=48000:cl=stereo','-t','0.2','-c:v','libx264','-preset','ultrafast','-pix_fmt','yuv420p','-g','60','-c:a','aac','-b:a','128k','-ar','48000','-flvflags','no_duration_filesize','-f','flv','pipe:1'];
bool hasRtmpsOutput(String listing){
  final i=listing.indexOf('Output:');return i>=0&&listing.substring(i).split(RegExp(r'\s+')).contains('rtmps');
}
class _Result {const _Result(this.exit,this.out,this.err);final int exit;final List<int> out,err;}
Future<List<int>> _bounded(Stream<List<int>> stream) async {
  final bytes=<int>[];await for(final part in stream){final available=262144-bytes.length;if(available>0)bytes.addAll(part.take(available));}return bytes;
}
Future<_Result> _run(String executable,List<String> args) async {
  final process=await Process.start(executable,args,runInShell:false);
  final out=_bounded(process.stdout),err=_bounded(process.stderr);
  try{
    final code=await process.exitCode.timeout(const Duration(seconds:8));
    return _Result(code,await out.timeout(const Duration(seconds:2)),await err.timeout(const Duration(seconds:2)));
  }finally{process.kill();}
}
Future<String> _resolve() async {
  if(!desktopEncoderProbeSupported)throw UnsupportedError('モバイルのエンコーダー検査は未接続');
  final candidates=platform.encoderCandidates();
  for(final name in candidates){try{if((await _run(name,['-version'])).exit==0)return name;}on ProcessException{continue;}}
  throw StateError('FFmpeg が見つかりません。既存環境の PATH を確認してください。');
}
Future<EncoderProbeResult> probeDesktopEncoder() async {
  final exe=await _resolve();
  final protocols=await _run(exe,['-hide_banner','-protocols']);
  final tls=await _run(exe,['-hide_banner','-h','protocol=tls']);
  final flv=await _run(exe,localFlvProbeArgs);
  return EncoderProbeResult(localFlv:flv.exit==0&&flv.out.length>13&&flv.out[0]==70&&flv.out[1]==76&&flv.out[2]==86,
    rtmps:protocols.exit==0&&hasRtmpsOutput(utf8.decode(protocols.out,allowMalformed:true)),
    tlsVerify:tls.exit==0&&utf8.decode([...tls.out,...tls.err],allowMalformed:true).contains('-tls_verify'));
}

// No capture permissions, real media, destination or stream key are needed.
// These are software reference probes, NOT a hardware/live adapter readiness claim.
const liveProbeInputArgs=<String>['-hide_banner','-loglevel','error','-nostdin','-n','-f','lavfi','-i','color=c=black:s=64x64:r=10','-f','lavfi','-i','anullsrc=r=48000:cl=stereo','-t','0.6'];
const liveProbeCommonArgs=<String>['-pix_fmt','yuv420p','-g','2','-c:a','aac','-ar','48000','-ac','2'];
const liveProbeHybridArgs=<String>['-movflags','+hybrid_fragmented+frag_keyframe','-f','mp4'];
const liveProbeFlvArgs=<String>['-flvflags','no_duration_filesize','-f','flv'];
List<String> localLiveFormatArgs(String codec,bool hybrid,String path)=>[
  ...liveProbeInputArgs,'-c:v',codec,...liveProbeCommonArgs,
  if(hybrid)...liveProbeHybridArgs else ...liveProbeFlvArgs,path];
class LiveFormatProbeResult {
  const LiveFormatProbeResult({required this.hevcFlv,required this.hevcHybrid,required this.av1Hybrid});
  final bool hevcFlv,hevcHybrid,av1Hybrid;
}
// A successful encode + full video/audio decode, not an encoder-name-only check.
Future<bool> _probeLiveFile(String exe,Directory dir,String codec,bool hybrid)async{
  final file=File('${dir.path}/$codec-${hybrid?'hybrid.mp4':'enhanced.flv'}');
  try{
    final encoded=await _run(exe,localLiveFormatArgs(codec,hybrid,file.path));
    if(encoded.exit!=0||!await file.exists()||await file.length()<32)return false;
    final handle=await file.open();
    final List<int> header;
    try{header=await handle.read(12);}finally{await handle.close();}
    if(hybrid?ascii.decode(header.sublist(4,8),allowInvalid:true)!='ftyp':ascii.decode(header.take(3).toList(),allowInvalid:true)!='FLV')return false;
    final decoded=await _run(exe,['-hide_banner','-loglevel','error','-nostdin','-xerror','-i',file.path,'-map','0:v:0','-map','0:a:0','-f','null','-']);
    return decoded.exit==0;
  }catch(_){return false;}
}
bool get liveFormatProbeSupported=>platform.mediaFfmpegCandidates().isNotEmpty;
Future<String> _resolveLiveFormatEncoder()async{
  for(final candidate in platform.mediaFfmpegCandidates()){
    try{if((await _run(candidate,['-version'])).exit==0)return candidate;}
    on ProcessException{continue;}on TimeoutException{continue;}
  }
  throw StateError('共通メディア環境のFFmpegが見つかりません');
}
Future<LiveFormatProbeResult> probeLiveFormats()async{
  final exe=await _resolveLiveFormatEncoder();final dir=await Directory.systemTemp.createTemp('avs-live-probe-');
  try{
    return LiveFormatProbeResult(hevcFlv:await _probeLiveFile(exe,dir,'libx265',false),hevcHybrid:await _probeLiveFile(exe,dir,'libx265',true),av1Hybrid:await _probeLiveFile(exe,dir,'libaom-av1',true)||await _probeLiveFile(exe,dir,'libsvtav1',true));
  }finally{await dir.delete(recursive:true);}
}
