import 'dart:typed_data';
import 'puppet_mesh_wire656.dart';

/// PMB2: PMB1 headers with an additional index count after the vertex count.
/// Each geometry contains unique XY/UV/opacity f32 tuples and u32 indices.
/// Deduplication uses the exact bytes sent to the GPU, preserving triangle order.
class PuppetMeshWire657 {
  static const maxBytes=8*1024*1024;
  static Uint8List? encode(int width,int height,List<Map<String,dynamic>> parts){
    if(width<320||width>1920||height<180||height>1080||width*9!=height*16||parts.length>256)return null;
    var size=16,total=0,maskCount=0;
    final geometries=<(List<List<double>>,List<int>)>[];
    final tmp=ByteData(20);
    bool geometry(dynamic v,{required bool empty}){
      if(v is! List<List<double>>||(!empty&&v.isEmpty)||v.length%3!=0)return false;
      total+=v.length;if(total>300000)return false;
      final unique=<List<double>>[],indices=<int>[];
      final map=<(int,int,int,int,int),int>{};
      for(final a in v){
        if(a.length!=5||!a.every((x)=>x.isFinite)||a[0].abs()>1e8||a[1].abs()>1e8||!a.skip(2).every((x)=>x>=0&&x<=1))return false;
        for(var i=0;i<5;i++){tmp.setFloat32(i*4,a[i],Endian.little);}
        final key=(tmp.getUint32(0,Endian.little),tmp.getUint32(4,Endian.little),tmp.getUint32(8,Endian.little),tmp.getUint32(12,Endian.little),tmp.getUint32(16,Endian.little));
        indices.add(map.putIfAbsent(key,(){unique.add(a);return unique.length-1;}));
      }
      size+=unique.length*20+indices.length*4;
      geometries.add((unique,indices));return size<=maxBytes;
    }
    for(final p in parts){
      final t=p['texture'],b=p['blend'],m=p['masks'];
      if(t is! int||t<=0||b is! int||!PuppetMeshWire656.blendIds.contains(b)||m is! List<Map<String,dynamic>>||m.length>32)return null;
      size+=24;if(!geometry(p['vertices'],empty:false))return null;
      for(final a in m){
        final t=a['texture'],mode=a['mode'],threshold=a['threshold'];
        if(++maskCount>256||(t!=null&&(t is! int||t<=0))||mode is! int||mode<0||mode>1||threshold is! double||!threshold.isFinite||threshold<0||threshold>1)return null;
        size+=28;if(!geometry(a['vertices'],empty:true))return null;
      }
    }
    if(size>maxBytes)return null;
    final data=ByteData(size);var offset=0,g=0;
    void u32(int v){data.setUint32(offset,v,Endian.little);offset+=4;}
    void u64(int v){data.setUint64(offset,v,Endian.little);offset+=8;}
    void f64(double v){data.setFloat64(offset,v,Endian.little);offset+=8;}
    void geometryData((List<List<double>>,List<int>) v){for(final a in v.$1){for(final x in a){data.setFloat32(offset,x,Endian.little);offset+=4;}}for(final i in v.$2){u32(i);}}
    u32(0x32424d50);u32(width);u32(height);u32(parts.length);
    for(final p in parts){
      final v=geometries[g++],m=p['masks'] as List<Map<String,dynamic>>;
      u64(p['texture'] as int);u32(v.$1.length);u32(v.$2.length);u32(m.length);u32(p['blend'] as int);geometryData(v);
      for(final a in m){final v=geometries[g++];u64((a['texture'] as int?)??0);u32(a['mode'] as int);u32(v.$1.length);u32(v.$2.length);f64(a['threshold'] as double);geometryData(v);}
    }
    assert(offset==size);return data.buffer.asUint8List();
  }
}
