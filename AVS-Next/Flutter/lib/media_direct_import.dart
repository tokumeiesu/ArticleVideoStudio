import 'dart:async';
import 'dart:convert';
import 'media_cancel455.dart';
import 'media_progress456.dart';
import 'dart:io';
import 'dart:typed_data';
import 'audio_jobs.dart';

// Port of DesktopSequentialVideoFix39. Index actual decoder output timestamps
// without producing JPEGs. PCM stays paged by the existing common Core.
Future<File?> tryDesktopDirect(String ffmpeg,File original,Directory target,{MediaCancel455? cancel})async{
  cancel?.check();
  final progress=MediaProgressWriter456(cancel)..report('direct');
  final probe=ffmpeg.replaceFirst(RegExp(r'ffmpeg(\.exe)?$',caseSensitive:false),'ffprobe'+(ffmpeg.toLowerCase().endsWith('.exe')?'.exe':''));
  if(probe==ffmpeg)return null;
  final pcm=File('${target.path}/direct-pcm.tmp'),dest=File('${target.path}/playable.avd');
  final path=utf8.encode(original.absolute.path);if(path.isEmpty||path.length>32768)return null;
  Process? process;Timer? watch;RandomAccessFile? output;var success=false;
  try{
    final stamp=await original.stat();
    final info=await mediaProbe455(probe,['-v','error','-protocol_whitelist','file','-show_entries','format=duration:stream=codec_type,avg_frame_rate,color_transfer,color_primaries,color_space,color_range:stream_disposition=attached_pic','-of','json',original.path],cancel);
    if(info.exitCode!=0)return null;
    final meta=jsonDecode(info.stdout as String) as Map,streams=(meta['streams'] as List).cast<Map>();
    final video=streams.firstWhere((s)=>s['codec_type']=='video'&&(s['disposition'] as Map?)?['attached_pic']!=1);
    final hdr=const {'smpte2084','arib-std-b67'}.contains(video['color_transfer'])&&video['color_primaries']=='bt2020'&&const {'bt2020nc','bt2020c'}.contains(video['color_space']);
    final has=streams.any((s)=>s['codec_type']=='audio'),rate=(video['avg_frame_rate'] as String).split('/');
    final fps=int.parse(rate[0]),scale=int.parse(rate[1]),seconds=double.parse((meta['format'] as Map)['duration'].toString());
    if(fps<=0||scale<=0||fps>0xffffffff||scale>0xffffffff||!seconds.isFinite||seconds<=0||seconds>3600000)return null;
    var count=0,w=0,h=0,last=-1,duration=(seconds*1000000).ceil(),bad=false;
    final pattern=RegExp(r'\bn:\s*(\d+)\s+pts:\s*(-?\d+)\s+pts_time:.*?\bs:(\d+)x(\d+)\b'),durationPattern=RegExp(r'\bduration:\s*(\d+)\b');
    final index=dest.openSync(mode:FileMode.write);output=index;
    index.writeFromSync(Uint8List(64));index.writeFromSync(path);
    final block=ByteData(65536);var used=0;
    try{
      final p=await Process.start(ffmpeg,['-nostdin','-nostats','-v','info','-xerror','-n','-protocol_whitelist','file','-threads','4','-i',original.path,'-map','0:V:0','-an','-sn','-dn','-filter_threads','1','-vf','settb=AVTB,showinfo=checksum=0','-fps_mode','passthrough','-f','null','-',if(has)...['-map','0:a:0','-vn','-sn','-dn','-af','aresample=48000:async=1:first_pts=0','-ar','48000','-ac','2','-c:a','pcm_s16le','-f','s16le',pcm.path]],runInShell:false);process=p;watch=watchMediaProcess455(p,cancel);
      final out=p.stdout.drain<void>(),err=p.stderr.transform(utf8.decoder).transform(const LineSplitter()).forEach((line){
        if(bad||!line.contains('Parsed_showinfo_'))return;final m=pattern.firstMatch(line);if(m==null)return;
        final n=int.parse(m[1]!),t=int.parse(m[2]!),width=int.parse(m[3]!),height=int.parse(m[4]!);
        if(n!=count||t<0||t<last||width<=0||height<=0||width*height>33554432||count>=0xffffffff||count>0&&(w!=width||h!=height)){bad=true;p.kill();return;}
        w=width;h=height;last=t;count++;progress.report('direct',completed:t,total:(seconds*1000000).ceil());block.setUint64(used,t,Endian.little);used+=8;if(used==block.lengthInBytes){index.writeFromSync(block.buffer.asUint8List());used=0;}
        final d=int.tryParse(durationPattern.firstMatch(line)?[1]??'')??0;if(t+(d>0?d:1)>duration)duration=t+(d>0?d:1);
      });
      final r=await waitMediaProcess455(p,out,err);cancel?.check();if(r[0]!=0||bad||count==0||duration>3600000000000)return null;
    }finally{watch?.cancel();watch=null;process?.kill();process=null;if(used>0)index.writeFromSync(block.buffer.asUint8List(0,used));}
    final pcmBytes=has?((duration*48000+999999)~/1000000)*4:0;
    if(has&&(!await pcm.exists()||(await pcm.length())%4!=0))return null;
    final header=ByteData(64);header.buffer.asUint8List().setRange(0,8,ascii.encode('AVSD244\u0000'));
    for(final e in [(8,w),(12,h),(16,fps),(20,scale),(24,count),(28,has?1:0),(56,path.length)]){header.setUint32(e.$1,e.$2,Endian.little);}
    header.setUint32(60,hdr?3:0,Endian.little);
    header.setUint64(32,duration,Endian.little);header.setUint64(40,stamp.size,Endian.little);header.setUint64(48,stamp.modified.millisecondsSinceEpoch,Endian.little);
    final sink=index;
    try{
      final end=sink.positionSync();if(end!=64+path.length+count*8)throw const FormatException('AVD timestamp size');
      sink.setPositionSync(0);sink.writeFromSync(header.buffer.asUint8List());sink.setPositionSync(end);
      if(has){final f=pcm.openSync();try{final buffer=Uint8List(1024*1024);var remaining=pcmBytes;var eof=false;progress.report('pcm',total:pcmBytes,force:true);while(remaining>0){cancel?.check();final n=remaining<buffer.length?remaining:buffer.length;final got=eof?0:f.readIntoSync(buffer,0,n);if(got%4!=0)throw const FormatException('PCM alignment');if(got==0){if(!eof){buffer.fillRange(0,buffer.length,0);eof=true;}sink.writeFromSync(buffer,0,n);remaining-=n;}else{sink.writeFromSync(buffer,0,got);remaining-=got;}progress.report('pcm',completed:pcmBytes-remaining,total:pcmBytes);}}finally{f.closeSync();}}
    }finally{output=null;sink.closeSync();}
    final after=await original.stat();if(after.size!=stamp.size||after.modified!=stamp.modified)return null;
    cancel?.check();progress.report('verify');final checked=await runAudioJob({'op':'inspect_playable_media','path':dest.path});cancel?.check();if(checked['kind']!='video')return null;
    success=true;return dest;
  }catch(_){cancel?.check();return null;}finally{watch?.cancel();process?.kill();try{output?.closeSync();}catch(_){/* cleanup below */}for(final f in [pcm,if(!success)dest]){if(await f.exists())await f.delete();}}
}
