import 'package:flutter/material.dart';
import 'core.dart';
import 'layer_blend.dart';
/// Common normalized transform editor. Sliders stage locally; one history entry on confirmation.
class VisualControls extends StatefulWidget {
  const VisualControls({super.key,required this.initial,required this.onCommit,this.folder=false});
  final bool folder;
  final Json initial;
  final ValueChanged<Json> onCommit;
  @override State<VisualControls> createState()=>_VisualControlsState();
}
class _VisualControlsState extends State<VisualControls> {
  late Json value=Map.of(widget.initial);
  @override Widget build(BuildContext context)=>ExpansionTile(title:const Text('配置変形',style:TextStyle(fontSize:12)),tilePadding:const EdgeInsets.symmetric(horizontal:8),children:[
    for(final p in [('x','X',-4.0,4.0),('y','Y',-4.0,4.0),if(widget.folder)('scale','拡大',0.1,10.0) else ...[('scale_x','横拡大',0.05,16.0),('scale_y','縦拡大',0.05,16.0)],('rotation','回転',-360.0,360.0),('opacity','不透明度',0.0,1.0)]) Row(children:[SizedBox(width:64,child:Text(p.$2)),Expanded(child:Slider(value:((value[p.$1]??value['scale']) as num).toDouble().clamp(p.$3,p.$4).toDouble(),min:p.$3,max:p.$4,onChanged:(v)=>setState(()=>value[p.$1]=v))),SizedBox(width:50,child:Text(((value[p.$1]??value['scale']) as num).toStringAsFixed(2)))]),
    if(!widget.folder)ListTile(dense:true,title:const Text('合成モード'),subtitle:Text(layerBlendLabels[layerBlendKey(value['blend'])]!),onTap:()async{final result=await showLayerBlend(context,layerBlendKey(value['blend']));if(mounted&&result!=null)setState(()=>value['blend']=result);}),
    Wrap(children:[TextButton(onPressed:()=>setState(()=>value={'x':0,'y':0,'scale':1,'rotation':0,'opacity':1,if(value['blend']!=null)'blend':value['blend']}),child:const Text('変形を初期化')),FilledButton(onPressed:()=>widget.onCommit(Map.of(value)),child:const Text('確定'))])]);
}
