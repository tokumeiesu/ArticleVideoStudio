import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import '../lib/daw_live_plugin.dart';
void main(){
 test('legacy effect packet exact little endian and partial block padding',(){
   final pcm=Uint8List(8);final input=ByteData.sublistView(pcm);input.setFloat32(0,.125,Endian.little);input.setFloat32(4,-.5,Endian.little);
   final packet=dawLiveEffectPacket(pcm,{42:.25}),view=ByteData.sublistView(packet);
   expect(packet.length,2068);expect(view.getUint32(0,Endian.little),1);expect(view.getFloat32(4,Endian.little),.125);expect(view.getFloat32(8,Endian.little),-.5);expect(packet.sublist(12,2052),everyElement(0));expect(view.getUint32(2052,Endian.little),0);expect(view.getUint32(2056,Endian.little),42);expect(view.getFloat64(2060,Endian.little),.25);
   expect(()=>dawLiveEffectPacket(Uint8List(9),{}),throwsFormatException);
   expect(()=>dawLiveEffectPacket(pcm,{42:double.nan}),throwsFormatException);
 });
 test('parameter metadata and session values bounded',(){
   final p=DawLiveParameter.fromJson({'id':42,'name':'gain','minimum':0,'maximum':1,'value':1,'stepped':false});
   final c=DawLiveInsert(python:'python',plugin:'gain.clap',name:'gain',parameters:[p]);expect(c.values,isEmpty);expect(c.value(p),1);c.setValue(p,.25);expect(c.values,{42:.25});expect(()=>c.setValue(p,1.1),throwsRangeError);
   expect(()=>DawLiveInsert(python:'python',plugin:'gain.clap',name:'gain',parameters:[p,p]),throwsFormatException);
 });
 test('automation absolute sample offsets, interpolation, and loop boundary',(){
   final p=DawLiveParameter.fromJson({'id':42,'name':'gain','minimum':0,'maximum':1,'value':1,'stepped':false});
   final c=DawFxCurve(p,'step',[const DawFxPoint(0,.25),const DawFxPoint(64,.5),const DawFxPoint(192,.75)]);
   final events=c.events(32,200);
   expect(events.map((e)=>e.offset),[0,32,160]);expect(events.map((e)=>e.value),[.25,.5,.75]);
   final loop=c.events(4790,100,cycle:4800);expect(loop.map((e)=>e.offset),[0,10,74]);expect(loop.map((e)=>e.value),[.75,.25,.5]);
   final linear=DawFxCurve(p,'linear',[const DawFxPoint(0,0),const DawFxPoint(128,1)]);
   expect(linear.at(64),.5);expect(linear.events(0,128).map((e)=>e.offset),[0,32,64,96]);
   final packet=dawLiveEventPacket(Uint8List(2048),events);final view=ByteData.sublistView(packet);
   expect(view.getUint32(0,Endian.little),3);expect(view.getUint32(2068,Endian.little),32);expect(view.getFloat64(2076,Endian.little),.5);
   expect(()=>DawFxCurve(p,'step',[const DawFxPoint(1,.5)]),throwsFormatException);
   expect(()=>DawFxCurve(p,'linear',[const DawFxPoint(0,0),const DawFxPoint(0,1)]),throwsFormatException);
 });
 test('opaque plugin state has bounded defensive copy',(){
   final bytes=Uint8List.fromList([1,2,3]);final c=DawLiveInsert(python:'python',plugin:'gain.clap',name:'gain',parameters:[],savedState:bytes);
   bytes[0]=8;final saved=c.savedState!;saved[1]=9;expect(c.savedState,[1,2,3]);
   expect(()=>DawLiveInsert(python:'python',plugin:'gain.clap',name:'gain',parameters:[],savedState:Uint8List(dawStateLimit+1)),throwsFormatException);
 });
 test('ordered lane chain bounds and unique session identities',(){
   DawLanePreviewInsert item(String lane)=>DawLanePreviewInsert(lane,DawLiveInsert(python:'python',plugin:'gain.clap',name:'gain',parameters:[]));
   final a=item('a');validateDawLaneChain([a,item('a'),item('b')]);
   expect(()=>validateDawLaneChain([a,a]),throwsStateError);
   expect(()=>validateDawLaneChain(List.generate(5,(_)=>item('a'))),throwsStateError);
   expect(()=>validateDawLaneChain(List.generate(9,(i)=>item('$i'))),throwsStateError);
   expect(()=>validateDawLaneChain(List.generate(17,(i)=>item('${i%5}'))),throwsStateError);
 });
}
