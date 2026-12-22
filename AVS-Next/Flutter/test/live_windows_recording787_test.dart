import 'package:avs_next/live_output.dart';
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/live_recording.dart';
import 'package:avs_next/platform/live_encoder.dart';
void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  final exe=Platform.environment['AVS_FFMPEG'];
  if(exe==null||!Platform.isWindows){test('Windows hardware recording with explicit FFmpeg',(){},skip:'Set AVS_FFMPEG on a Windows GPU test host');return;}
  List<String> atoms(File file){
    final data=ByteData.sublistView(file.readAsBytesSync());
    int i=0;final names=<String>[];
    while(i+8<=data.lengthInBytes){
      int length=data.getUint32(i);if(length==1)length=data.getUint64(i+8);
      if(length==0)length=data.lengthInBytes-i;
      if(length<8||i+length>data.lengthInBytes)throw StateError('invalid MP4');
      names.add(String.fromCharCodes(List.generate(4,(n)=>data.getUint8(i+4+n))));i+=length;
    }
    return names;
  }
  Future<void> decoded(File file)async{
    await verifyFinalHybrid(file);
    final names=atoms(file);
    expect(names.indexOf('moov'),lessThan(names.indexOf('mdat')));
    expect(names,isNot(contains('moof')));
    final r=await Process.run(exe,['-hide_banner','-nostdin','-v','error','-xerror','-i',file.path,'-map','0:v:0','-map','0:a:0','-f','null','-']);
    expect(r.exitCode,0,reason:'${r.stderr}');
  }
  for (final hevc in [true,false]){
    test('public offline recording completes a faststart MP4: HEVC=$hevc',()async{
      final dir=await Directory.systemTemp.createTemp('avs-qa787-');
      final file=File('${dir.path}/out.mp4');final stop=LiveOutputStop();Timer? timer;
      try{
        final result=await recordLiveOutput([],{'nodes':[]},48000,()=>true,file,hevc:hevc,stop:stop,desktopHybrid:false,encoderMode:LiveEncoderMode.hardware,
          settings:LiveRecordSettings.tryCreate(640,360,30,2200,manual:true)!,
          onEncoder:(_){timer=Timer(const Duration(seconds:2),stop.request);});
        expect(result.audioFrames,greaterThan(0));
        await decoded(file);
        final length=await file.length();
        await expectLater(recordLiveOutput([],{'nodes':[]},48000,()=>true,file,hevc:hevc,stop:stop,desktopHybrid:false),throwsStateError);
        expect(await file.length(),length);
      }finally{timer?.cancel();await dir.delete(recursive:true);}
    },timeout:const Timeout(Duration(seconds:40)));
    test('production same-encoder local tee produces faststart MP4 and decoded FLV: HEVC=$hevc',()async{
      final dir=await Directory.systemTemp.createTemp('avs-qa787-tee-');
      final mp4=File('${dir.path}/out.mp4');final flv=File('${dir.path}/out.flv');
      final t=LiveStreamTarget(key:'avs-local-test-no-network',height:360,bitrate:2000,hevc:hevc);
      try{
        final plan=await selectLiveEncoder(exe:exe,hevc:hevc,mode:LiveEncoderMode.hardware,width:640,height:360,fps:30,streaming:true,current:()=>true,outputOptions:t.outputOptions,dualOutputArgs:(p,a,b)=>t.dualOutputOptions(p,a,b,hybrid:false,localProbe:true));
        final r=await Process.run(exe,['-hide_banner','-loglevel','error','-nostdin','-xerror',...plan.inputOptions,'-f','lavfi','-i','testsrc2=s=640x360:r=30','-f','lavfi','-i','sine=frequency=440:sample_rate=48000','-map','0:v:0','-map','1:a:0','-t','1',...t.dualOutputOptions(plan,mp4.path,flv.path,hybrid:false,localProbe:true)]);
        expect(r.exitCode,0,reason:'${r.stderr}');
        await decoded(mp4);
        final f=await Process.run(exe,['-hide_banner','-nostdin','-v','error','-xerror','-i',flv.path,'-map','0:v:0','-map','0:a:0','-f','null','-']);
        expect(f.exitCode,0,reason:'${f.stderr}');
      }finally{await dir.delete(recursive:true);}
    },timeout:const Timeout(Duration(seconds:40)));
  }
}


