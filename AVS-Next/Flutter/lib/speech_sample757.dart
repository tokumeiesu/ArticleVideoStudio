import 'dart:typed_data';
import 'generation_analysis.dart';

/// Canonicalise the short verification WAV for the same player on every OS.
/// This is a local provider output check, not a project import or a transcoder.
GeneratedAudio470 checkedSpeechSample757(Uint8List input,String provider){
  Never never()=>throw const FormatException('試し生成の音声が不正です（無音、未対応形式、または破損）');
  if(input.length<44||input.length>4*1024*1024)never();
  final src=ByteData.sublistView(input);
  int u16(int i)=>src.getUint16(i,Endian.little);
  int u32(int i)=>src.getUint32(i,Endian.little);
  String tag(int i)=>String.fromCharCodes(Uint8List.sublistView(input,i,i+4));
  if(tag(0)!='RIFF'||tag(8)!='WAVE'||u32(4)!=input.length-8)never();
  var fmt=-1,data=-1,length=0;
  for(var p=12;p<input.length;){
    if(p+8>input.length)never();
    final n=u32(p+4),start=p+8,end=start+n,chunk=tag(p);
    if(end>input.length||end+(n.isOdd?1:0)>input.length)never();
    if(chunk=='fmt '){
      if(fmt>=0||n<16)never();
      fmt=start;
    }else if(chunk=='data'){
      if(data>=0)never();
      data=start;length=n;
    }
    p=end+(n.isOdd?1:0);
  }
  if(fmt<0||data<0||length<2)never();
  final channels=u16(fmt+2),rate=u32(fmt+4),stride=channels*2;
  if(u16(fmt)!=1||u16(fmt+14)!=16||channels<1||channels>2||rate<8000||rate>48000||
      u16(fmt+12)!=stride||u32(fmt+8)!=rate*stride||length%stride!=0||length>12*rate*stride)never();
  var audible=false;
  for(var p=data;p<data+length;p+=2){
    if(src.getInt16(p,Endian.little).abs()>=8){audible=true;break;}
  }
  if(!audible)never();
  final out=Uint8List(44+length),head=ByteData.sublistView(out);
  void mark(int at,String value)=>out.setRange(at,at+4,value.codeUnits);
  void set16(int at,int value)=>head.setUint16(at,value,Endian.little);
  void set32(int at,int value)=>head.setUint32(at,value,Endian.little);
  mark(0,'RIFF');set32(4,length+36);mark(8,'WAVE');mark(12,'fmt ');set32(16,16);
  set16(20,1);set16(22,channels);set32(24,rate);set32(28,rate*stride);
  set16(32,stride);set16(34,16);mark(36,'data');set32(40,length);
  out.setRange(44,out.length,input,data);
  return GeneratedAudio470.checked(out,'speech-check-757','試し生成: $provider',rate,channels,length~/stride);
}

