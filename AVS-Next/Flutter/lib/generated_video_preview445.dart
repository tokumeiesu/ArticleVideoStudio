import 'avs_language822.dart';
import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'generation_analysis.dart';

/// Only the bounded, silent DIB AVI produced by AVS, already checked by Rust.
/// Preview never creates a second project, file or persistent video decoder.
class NativeVideoPreview445 {
  NativeVideoPreview445(this.bytes) {
    if(bytes.length<232||bytes.length>64*1024*1024)throw const FormatException('生成動画サイズ不正');
    final b=ByteData.sublistView(bytes);
    int u(int i)=>b.getUint32(i,Endian.little);
    bool tag(int i,String s)=>i>=0&&i+4<=bytes.length&&bytes[i]==s.codeUnitAt(0)&&bytes[i+1]==s.codeUnitAt(1)&&bytes[i+2]==s.codeUnitAt(2)&&bytes[i+3]==s.codeUnitAt(3);
    width=u(64);height=u(68);fps=u(132);count=u(48);
    if(width<1||width>512||height<1||height>512||fps<1||fps>30||count<2||count>33)throw const FormatException('生成動画寸法・時刻不正');
    stride=(width*3+3)&~3;packet=stride*height;final chunk=8+packet,idx=224+count*chunk;
    if(bytes.length!=idx+8+count*16||u(4)+8!=bytes.length||!tag(0,'RIFF')||!tag(8,'AVI ')||!tag(12,'LIST')||u(16)!=192||!tag(20,'hdrl')||!tag(24,'avih')||u(28)!=56||u(32)!=1000000~/fps||u(56)!=1||!tag(88,'LIST')||u(92)!=116||!tag(96,'strl')||!tag(100,'strh')||u(104)!=56||!tag(108,'vids')||!tag(112,'DIB ')||u(128)!=1||u(136)!=0||u(140)!=count||!tag(164,'strf')||u(168)!=40||u(172)!=40||u(176)!=width||u(180)!=height||u(184)!=0x00180001||u(188)!=0||u(192)!=packet||!tag(212,'LIST')||u(216)!=4+count*chunk||!tag(220,'movi')||!tag(idx,'idx1')||u(idx+4)!=count*16)throw const FormatException('生成動画ヘッダー不正');
    for(var i=0;i<count;i++){final p=224+i*chunk,e=idx+8+i*16;if(!tag(p,'00db')||u(p+4)!=packet||!tag(e,'00db')||u(e+4)!=16||u(e+8)!=4+i*chunk||u(e+12)!=packet)throw const FormatException('生成動画索引不正');}
  }
  final Uint8List bytes;
  late final int width,height,fps,count,stride,packet;
  Uint8List rgba(int frame){
    if(frame<0||frame>=count)throw RangeError.range(frame,0,count-1,'frame');
    final out=Uint8List(width*height*4),base=232+frame*(packet+8);
    for(var y=0;y<height;y++){var p=base+(height-1-y)*stride;var q=y*width*4;for(var x=0;x<width;x++,p+=3,q+=4){out[q]=bytes[p+2];out[q+1]=bytes[p+1];out[q+2]=bytes[p];out[q+3]=255;}}
    return out;
  }
  int frameAt(int micros,int start)=> (start+micros*fps~/1000000)%count;
}

class GeneratedVideoPreview445 extends StatefulWidget {
  const GeneratedVideoPreview445({super.key,required this.video,required this.enabled,this.compact559=false});
  final GeneratedVideo443 video;
  final bool enabled,compact559;
  @override State<GeneratedVideoPreview445> createState()=>_GeneratedVideoPreview445State();
}
class _GeneratedVideoPreview445State extends State<GeneratedVideoPreview445> {
  NativeVideoPreview445? source;
  ui.Image? image;
  Timer? timer;
  final clock=Stopwatch();
  int requested=0,shown=-1,anchor=0;
  bool decoding=false;late final AppLifecycleListener lifecycle;
  String? failure;
  bool get playing=>timer!=null;
  @override void initState(){super.initState();lifecycle=AppLifecycleListener(onInactive:()=>setState(_pause),onPause:()=>setState(_pause));try{source=NativeVideoPreview445(widget.video.bytes);_request(0);}catch(e){failure='$e';}}
  @override void didUpdateWidget(covariant GeneratedVideoPreview445 oldWidget){super.didUpdateWidget(oldWidget);if(!widget.enabled&&playing)_pause();}
  void _pause(){timer?.cancel();timer=null;clock.stop();}
  void _toggle(){if(playing){setState(_pause);return;}final s=source;if(s==null||!widget.enabled)return;anchor=requested;clock..reset()..start();setState(()=>timer=Timer.periodic(const Duration(milliseconds:16),(_){if(!mounted)return;_request(s.frameAt(clock.elapsedMicroseconds,anchor));}));}
  void _seek(int n){if(playing){anchor=n;clock..reset()..start();}_request(n);}
  void _request(int n){if(!mounted||failure!=null)return;requested=n;if(decoding||shown==n)return;unawaited(_decode(n));}
  Future<void> _decode(int n)async{
    final s=source;if(s==null)return;decoding=true;
    ui.Image? next;
    try{
      final buffer=await ui.ImmutableBuffer.fromUint8List(s.rgba(n));
      try{final descriptor=ui.ImageDescriptor.raw(buffer,width:s.width,height:s.height,pixelFormat:ui.PixelFormat.rgba8888);
        try{final codec=await descriptor.instantiateCodec();try{next=(await codec.getNextFrame()).image;}finally{codec.dispose();}}finally{descriptor.dispose();}
      }finally{buffer.dispose();}
      if(!mounted)return;
      final previous=image;
      setState((){image=next;shown=n;});next=null;
      // Keep the old widget's handle alive through the next render pass.
      if(previous!=null)WidgetsBinding.instance.addPostFrameCallback((_)=>previous.dispose());
    }catch(e){if(mounted)setState((){failure='$e';_pause();});}
    finally{next?.dispose();decoding=false;if(mounted&&failure==null&&requested!=shown)_request(requested);}
  }
  @override void dispose(){lifecycle.dispose();_pause();image?.dispose();super.dispose();}
  @override Widget build(BuildContext context){final s=source;if(s==null||failure!=null)return Text(failure??avsMessage822(context,'gui.217d12847d6bcde3'));return Column(children:[
    SizedBox(height:widget.compact559?112:180,child:Center(child:image==null?const CircularProgressIndicator():RawImage(image:image,fit:BoxFit.contain))),
    Row(children:[IconButton(tooltip:playing?avsMessage822(context,'gui.72ba4103725f31b0'):avsMessage822(context,'gui.4d8221047f59e218'),onPressed:widget.enabled?_toggle:null,icon:Icon(playing?Icons.pause:Icons.play_arrow)),IconButton(tooltip:avsMessage822(context,'gui.826590b687cd991f'),onPressed:widget.enabled?()=>_seek(0):null,icon:const Icon(Icons.skip_previous)),Expanded(child:Slider(value:shown.clamp(0,s.count-1).toDouble(),min:0,max:(s.count-1).toDouble(),divisions:s.count-1,onChanged:widget.enabled?(v)=>_seek(v.round()):null))]),
    Text(avsFormat822(context,'format.d737119176712deb',{'v1': (s.width).toString(), 'v2': (s.height).toString(), 'v3': (s.fps).toString(), 'v4': (shown.clamp(0, s.count - 1) + 1).toString(), 'v5': (s.count).toString()})),
  ]);}
}
