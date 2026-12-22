import 'dart:async';
import 'dart:convert';
import 'dart:io';

const liveSvtAv1783=<String>['-c:v','libsvtav1','-preset','11','-pix_fmt','yuv420p'];
List<String> liveSvtAv1Options783({required bool bitrateMode})=>[
  ...liveSvtAv1783,'-svtav1-params',bitrateMode?'pred-struct=1:rc=2':'pred-struct=1',if(!bitrateMode)...['-crf','36','-b:v','0'],
];

enum LiveEncoderMode { automatic, hardware, software }

/// A candidate is not a capability claim. The same options must first pass
/// the local mux + decode check at the requested resolution and bitrate.
class LiveEncoderPlan {
  const LiveEncoderPlan(this.name,{this.hardware=true,this.device});
  final String name;
  final bool hardware;
  final String? device;
  List<String> get inputOptions=>device==null?const []:['-vaapi_device',device!];
  String get label=>device==null?name:'$name ($device)';
  List<String> hardwareOptions(bool hevc,bool streaming,int bitrate)=>[
    '-c:v',name,
    if(name.endsWith('_mf'))...['-hw_encoding','1',if(streaming)...['-scenario','live_streaming','-rate_control','cbr']],
    if(name.endsWith('_videotoolbox'))...['-allow_sw','0','-realtime','1'],
    if(name.endsWith('_vaapi'))...['-vf','format=nv12,hwupload','-pix_fmt','vaapi']
    else ...['-pix_fmt','nv12'],
    '-bf','0',
    if(!streaming)...['-b:v','${bitrate}k',if(hevc)...['-tag:v','hvc1']],
  ];
}

List<LiveEncoderPlan> liveEncoderCandidates(String os,bool hevc,LiveEncoderMode mode,List<String> renderNodes){
  final codec=hevc?'hevc':'av1';
  return [
    if(mode!=LiveEncoderMode.software)...[
      if(os=='windows'||os=='linux')...[
        LiveEncoderPlan('${codec}_nvenc'),LiveEncoderPlan('${codec}_qsv'),
        LiveEncoderPlan('${codec}_amf'),
      ],
      if(os=='windows')LiveEncoderPlan('${codec}_mf'),
      if(os=='linux')for(final node in renderNodes.take(4))LiveEncoderPlan('${codec}_vaapi',device:node),
      if(os=='macos'&&hevc)const LiveEncoderPlan('hevc_videotoolbox'),
    ],
    if(mode!=LiveEncoderMode.hardware)...[
      LiveEncoderPlan(hevc?'libx265':'libaom-av1',hardware:false),
      if(!hevc)const LiveEncoderPlan('libsvtav1',hardware:false),
    ],
  ];
}
Set<String> listedVideoEncoders(String text)=>{
  for(final m in RegExp(r'^\s*V\S{5}\s+(\S+)\s',multiLine:true).allMatches(text))m.group(1)!,
};

Future<({int code,String output})> _runEncoderCheck(String exe,List<String> args)async{
  final env=Map<String,String>.of(Platform.environment)..removeWhere((k,_)=>k.toUpperCase()=='FFREPORT');
  final p=await Process.start(exe,args,runInShell:false,environment:env,includeParentEnvironment:false);
  final output=<int>[];
  final out=p.stdout.forEach((b){final left=262144-output.length;if(left>0)output.addAll(b.take(left));});
  final err=p.stderr.drain<void>();
  try{
    final code=await p.exitCode.timeout(const Duration(seconds:10));
    await Future.wait([out,err]).timeout(const Duration(seconds:2));
    return (code:code,output:utf8.decode(output,allowMalformed:true));
  }finally{
    p.kill();
    try{await p.exitCode.timeout(const Duration(seconds:2));}on TimeoutException{/* OS termination pending */}
  }
}

/// No user media, network destination, key or actual recording file used.
/// No automatic retry/fallback after the real output has started.
Future<LiveEncoderPlan> selectLiveEncoder({required String exe,required bool hevc,required LiveEncoderMode mode,required int width,required int height,required int fps,required bool streaming,required List<String> Function(LiveEncoderPlan) outputOptions,required bool Function() current,List<String> Function(LiveEncoderPlan,String,String)? dualOutputArgs})async{
  void check(){if(!current())throw StateError('エンコーダー検査を中止しました');}
  check();final listing=await _runEncoderCheck(exe,['-hide_banner','-encoders']);
  if(listing.code!=0)throw StateError('FFmpeg エンコーダー一覧を取得できません');
  final names=listedVideoEncoders(listing.output);
  final nodes=<String>[];
  if(Platform.isLinux){try{await for(final entry in Directory('/dev/dri').list()){if(RegExp(r'^/dev/dri/renderD[0-9]+$').hasMatch(entry.path))nodes.add(entry.path);}}on FileSystemException{/* no accessible DRM directory */}nodes.sort();}
  final dir=await Directory.systemTemp.createTemp('avs-live-encoder-');
  try{
    for(final plan in liveEncoderCandidates(Platform.operatingSystem,hevc,mode,nodes)){
      check();if(!names.contains(plan.name))continue;
      final sample=File('${dir.path}/probe.${streaming?'flv':'mp4'}');
      final second=File('${dir.path}/probe.flv');final primary=dualOutputArgs==null?sample:File('${dir.path}/probe.mp4');
      if(await primary.exists())await primary.delete();if(dualOutputArgs!=null&&await second.exists())await second.delete();
      bool ok=false;
      try{
        final encoded=await _runEncoderCheck(exe,['-hide_banner','-loglevel','error','-nostdin','-n','-xerror',...plan.inputOptions,
          '-f','lavfi','-i','color=c=black:s=${width}x$height:r=$fps,format=rgba','-f','lavfi','-i','anullsrc=r=48000:cl=stereo',
          '-map','0:v:0','-map','1:a:0','-t','0.2',if(dualOutputArgs==null)...[...outputOptions(plan),sample.path]else...dualOutputArgs(plan,primary.path,second.path)]);
        if(encoded.code==0){
          ok=true;
          for(final file in [primary,if(dualOutputArgs!=null)second]){
            if(!await file.exists()||await file.length()<=32){ok=false;break;}
            final decoded=await _runEncoderCheck(exe,['-hide_banner','-loglevel','error','-nostdin','-xerror','-i',file.path,'-map','0:v:0','-map','0:a:0','-progress','pipe:1','-nostats','-f','null','-']);
            final frames=RegExp(r'^frame=\s*(\d+)',multiLine:true).allMatches(decoded.output).map((m)=>int.parse(m.group(1)!));
            ok=decoded.code==0&&frames.any((n)=>n>=fps~/5);if(!ok)break;
          }
        }
      }catch(_){/* candidate failed; never expose driver output */}
      check();if(ok)return plan;
    }
    throw StateError(mode==LiveEncoderMode.hardware?'指定形式で動作するハードウェアエンコーダーがありません':'指定形式のエンコード・復号検査に失敗しました');
  }finally{await dir.delete(recursive:true);}
}
