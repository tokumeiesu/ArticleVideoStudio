import 'dart:typed_data';

/// Internal little-endian PMB1 packet. Not an INP file format.
/// Header: magic, width, height, part count (4 bytes each).
/// Part: texture u64, vertex count u32, mask count u32, blend u32.
/// Mask: texture u64 (0 = solid), mode u32, vertex count u32, threshold f64.
/// Vertices are five f32s in XY/UV/opacity order, expanded triangles.
class PuppetMeshWire656 {
  static const blendIds=<int>{0,1,2,3,4,5,6,9,10,11,12,13};
  static const maxBytes=6*1024*1024+16*1024;
  static Uint8List? encode(int width,int height,List<Map<String,dynamic>> parts){
    if(width<320||width>1920||height<180||height>1080||width*9!=height*16||parts.length>256)return null;
    var size=16,total=0,maskCount=0;
    bool geometry(dynamic v,{required bool empty}){
      if(v is! List<List<double>>||(!empty&&v.isEmpty)||v.length%3!=0)return false;
      total+=v.length;size+=v.length*20;
      if(total>300000||size>maxBytes)return false;
      return v.every((a)=>a.length==5&&a.every((x)=>x.isFinite)&&a[0].abs()<=1e8&&a[1].abs()<=1e8&&a.skip(2).every((x)=>x>=0&&x<=1));
    }
    for(final p in parts){
      final t=p['texture'],b=p['blend'],m=p['masks'];
      if(t is! int||t<=0||b is! int||!blendIds.contains(b)||m is! List<Map<String,dynamic>>||m.length>32)return null;
      size+=20;if(!geometry(p['vertices'],empty:false))return null;
      for(final a in m){
        final t=a['texture'],mode=a['mode'],threshold=a['threshold'];
        if(++maskCount>256||(t!=null&&(t is! int||t<=0))||mode is! int||mode<0||mode>1||threshold is! double||!threshold.isFinite||threshold<0||threshold>1)return null;
        size+=24;if(!geometry(a['vertices'],empty:true))return null;
      }
    }
    if(size>maxBytes)return null;
    final data=ByteData(size);var offset=0;
    void u32(int v){data.setUint32(offset,v,Endian.little);offset+=4;}
    void u64(int v){data.setUint64(offset,v,Endian.little);offset+=8;}
    void f64(double v){data.setFloat64(offset,v,Endian.little);offset+=8;}
    void vertices(List<List<double>> v){for(final a in v){for(final x in a){data.setFloat32(offset,x,Endian.little);offset+=4;}}}
    u32(0x31424d50);u32(width);u32(height);u32(parts.length);
    for(final p in parts){
      final v=p['vertices'] as List<List<double>>,m=p['masks'] as List<Map<String,dynamic>>;
      u64(p['texture'] as int);u32(v.length);u32(m.length);u32(p['blend'] as int);vertices(v);
      for(final a in m){final v=a['vertices'] as List<List<double>>;u64((a['texture'] as int?) ?? 0);u32(a['mode'] as int);u32(v.length);f64(a['threshold'] as double);vertices(v);}
    }
    assert(offset==size);
    return data.buffer.asUint8List();
  }
}
