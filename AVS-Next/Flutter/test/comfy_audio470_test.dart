import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/generation_analysis.dart';
import 'package:avs_next/workflow_canvas435.dart';
Uint8List wave(){final b=Uint8List(48),d=ByteData.sublistView(b);void tag(int i,String text)=>b.setRange(i,i+4,text.codeUnits);tag(0,'RIFF');tag(8,'WAVE');tag(12,'fmt ');tag(36,'data');d.setUint32(4,40,Endian.little);d.setUint32(16,16,Endian.little);d.setUint16(20,1,Endian.little);d.setUint16(22,2,Endian.little);d.setUint32(24,24000,Endian.little);d.setUint32(28,96000,Endian.little);d.setUint16(32,4,Endian.little);d.setUint16(34,16,Endian.little);d.setUint32(40,4,Endian.little);return b;}
void main(){
 test('canonical PCM receipt rejects altered header',(){final b=wave();expect(GeneratedAudio470.checked(b,'id','audio',24000,2,1).seconds,1/24000);for(final offset in [0,4,8,12,16,20,22,24,28,32,34,36,40]){final changed=Uint8List.fromList(b);changed[offset]^=1;expect(()=>GeneratedAudio470.checked(changed,'id','audio',24000,2,1),throwsFormatException);}});
 test('AUDIO typed port is distinct from IMAGE',(){final cat=parseCatalog467([{'name':'Source470','inputs':[],'outputs':['AUDIO']},{'name':'Filter470','inputs':[{'name':'audio','kind':'AUDIO','required':true,'default':null}],'outputs':['AUDIO']}]);final g=<String,dynamic>{'a':{'class_type':'Source470','inputs':{}},'b':{'class_type':'Filter470','inputs':{'audio':['a',0]}},'s':{'class_type':'SaveAudio','inputs':{'audio':['b',0],'filename_prefix':'AVS'}}};checkGraph435(g,cat);expect(graphOutputs450(g,'a',cat),['AUDIO']);expect(defaults467('Filter470',cat),{'audio':null});expect(compatible467('IMAGE','AUDIO'),false);});
}
