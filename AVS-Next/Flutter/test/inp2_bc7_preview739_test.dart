import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import '../lib/inp2_bc7_preview739.dart';

Uint8List dds(int width,int height,{int format=98,int mipCount=1,int arraySize=1,int misc=0}){
  final blocks=((width+3)~/4)*((height+3)~/4);var total=0,w=width,h=height;for(var level=0;level<mipCount;level++){total+=((w+3)~/4)*((h+3)~/4)*16;w=(w~/2).clamp(1,1<<30).toInt();h=(h~/2).clamp(1,1<<30).toInt();}final out=Uint8List(148+total);final d=ByteData.sublistView(out);
  out.setRange(0,4,[0x44,0x44,0x53,0x20]);
  void put(int offset,int value)=>d.setUint32(offset,value,Endian.little);
  put(4,124);put(8,0x81007);put(12,height);put(16,width);put(20,blocks*16);put(24,0);put(28,mipCount);
  put(76,32);put(80,4);out.setRange(84,88,[0x44,0x58,0x31,0x30]);put(108,0x1000);
  put(128,format);put(132,3);put(136,misc);put(140,arraySize);put(144,0);
  for(var i=148;i<out.length;i+=16)out[i]=0x40;
  return out;
}
void main(){
  test('reads self-describing BC7 DX10 DDS dimensions',(){final i=Inp2Bc7Preview739.inspect(dds(4,4));expect(i.width,4);expect(i.height,4);expect(i.topLevelBytes,16);expect(i.rgbaBytes,64);expect(i.srgb,false);});
  test('crops partial 4x4 blocks and accepts mip chains',(){final i=Inp2Bc7Preview739.inspect(dds(5,3,mipCount:2));expect(i.width,5);expect(i.height,3);expect(i.topLevelBytes,32);expect(i.mipCount,2);});
  test('recognizes BC7 sRGB',(){expect(Inp2Bc7Preview739.inspect(dds(4,4,format:99)).srgb,true);});
  test('rejects non-BC7, arrays, cubes, and raw blocks without dimensions',(){expect(()=>Inp2Bc7Preview739.inspect(dds(4,4,format:71)),throwsFormatException);expect(()=>Inp2Bc7Preview739.inspect(dds(4,4,arraySize:2)),throwsFormatException);expect(()=>Inp2Bc7Preview739.inspect(dds(4,4,misc:4)),throwsFormatException);expect(()=>Inp2Bc7Preview739.inspect(Uint8List(16)),throwsFormatException);});
  test('rejects truncated block payload and oversized dimensions',(){final b=dds(4,4);expect(()=>Inp2Bc7Preview739.inspect(Uint8List.fromList(b.sublist(0,b.length-1))),throwsFormatException);expect(()=>Inp2Bc7Preview739.inspect(dds(8192,4)),throwsFormatException);});
}
