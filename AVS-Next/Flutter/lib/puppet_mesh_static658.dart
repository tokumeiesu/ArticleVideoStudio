import 'dart:typed_data';

/// Split a validated PMB2 packet into a canonical topology template and PMD3
/// dynamic fields. The template includes all draw/mask metadata, UVs and indices.
/// Exact byte comparison prevents stale topology on Z order, UV or mask edits.
class PuppetMeshStatic658 {
  final Uint8List topology;
  final Uint8List dynamicFields;
  final int width,height;
  PuppetMeshStatic658._(this.topology,this.dynamicFields,this.width,this.height);
  static PuppetMeshStatic658 split(Uint8List indexed){
    final topology=Uint8List.fromList(indexed), t=ByteData.sublistView(topology);
    final d=ByteData.sublistView(indexed), fields=Uint8List(indexed.length);
    var written=0;
    if(d.getUint32(0,Endian.little)!=0x32424d50)throw const FormatException('PMB2 expected');
    final width=d.getUint32(4,Endian.little),height=d.getUint32(8,Endian.little),parts=d.getUint32(12,Endian.little);
    t.setUint32(4,320,Endian.little);t.setUint32(8,180,Endian.little);
    var at=16;
    void geometry(int n,int k){
      for(var i=0;i<n;i++){
        // Copy exact Float32 bits rather than round-tripping via double.
        fields.setRange(written,written+8,indexed,at);
        fields.setRange(written+8,written+12,indexed,at+16);written+=12;
        t.setUint32(at,0,Endian.little);t.setUint32(at+4,0,Endian.little);t.setUint32(at+16,0,Endian.little);
        at+=20;
      }
      at+=k*4;
    }
    for(var i=0;i<parts;i++){
      final n=d.getUint32(at+8,Endian.little),k=d.getUint32(at+12,Endian.little),m=d.getUint32(at+16,Endian.little);
      at+=24;geometry(n,k);
      for(var j=0;j<m;j++){
        final n=d.getUint32(at+12,Endian.little),k=d.getUint32(at+16,Endian.little);
        at+=28;geometry(n,k);
      }
    }
    if(at!=indexed.length)throw const FormatException('PMB2 topology length');
    return PuppetMeshStatic658._(topology,Uint8List.sublistView(fields,0,written),width,height);
  }
  Uint8List packet(int token){
    final bytes=Uint8List(20+dynamicFields.length),d=ByteData.sublistView(bytes);
    d.setUint32(0,0x33444d50,Endian.little);d.setUint64(4,token,Endian.little);
    d.setUint32(12,width,Endian.little);d.setUint32(16,height,Endian.little);
    bytes.setAll(20,dynamicFields);return bytes;
  }
  static bool same(Uint8List? a,Uint8List b){
    if(a==null||a.length!=b.length)return false;
    for(var i=0;i<b.length;i++){if(a[i]!=b[i])return false;}return true;
  }
}

/// One bounded native topology lease per model. Release on edit/eviction.
class PuppetTopologyLease658 {
  Uint8List? template;
  int token=0;
  void clear(void Function(int) release){final old=token;token=0;template=null;if(old!=0)release(old);}
}
