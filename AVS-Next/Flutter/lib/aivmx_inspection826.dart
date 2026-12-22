import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'package:crypto/crypto.dart';

typedef AivmxInfo826 = ({String name, String license, String architecture,
    String digest, int? sampleRate, int bytes});

// ModelProto metadata fields are read without instantiating an ONNX session.
// Seek over tensor data; do not deserialize its graph, custom ops or portraits.
Future<AivmxInfo826> inspectAivmx826(File file) =>
    Isolate.run(() => _inspect(file.path));
AivmxInfo826 _inspect(String path) {
  if(FileSystemEntity.typeSync(path,followLinks:false)!=FileSystemEntityType.file) {
    throw const FormatException('AIVMX: expected a regular file');
  }
  final f=File(path).openSync(), size=f.lengthSync();
  Never invalid()=>throw const FormatException('AIVMX: invalid or oversized metadata');
  int v(int end) {
    var out=0;
    for(var i=0;i<10;i++){
      if(f.positionSync()>=end)invalid();
      final byte=f.readByteSync();
      if(byte<0||(i==9&&byte>1))invalid();
      out|=(byte&127)<<(i*7);
      if(byte<128)return out;
    }
    invalid();
  }
  Iterable<(int,int,int)> fields(int end) sync* {
    var count=0;
    while(f.positionSync()<end) {
      if(++count>100000)invalid();
      final tag=v(end), key=tag>>3, wire=tag&7;
      if(key<1||key>536870911)invalid();
      final n=switch(wire) {0=>null,1=>8,2=>v(end),5=>4,_=>invalid()};
      if(n==null){v(end);continue;}
      final start=f.positionSync();
      if(n<0||n>end-start)invalid();
      final stop=start+n;
      if(wire==2)yield (key,start,stop);
      f.setPositionSync(stop);
    }
  }
  String get(int a,int b){f.setPositionSync(a);final raw=f.readSync(b-a);
    if(raw.length!=b-a)invalid();return utf8.decode(raw);}
  try {
    if(size<32)invalid();
    final metadata=<String,String>{},seen=<String>{};
    var total=0, graph=false;
    for(final (key,start,end) in fields(size)) {
      if(key==7&&end>start)graph=true;
      if(key!=14)continue;
      total+=end-start;
      if(total>8*1024*1024)invalid();
      final pair=<(int,int)?>[null,null];
      for(final (k,a,b) in fields(end)) {
        if(k<1||k>2||pair[k-1]!=null)invalid();
        pair[k-1]=(a,b);
      }
      final id=pair[0], value=pair[1];
      if(id==null||value==null||id.$2<=id.$1||id.$2-id.$1>1024)invalid();
      final name=get(id.$1,id.$2);
      if(!seen.add(name)||seen.length>128)invalid();
      if(name=='aivm_manifest'||name=='aivm_hyper_parameters'){
        if(name=='aivm_hyper_parameters'&&value.$2-value.$1>1024*1024)invalid();
        metadata[name]=get(value.$1,value.$2);
      }
    }
    if(!graph||metadata['aivm_manifest']==null)invalid();
    final manifest=jsonDecode(metadata['aivm_manifest']!);
    if(manifest is! Map||manifest['model_format']!='ONNX')invalid();
    final name=manifest['name'], license=manifest['license']??'';
    final architecture=manifest['model_architecture'];
    if(name is! String||name.trim().isEmpty||name.runes.length>80||
       license is! String||license.runes.length>16000||
       architecture is! String||architecture.isEmpty||architecture.length>128)invalid();
    final h=metadata['aivm_hyper_parameters'];
    final params=h==null?null:jsonDecode(h), data=params is Map?params['data']:null;
    final rate=data is Map?data['sampling_rate']:null;
    final capture=_AivmxDigest826(), hash=sha256.startChunkedConversion(capture);
    f.setPositionSync(0);var left=size;
    while(left>0) {
      final block=f.readSync(left>1048576?1048576:left);
      if(block.isEmpty)invalid();
      left-=block.length;hash.add(block);
    }
    if(f.lengthSync()!=size)invalid();
    hash.close();
    return (name:name,license:license,architecture:architecture,digest:capture.value.toString(),
        sampleRate:rate is int&&rate>=8000&&rate<=192000?rate:null,bytes:size);
  } finally {f.closeSync();}
}
class _AivmxDigest826 implements Sink<Digest> {
  late Digest value;
  @override void add(Digest data)=>value=data;
  @override void close(){}
}
