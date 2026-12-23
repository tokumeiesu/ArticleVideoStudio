import 'avs_language822.dart';
import 'package:flutter/material.dart';

/// Shared layout contract; no OS-specific chrome or duplicate editing controls.
bool isWideDock(String name)=>const {'プレイビュー','音楽トランスポート','タイムライン','タイムライン 2','ピアノロール・歌唱'}.contains(name);

class DockZoomSlider extends StatelessWidget {
  const DockZoomSlider({super.key,required this.value,required this.min,required this.max,required this.label,required this.onChanged});
  final double value,min,max;final String label;final ValueChanged<double> onChanged;
  @override Widget build(BuildContext context)=>SizedBox(width:166,height:40,child:Row(children:[Expanded(child:Tooltip(message:avsMessage822(context,'gui.ee154eaab47a9be3'),child:Slider(value:value.clamp(min,max).toDouble(),min:min,max:max,label:label,onChanged:onChanged))),SizedBox(width:48,child:Text(label,textAlign:TextAlign.end,style:Theme.of(context).textTheme.labelSmall))]));
}
class WideDockToolbar extends StatelessWidget {
  const WideDockToolbar({super.key,required this.controls});
  final List<Widget> controls;
  @override Widget build(BuildContext context)=>LayoutBuilder(builder:(ctx,c){
    // Keep a single row; on narrow displays the remaining controls are accessible
    // in a local dialog, not in a workspace scroll surface.
    double width(Widget w)=>w is DockZoomSlider?166:w is SizedBox?(w.width??64):w is IconButton?48:w is PopupMenuButton?48:112;
    final total=controls.fold<double>(0,(sum,w)=>sum+width(w));
    var count=0;var used=0.0;final available=total<=c.maxWidth?c.maxWidth:(c.maxWidth-44).clamp(0.0,c.maxWidth).toDouble();
    for(final w in controls){if(used+width(w)>available)break;used+=width(w);count++;}
    return Row(children:[
      Expanded(child:Align(alignment:Alignment.center,child:FittedBox(fit:BoxFit.scaleDown,child:Row(mainAxisSize:MainAxisSize.min,children:controls.take(count).toList())))),
      if(count<controls.length)SizedBox(width:c.maxWidth.clamp(0.0,40.0).toDouble(),height:40,child:IconButton(padding:EdgeInsets.zero,tooltip:avsMessage822(context,'gui.3c0d0c60c96b8d6b'),icon:const Icon(Icons.more_horiz),onPressed:()=>showDialog<void>(context:context,builder:(dialog)=>AlertDialog(title: Text(avsMessage822(context,'gui.9e81ced83586ee7f')),content:SingleChildScrollView(child:Wrap(alignment:WrapAlignment.center,crossAxisAlignment:WrapCrossAlignment.center,children:controls.skip(count).toList())),actions:[TextButton(onPressed:()=>Navigator.pop(dialog),child: Text(avsMessage822(context,'gui.603bc62f3f34e958')))])))),
    ]);
  });
}
