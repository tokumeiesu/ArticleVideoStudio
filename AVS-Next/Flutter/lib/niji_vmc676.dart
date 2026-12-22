import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

/// Bounded OSC datagram decoder for nijiexpose's ExVMCAdaptor. No script,
/// remote command, or key-event support. Unknown messages are ignored.
class NijiVmc676 {
  static const port=39540;
  /// nijiexpose VMC Receiver port option; zero is intentionally excluded
  /// because an ephemeral port cannot be configured by the sender.
  static int? parsePort(String value){
    if(value.isEmpty||value.length>5||value.codeUnits.any((c)=>c<48||c>57))return null;
    final n=int.tryParse(value);
    return n!=null&&n>=1&&n<=65535?n:null;
  }
  static Map<String,double> decode(Uint8List bytes){
    if(bytes.isEmpty||bytes.length>65507)throw const FormatException('OSC size');
    final result=<String,double>{};
    var count=0;
    void read(Uint8List data,int depth){
      if(depth>4||++count>256)throw const FormatException('OSC bundle limit');
      final view=ByteData.sublistView(data);var pos=0;
      String string(){
        final start=pos;
        while(pos<data.length&&data[pos]!=0){pos++;if(pos-start>512)throw const FormatException('OSC string limit');}
        if(pos==data.length)throw const FormatException('OSC unterminated string');
        final text=utf8.decode(data.sublist(start,pos));
        final end=(pos+4)&~3;
        if(end>data.length)throw const FormatException('OSC padding');
        while(pos<end){if(data[pos++]!=0)throw const FormatException('OSC padding');}
        return text;
      }
      int word(){if(pos+4>data.length)throw const FormatException('OSC word');final n=view.getUint32(pos);pos+=4;return n;}
      double number(){if(pos+4>data.length)throw const FormatException('OSC float');final n=view.getFloat32(pos);pos+=4;if(!n.isFinite||n.abs()>1e6)throw const FormatException('OSC value');return n;}
      final address=string();
      if(address=='#bundle'){
        word();word(); // OSC timetag, immediate application only.
        while(pos<data.length){final n=word();if(n==0||n%4!=0||n>data.length-pos)throw const FormatException('OSC bundle element');read(Uint8List.sublistView(data,pos,pos+n),depth+1);pos+=n;}
        return;
      }
      if(address!='/VMC/Ext/Blend/Val'&&address!='/VMC/Ext/Bone/Pos')return;
      final tags=string();
      if(tags!=(address=='/VMC/Ext/Blend/Val'?',sf':',sfffffff'))return;
      final name=string();if(name.isEmpty||name.length>128)throw const FormatException('OSC source name');
      if(address=='/VMC/Ext/Blend/Val'){
        final value=number();if(pos!=data.length)throw const FormatException('OSC trailing bytes');result['Blendshape:$name']=value;return;
      }
      final px=number(),py=number(),pz=number(),qx=number(),qy=number(),qz=number(),qw=number();
      if(pos!=data.length)throw const FormatException('OSC trailing bytes');
      final norm=math.sqrt(qx*qx+qy*qy+qz*qz+qw*qw);
      if(norm<1e-8)throw const FormatException('OSC quaternion');
      // exvmc.cpp: w, -z, x, -y; adaptor.hpp Euler conventions.
      final w=qw/norm,x=-qz/norm,y=qx/norm,z=-qy/norm,k=180/math.pi;
      result.addAll({'BonePosX:$name':px,'BonePosY:$name':py,'BonePosZ:$name':pz,
        'BoneRotRoll:$name':k*math.atan2(2*(w*x+y*z),1-2*(x*x+y*y)),
        'BoneRotPitch:$name':k*math.asin((2*(w*y-z*x)).clamp(-1.0,1.0)),
        'BoneRotYaw:$name':k*math.atan2(2*(w*z+x*y),1-2*(y*y+z*z))});
    }
    read(bytes,0);return result;
  }
}
