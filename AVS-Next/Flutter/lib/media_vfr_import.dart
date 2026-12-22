import 'dart:async';
import 'dart:convert';
import 'media_cancel455.dart';
import 'media_progress456.dart';
import 'dart:io';
import 'dart:typed_data';
import 'audio_jobs.dart';

// Foundation DesktopSequentialVideoFix39: one FFmpeg process, bounded image
// packets rather than individual seeks. Use showinfo's AVTB microsecond PTS
// and multipart JPEG's declared content length instead of a 30fps BMP grid.
// FFmpeg/ffprobe are resolved by the desktop adapter. No OS branch here.
List<String> vfrFrameArgs(String input,String output)=>[
  '-hide_banner','-loglevel','info','-nostats','-nostdin','-xerror','-n','-protocol_whitelist','file','-threads','2','-i',input,
  '-map','0:V:0','-an','-sn','-dn','-filter_threads','1','-vf','settb=AVTB,showinfo=checksum=0','-fps_mode','passthrough','-enc_time_base','1:1000000',
  '-c:v','mjpeg','-q:v','5','-pix_fmt','yuvj420p','-threads:v','1','-f','mpjpeg',output,
];
const _maxPacket=128*1024*1024;
final _frame=RegExp(r'\bn:\s*(\d+)\s+pts:\s*(-?\d+)\s+pts_time:.*?\bs:(\d+)x(\d+)\b');
final _duration=RegExp(r'\bduration:\s*(\d+)\b');
Uint8List _header(int width,int height,int fps,int scale,int count,bool audio,int duration){final b=ByteData(40);b.buffer.asUint8List().setRange(0,8,ascii.encode('AVSJ242\u0000'));for(final entry in [(8,width),(12,height),(16,fps),(20,scale),(24,count),(28,audio?1:0)]){b.setUint32(entry.$1,entry.$2,Endian.little);}b.setUint64(32,duration,Endian.little);return b.buffer.asUint8List();}
/// Returns null if the caller must use the existing CFR AVI fallback. The
/// original is never changed. Temporary files are removed even on a failed probe.
Future<File?> tryDesktopVfr(String ffmpeg,File original,Directory target,{MediaCancel455? cancel})async{
  cancel?.check();
  final progress=MediaProgressWriter456(cancel)..report('vfr');
  final probe=ffmpeg.replaceFirst(RegExp(r'ffmpeg(\.exe)?$',caseSensitive:false),'ffprobe'+(ffmpeg.toLowerCase().endsWith('.exe')?'.exe':''));
  if(probe==ffmpeg)return null;
  final parts=File('${target.path}/vfr-packets.tmp'),times=File('${target.path}/vfr-times.tmp'),spool=File('${target.path}/vfr-spool.tmp'),pcm=File('${target.path}/vfr-audio.wav'),dest=File('${target.path}/playable.avv');
  var success=false;Process? proc;Timer? watch;
  try{
    final info=await mediaProbe455(probe,['-v','error','-protocol_whitelist','file','-show_entries','format=duration:stream=codec_type,avg_frame_rate:stream_disposition=attached_pic','-of','json',original.path],cancel);
    if(info.exitCode!=0)return null;
    final meta=jsonDecode(info.stdout as String) as Map;final streams=(meta['streams'] as List).cast<Map>();
    final video=streams.firstWhere((s)=>s['codec_type']=='video'&&(s['disposition'] as Map?)?['attached_pic']!=1);
    final hasAudio=streams.any((s)=>s['codec_type']=='audio');final rate=(video['avg_frame_rate'] as String).split('/');
    final fps=int.parse(rate[0]),scale=int.parse(rate[1]);final seconds=double.parse((meta['format'] as Map)['duration'].toString());
    if(fps<=0||scale<=0||fps>0xffffffff||scale>0xffffffff||!seconds.isFinite||seconds<=0||seconds>3600000)return null;
    var duration=(seconds*1000000).ceil(),count=0,width=0,height=0,last=-1,invalid=false;
    final timestamps=times.openSync(mode:FileMode.write);final block=ByteData(65536);var used=0;
    try{
      final p=await Process.start(ffmpeg,vfrFrameArgs(original.path,parts.path),runInShell:false);proc=p;watch=watchMediaProcess455(p,cancel);
      final out=p.stdout.drain<void>();
      final err=p.stderr.transform(utf8.decoder).transform(const LineSplitter()).forEach((line){
        if(invalid||!line.contains('Parsed_showinfo_'))return;final m=_frame.firstMatch(line);if(m==null)return;
        final n=int.parse(m[1]!),pts=int.parse(m[2]!),w=int.parse(m[3]!),h=int.parse(m[4]!);
        if(n!=count||pts<0||pts<last||w<=0||h<=0||w*h>33554432||count>=0xffffffff||count>0&&(width!=w||height!=h)){invalid=true;p.kill();return;}
        width=w;height=h;last=pts;count++;progress.report('vfr',completed:pts,total:(seconds*1000000).ceil());block.setUint64(used,pts,Endian.little);used+=8;if(used==block.lengthInBytes){timestamps.writeFromSync(block.buffer.asUint8List());used=0;}
        final d=int.tryParse(_duration.firstMatch(line)?[1]??'')??0;final end=pts+(d>0?d:1);if(end>duration)duration=end;
      });
      // Await both pipes as well as exit so a write error kills the child.
      final results=await waitMediaProcess455(p,out,err);cancel?.check();if(results[0]!=0||invalid||count==0)return null;
    }finally{watch?.cancel();watch=null;proc?.kill();proc=null;try{if(used>0)timestamps.writeFromSync(block.buffer.asUint8List(0,used));}finally{timestamps.closeSync();}}
    final jpeg=parts.openSync(),pts=times.openSync(),sink=spool.openSync(mode:FileMode.write);final reader=MultipartReader456(jpeg);final timeReader=MultipartReader456(pts);
    try{
      sink.writeFromSync(_header(width,height,fps,scale,count,hasAudio,duration));
      progress.report('pack',total:count,force:true);for(var i=0;i<count;i++){cancel?.check();progress.report('pack',completed:i,total:count);
        if(reader.readLine()!='--ffmpeg'||reader.readLine().toLowerCase()!='content-type: image/jpeg')throw const FormatException('JPEG multipart boundary');
        final line=reader.readLine();if(!line.toLowerCase().startsWith('content-length: '))throw const FormatException('JPEG multipart length');final n=int.parse(line.substring(16));
        if(n<4||n>_maxPacket||reader.readLine().isNotEmpty)throw const FormatException('JPEG packet length');
        final t=timeReader.readExact(8),b=reader.readExact(n);if(t.length!=8||b.length!=n||b[0]!=255||b[1]!=216||b[n-2]!=255||b[n-1]!=217||reader.readLine().isNotEmpty)throw const FormatException('JPEG packet');
        final size=ByteData(4)..setUint32(0,n,Endian.little);sink.writeFromSync(t);sink.writeFromSync(size.buffer.asUint8List());sink.writeFromSync(b);
      }
      if(reader.readLine()!='--ffmpeg'||reader.readByte()!=-1||timeReader.readByte()!=-1)throw const FormatException('JPEG/PTS packet count mismatch');
    }finally{try{jpeg.closeSync();}finally{try{pts.closeSync();}finally{sink.closeSync();}}}
    // Free duplicate temporary JPEG packets before the final PCM append.
    await parts.delete();await times.delete();
    if(hasAudio){progress.report('audio');final result=await mediaProbe455(ffmpeg,['-hide_banner','-loglevel','error','-nostdin','-xerror','-n','-protocol_whitelist','file','-i',original.path,'-map','0:a:0','-vn','-sn','-dn','-af','aresample=async=1:first_pts=0','-c:a','pcm_s16le','-ar','48000','-ac','2','-rf64','auto','-f','wav',pcm.path],cancel);if(result.exitCode!=0)return null;}
    cancel?.check();progress.report('verify');await runAudioJob({'op':'mux_mobile_video','source':spool.path,'audio':hasAudio?pcm.path:null,'path':dest.path});
    cancel?.check();final checked=await runAudioJob({'op':'inspect_playable_media','path':dest.path});cancel?.check();if(checked['kind']!='video')return null;
    success=true;return dest;
  }catch(_){cancel?.check();return null;}finally{watch?.cancel();proc?.kill();for(final f in [parts,times,spool,pcm,if(!success)dest]){if(await f.exists())await f.delete();}}
}
