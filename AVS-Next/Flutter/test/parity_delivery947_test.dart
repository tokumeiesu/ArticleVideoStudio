import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:avs_next/comfy_portable758.dart';
import 'package:avs_next/media_mp4_export.dart';
import 'package:avs_next/mesh_texture.dart';
import 'package:avs_next/workflow_canvas435.dart';
import 'package:flutter_test/flutter_test.dart';

List<int> box(String name,List<int> body,{bool large=false,bool toEnd=false}){
  final head=ByteData(large?16:8)
    ..setUint32(0,large?1:toEnd?0:8+body.length);
  if(large)head.setUint64(8,16+body.length);
  return [...head.buffer.asUint8List().take(4),...ascii.encode(name),
    if(large)...head.buffer.asUint8List().skip(8),...body];
}
Map<String,Object> node(String name,Map<String,Object> inputs)=>{'class_type':name,'inputs':inputs};
Map<String,dynamic> graph947({bool rgba=true,int x=1})=>{'op':'portable_graph758','images':{},'workflow':{
 '1':node('EmptyImage',{'width':3,'height':2,'batch_size':1,'color':0xff0000}),
 if(rgba)'2':node('SolidMask',{'width':3,'height':2,'value':0.25}),
 if(rgba)'3':node('JoinImageWithAlpha',{'image':['1',0],'alpha':['2',0]}),
 '4':node('ImageToMask',{'image':[rgba?'3':'1',0],'channel':'alpha'}),
 '5':node('CropMask',{'mask':['4',0],'x':x,'y':1,'width':999,'height':999}),
 '6':node('MaskToImage',{'mask':['5',0]}),
 '7':node('PreviewImage',{'images':['6',0]}),
}};
void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Comfy Join opacity, alpha channel, and clipped CropMask execute in portable renderer',()async{
    final request=graph947();
    expect(portableComfyGraph758(request['workflow']),true);
    expect(outputs435['CropMask'],['MASK']);
    final row=(runPortableComfy758(request)['outputs'] as List).single as Map;
    expect((row['width'],row['height']),(2,1));
    final image=await MeshTexture.fromEncoded(base64Decode(row['png'] as String));
    expect(image.rgbHex,'bfbfbfbfbfbf');
  });
  test('portable alpha refuses RGB inputs and rejects empty crops',(){
    expect(()=>runPortableComfy758(graph947(rgba:false)),throwsFormatException);
    expect(()=>runPortableComfy758(graph947(x:3)),throwsFormatException);
  });
  test('MP4 recognises both encoder box orders, 64-bit box lengths and EOF payload',()async{
    final d=await Directory.systemTemp.createTemp('avs-mp4-947'); addTearDown(()=>d.delete(recursive:true));
    final f=File('${d.path}/video.mp4');
    final ftyp=box('ftyp',[...ascii.encode('isom'),0,0,0,0]);
    final moov=box('moov',box('free',[]));
    final mdat=box('mdat',[11,22,33],large:true);
    await f.writeAsBytes([...ftyp,...mdat,...moov]);await verifyMp4Container947(f);
    await f.writeAsBytes([...ftyp,...moov,...box('mdat',[44,55],toEnd:true)]);await verifyMp4Container947(f);
    for(final bad in [ftyp,[...ftyp,...moov,...mdat.take(mdat.length-1)],[...ftyp,...box('mdat',[1])],[...ftyp,...moov,...box('mdat',[])]]){
      await f.writeAsBytes(bad);
      await expectLater(verifyMp4Container947(f),throwsFormatException);
    }
  });
}
