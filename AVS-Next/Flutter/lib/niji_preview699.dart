import 'avs_language822.dart';
import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'niji_embedded696.dart';

/// The camera remains owned by the tracking session. This view has no camera,
/// disk or network API. Keep one decode and at most one newest pending frame.
class NijiPreview699 extends StatefulWidget {
  const NijiPreview699({super.key,required this.tracker});
  final NijiEmbedded696 tracker;
  @override State<NijiPreview699> createState()=>_NijiPreview699State();
}
class _NijiPreview699State extends State<NijiPreview699> {
  StreamSubscription<NijiPreviewFrame699?>? _sub;
  NijiPreviewFrame699? _pending;
  ui.Image? _image;
  bool _busy=false,_text700=false,_blend700=false;
  final _focus700=FocusNode();
  int _epoch=0;
  @override void initState(){super.initState();_listen();}
  void _listen(){_sub=widget.tracker.previewFrames699.listen(_receive);}
  @override void didUpdateWidget(covariant NijiPreview699 oldWidget){
    super.didUpdateWidget(oldWidget);
    if(!identical(oldWidget.tracker,widget.tracker)){_sub?.cancel();_receive(null);_listen();}
  }
  void _receive(NijiPreviewFrame699? frame){
    if(!mounted)return;
    if(frame==null){_epoch++;_pending=null;final old=_image;setState(()=>_image=null);old?.dispose();return;}
    _pending=frame;if(!_busy)unawaited(_decode());
  }
  Future<void> _decode()async{
    if(_busy)return;_busy=true;
    try{
      while(mounted&&_pending!=null){
        final next=_pending!,epoch=_epoch;_pending=null;
        ui.ImmutableBuffer? buffer;ui.ImageDescriptor? descriptor;ui.Codec? codec;ui.Image? decoded;
        try{
          buffer=await ui.ImmutableBuffer.fromUint8List(next.rgba);
          descriptor=ui.ImageDescriptor.raw(buffer,width:next.width,height:next.height,pixelFormat:ui.PixelFormat.rgba8888);
          codec=await descriptor.instantiateCodec();decoded=(await codec.getNextFrame()).image;
          if(mounted&&epoch==_epoch){final old=_image;setState(()=>_image=decoded);decoded=null;old?.dispose();}
        }catch(_){/* Invalid display frame never stops tracking. */}
        finally{decoded?.dispose();codec?.dispose();descriptor?.dispose();buffer?.dispose();}
      }
    }finally{_busy=false;}
  }
  @override void dispose(){_focus700.dispose();_epoch++;_sub?.cancel();_pending=null;_image?.dispose();_image=null;super.dispose();}
  void _toggle700(String key){
    final t=widget.tracker;
    switch(key){
      case 'V':if(t.previewControls700)t.setPreviewMode700(t.previewMode700^1);break;
      case 'W':if(t.previewControls700)t.setPreviewMode700(t.previewMode700^2);break;
      case 'T':setState(()=>_text700=!_text700);break;
      case 'B':setState(()=>_blend700=!_blend700);break;
    }
  }
  @override Widget build(BuildContext context){
    final t=widget.tracker,raw=t.diagnosticSignals700;
    String value(String key,int digits)=>raw[key]?.toStringAsFixed(digits)??'—';
    final blend=[for(final e in raw.entries)if(e.key.startsWith('Blendshape:')&&!e.key.startsWith('Blendshape:Gaze'))e];
    return Focus(focusNode:_focus700,onKeyEvent:(_,event){
      if(event is! KeyDownEvent)return KeyEventResult.ignored;
      final key=event.logicalKey.keyLabel.toUpperCase();
      if(!['V','W','T','B'].contains(key))return KeyEventResult.ignored;
      if((key=='V'||key=='W')&&!t.previewControls700)return KeyEventResult.ignored;
      _toggle700(key);return KeyEventResult.handled;
    },child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('Camera Preview'),
      Wrap(spacing:4,runSpacing:2,children:[
        FilterChip(label:const Text('Video (V)'),selected:(t.previewMode700&1)!=0,onSelected:t.previewControls700?(_)=>_toggle700('V'):null),
        FilterChip(label:const Text('Wire (W)'),selected:(t.previewMode700&2)!=0,onSelected:t.previewControls700?(_)=>_toggle700('W'):null),
        FilterChip(label:const Text('Text (T)'),selected:_text700,onSelected:(_)=>_toggle700('T')),
        FilterChip(label:const Text('Blendshape (B)'),selected:_blend700,onSelected:(_)=>_toggle700('B')),
      ]),
      GestureDetector(onTap:()=>_focus700.requestFocus(),child:SizedBox(height:180,width:double.infinity,child:ColoredBox(color:Colors.black,child:Stack(fit:StackFit.expand,children:[
        if(_image==null)const Center(child:Text('Waiting for camera frame',style:TextStyle(color:Colors.white70)))else RawImage(image:_image,fit:BoxFit.contain,filterQuality:FilterQuality.low),
        if(_text700&&raw.isNotEmpty)Align(alignment:Alignment.topLeft,child:ColoredBox(color:Colors.black54,child:Padding(padding:const EdgeInsets.all(4),child:Text(
          'Yaw ${value('BoneRotYaw:Head',1)}  Pitch ${value('BoneRotPitch:Head',1)}  Roll ${value('BoneRotRoll:Head',1)}\n'
          'Pos X ${value('BonePosX:Head',3)} Y ${value('BonePosY:Head',3)} Z ${value('BonePosZ:Head',3)}\n'
          'Gaze R ${value('Blendshape:GazeRightX',2)}, ${value('Blendshape:GazeRightY',2)}\n'
          'Gaze L ${value('Blendshape:GazeLeftX',2)}, ${value('Blendshape:GazeLeftY',2)}',style:const TextStyle(color:Colors.redAccent,fontSize:10))))),
      ])))),
      if(_blend700)SizedBox(height:148,child:blend.isEmpty?const Center(child:Text('No face signals')):ListView.builder(primary:false,itemCount:blend.length,itemBuilder:(context,i){final e=blend[i];return Padding(padding:const EdgeInsets.symmetric(vertical:2),child:Row(children:[Expanded(child:Text(e.key.substring(11),style:const TextStyle(fontSize:10),overflow:TextOverflow.ellipsis)),SizedBox(width:60,child:LinearProgressIndicator(value:e.value.clamp(0.0,1.0).toDouble(),color:Colors.amber)),const SizedBox(width:6),Text(e.value.toStringAsFixed(2),style:const TextStyle(fontSize:10))]));})),
      if(!t.previewControls700)Text(avsMessage822(context,'gui.0e119483187b4574')),
      const Text('Click preview for V / W / T / B shortcuts • local preview'),
    ]));
  }
}
