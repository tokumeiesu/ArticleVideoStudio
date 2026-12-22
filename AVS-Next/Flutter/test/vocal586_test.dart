import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import '../lib/vocal_segments586.dart';
import '../lib/voice_score295.dart';
import '../lib/daw_runtime.dart';
Map<String,dynamic> fixture(int count,{int gap=480})=>{'ppq':480,'end':count*gap+480,'tempos':[{'tick':0,'us':500000}],'notes':[for(var i=0;i<count;i++){'start':i*gap,'length':120,'track':0,'channel':0,'velocity':90,'pitch':60,'lyric':'あ'}]};
void main(){
 test('segments preserve absolute clock and bound individual engine calls',(){final parts=splitVocalScore586(fixture(260),0,0);expect(parts.length,greaterThan(4));expect(parts.expand((p)=>p.score.notes.map((n)=>p.offset+n.start)).toList(),List.generate(260,(i)=>i*480));for(final p in parts){p.score.validate();expect(p.score.ticks,lessThanOrEqualTo(28800));}});
 test('chunk assembly keeps absolute silence and verified PCM',()async{final s=fixture(2,gap:48000),parts=splitVocalScore586(s,0,0);expect(parts.length,2);final progress=<int>[];final wave=await renderVocalSegments586(parts,(p,_)async{final pcm=Uint8List(p.ticks*50);for(final n in p.notes){pcm.fillRange(n.start*50,(n.start+n.length)*50,1);}return voiceScoreWave(pcm);},(){},(a,b)=>progress.add(a));expect(wave[44],1);expect(wave[44+120*50],0);expect(wave[44+48000*50],1);expect(progress.last,2);});
 test('mono PCM becomes identical stereo channels for freeze',(){final mono=voiceScoreWave(Uint8List.fromList([1,0,254,255]));final wave=padVocalWave585(mono,.1,forceStereo:true);final b=ByteData.sublistView(wave);expect(b.getUint16(22,Endian.little),2);expect(b.getUint16(32,Endian.little),4);expect(wave.sublist(44,52),[1,0,1,0,254,255,254,255]);});
 test('invalid overlap or excessive duration is rejected before inference',(){final s=fixture(2);(s['notes'] as List)[1]['start']=60;expect(()=>splitVocalScore586(s,0,0),throwsFormatException);expect(()=>splitVocalScore586(fixture(2,gap:96000),0,0),throwsFormatException);});
}
