import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Video-only AVI/MJPEG on the shared AVS decoder path. One frame in memory;
/// the seek index is compact (16 bytes/frame), bounded independently of media.
class JizuraAvi838 {
 JizuraAvi838(this.file,this.count,this.fps){
  if(count<1||count>86400||fps!=24)throw ArgumentError('JIZURA AVI limits');
  _riff=_start('RIFF');_tag('AVI ');
  final h=_start('LIST');_tag('hdrl');
  final v=_start('avih');for(final n in [1000000~/fps,0,0,16,count,0,1,0,1280,720,0,0,0,0]){_u32(n);}_end(v);
  final list=_start('LIST');_tag('strl');
  final stream=_start('strh');_tag('vids');_tag('MJPG');
  for(final n in [0,0,0,1,fps,0,count,0,0xffffffff,0]){_u32(n);}
  for(final n in [0,0,1280,720]){_u16(n);}_end(stream);
  final format=_start('strf');for(final n in [40,1280,720]){_u32(n);}_u16(1);_u16(24);_tag('MJPG');
  for(final n in [1280*720*3,0,0,0,0]){_u32(n);}_end(format);_end(list);_end(h);
  _movi=_start('LIST');_tag('movi');
 }
 final RandomAccessFile file;
 final int count,fps;
 final List<(int,int)> _idx=[];
 late final int _riff,_movi;
 void _tag(String tag)=>file.writeFromSync(ascii.encode(tag));
 void _u16(int i){final b=ByteData(2)..setUint16(0,i,Endian.little);file.writeFromSync(b.buffer.asUint8List());}
 void _u32(int i){final b=ByteData(4)..setUint32(0,i,Endian.little);file.writeFromSync(b.buffer.asUint8List());}
 int _start(String name){_tag(name);final p=file.positionSync();_u32(0);return p;}
 void _end(int p){final end=file.positionSync(),len=end-p-4;file.setPositionSync(p);_u32(len);file.setPositionSync(end);if(len.isOdd)file.writeByteSync(0);}
 Future<void> add(Uint8List jpeg)async{
  final size=jpeg.length,pos=file.positionSync();
  if(_idx.length>=count||size<4||size>4*1024*1024||pos+size>1024*1024*1024||
    jpeg[0]!=255||jpeg[1]!=216||jpeg[size-2]!=255||jpeg[size-1]!=217){throw StateError('JIZURA frame buffer limit');}
  _idx.add((pos-_movi-4,size));_tag('00dc');_u32(size);await file.writeFrom(jpeg);
  if(size.isOdd)file.writeByteSync(0);
 }
 void finish(){
  if(_idx.length!=count)throw StateError('Incomplete JIZURA motion');
  _end(_movi);final idx=_start('idx1');
  for(final (offset,size) in _idx){_tag('00dc');_u32(16);_u32(offset);_u32(size);}
  _end(idx);_end(_riff);file.flushSync();
 }
}

