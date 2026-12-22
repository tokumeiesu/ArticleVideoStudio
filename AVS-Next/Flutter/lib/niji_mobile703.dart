import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'niji_camera698.dart';

/// Platform-only capture/inference transport; shared tracking session owns UI,
/// source mapping, neutral offset, stale-frame expiry and model rendering.
class NijiMobile703 {
  static const channel=MethodChannel('avs.niji.mobile703');
  static Future<List<NijiCamera698>> cameras()async{
    final values=await channel.invokeListMethod<dynamic>('list');
    if(values==null||values.length>64)throw const FormatException('Invalid mobile camera list');
    final seen=<int>{};final out=<NijiCamera698>[];
    for(final value in values){if(value is! Map)throw const FormatException('Invalid camera');final i=value['index'],n=value['name'];if(i is! int||i<0||i>63||!seen.add(i)||n is! String||n.isEmpty||n.length>4096)throw const FormatException('Invalid camera');out.add(NijiCamera698(i,n));}
    return List.unmodifiable(out);
  }
  static Future<void> start(int device,bool flip,String? name)async{
    if(name==null||await channel.invokeMethod<bool>('start',{'device':device,'flip':flip,'name':name})!=true)throw StateError('Mobile camera start failed');
  }
  static Future<void> stop()async{await channel.invokeMethod<bool>('stop');}
  static Future<Map<dynamic,dynamic>> poll({int mode=3,int revision=0})async{
    if(mode<0||mode>3||revision<0)throw const FormatException('Invalid preview mode');
    return await channel.invokeMapMethod<dynamic,dynamic>('poll',{'mode':mode,'revision':revision})??const {};
  }
  static bool matchesPreview704(Map<dynamic,dynamic> packet,int mode,int revision)=>packet['mode']==mode&&packet['revision']==revision;
  static Map<String,double> signals(Object? value){
    if(value is! Map||value.length>80)throw const FormatException('Invalid mobile tracker frame');
    final out=<String,double>{};
    for(final e in value.entries){final k=e.key,v=e.value;if(k is! String||k.length>160||!(k.startsWith('Blendshape:')||k.startsWith('BonePos')||k.startsWith('BoneRot'))||v is! num||!v.isFinite||v.abs()>1e6)throw const FormatException('Invalid mobile tracker signal');out[k]=v.toDouble();}
    return out;
  }
  static (int,int,Uint8List) preview(Map<dynamic,dynamic> value){
    final w=value['width'],h=value['height'],rgba=value['rgba'];
    if(w is! int||h is! int||w<1||w>320||h<1||h>240||rgba is! Uint8List||rgba.length!=w*h*4)throw const FormatException('Invalid mobile preview');
    return(w,h,rgba);
  }
}
