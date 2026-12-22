import 'dart:ffi';
import 'dart:typed_data';
import 'package:ffi/ffi.dart';
import 'platform/native_library.dart';

class Inp2Bc7Info739 {
  const Inp2Bc7Info739(this.width,this.height,this.dataOffset,this.topLevelBytes,this.rgbaBytes,this.mipCount,this.srgb);
  final int width,height,dataOffset,topLevelBytes,rgbaBytes,mipCount;
  final bool srgb;
}

/// INP2 declares BC7 as an opaque texture blob and does not carry dimensions
/// in TEX_SECT. Preview therefore accepts self-describing DX10 DDS payloads;
/// it never guesses dimensions from the compressed byte count.
class Inp2Bc7Preview739 {
  static const maxDimension=4096,maxRgbaBytes=128*1024*1024,maxCompressedBytes=128*1024*1024;
  static int _u32(Uint8List bytes,int offset){
    if(offset<0||offset+4>bytes.length)throw const FormatException('BC7 DDS header truncated');
    return ByteData.sublistView(bytes,offset,offset+4).getUint32(0,Endian.little);
  }
  static Inp2Bc7Info739 inspect(Uint8List bytes){
    if(bytes.length<148||bytes.length>maxCompressedBytes)throw const FormatException('BC7 DDS size outside limits');
    if(bytes[0]!=0x44||bytes[1]!=0x44||bytes[2]!=0x53||bytes[3]!=0x20)throw const FormatException('BC7 preview requires a DX10 DDS header');
    if(_u32(bytes,4)!=124)throw const FormatException('BC7 DDS header size');
    final flags=_u32(bytes,8),height=_u32(bytes,12),width=_u32(bytes,16),depth=_u32(bytes,24),mips=_u32(bytes,28).clamp(1,16).toInt();
    if((flags&0x1007)!=0x1007||width<1||height<1||width>maxDimension||height>maxDimension||depth>1||_u32(bytes,28)>16)throw const FormatException('BC7 DDS dimensions or required flags');
    if(_u32(bytes,76)!=32||(_u32(bytes,80)&4)==0||bytes[84]!=0x44||bytes[85]!=0x58||bytes[86]!=0x31||bytes[87]!=0x30)throw const FormatException('BC7 DDS pixel format must be DX10');
    final dxgi=_u32(bytes,128),dimension=_u32(bytes,132),misc=_u32(bytes,136),arraySize=_u32(bytes,140);
    if(dxgi!=98&&dxgi!=99)throw const FormatException('DDS DXGI format is not BC7 UNORM/SRGB');
    if(dimension!=3||(misc&4)!=0||arraySize!=1)throw const FormatException('BC7 DDS must be a single non-cubemap 2D texture');
    var w=width,h=height,total=0,top=0;
    for(var level=0;level<mips;level++){
      final size=((w+3)~/4)*((h+3)~/4)*16;
      if(level==0)top=size;total+=size;w=(w~/2).clamp(1,1<<30).toInt();h=(h~/2).clamp(1,1<<30).toInt();
    }
    final rgba=width*height*4;
    if(rgba>maxRgbaBytes||total>maxCompressedBytes||148+total>bytes.length)throw const FormatException('BC7 DDS payload truncated or exceeds preview budget');
    final linear=_u32(bytes,20);if(linear!=0&&linear<top)throw const FormatException('BC7 DDS linear size is smaller than top mip');
    return Inp2Bc7Info739(width,height,148,top,rgba,mips,dxgi==99);
  }
  static List<Object> decodeForIsolate(Uint8List bytes){
    final info=inspect(bytes),source=calloc<Uint8>(bytes.length),output=calloc<Uint8>(info.rgbaBytes);
    try{
      source.asTypedList(bytes.length).setAll(0,bytes);
      final decode=openNativeLibrary().lookupFunction<
        Int32 Function(Pointer<Uint8>,Uint32,Uint32,Uint32,Pointer<Uint8>,Uint32),
        int Function(Pointer<Uint8>,int,int,int,Pointer<Uint8>,int)
      >('avs_next_inp2_bc7_decode');
      final status=decode(source,bytes.length,info.width,info.height,output,info.rgbaBytes);
      if(status!=0)throw FormatException('BC7 native decode failed ($status)');
      return <Object>[info.width,info.height,Uint8List.fromList(output.asTypedList(info.rgbaBytes))];
    }finally{calloc.free(source);calloc.free(output);}
  }
}
