import 'avs_language822.dart';
import 'package:flutter/material.dart';
import 'core.dart';
import 'deck_design563.dart';
import 'deck_labels583.dart';

/// A view of the common deck master metadata, not a second project or timeline.
class DeckMasterView572 extends StatelessWidget {
 const DeckMasterView572({super.key,required this.master,required this.enabled,required this.onChange,required this.onClose});
 final Json master; final bool enabled; final void Function(Json,bool) onChange; final VoidCallback onClose;
 static const slots=['文字色','背景色','アクセント 1','アクセント 2','アクセント 3','アクセント 4','アクセント 5','アクセント 6'];
 static const swatches=[0xff000000,0xffffffff,0xff202124,0xff14281d,0xffeaf0f8,0xfffffcf7,0xff2e6fd8,0xff1b7fa6,0xff2ea36f,0xff8a5cd8,0xfff26b1d,0xffd83f6b,0xfff2c14e,0xff4c9a2a,0xff5d576b,0xff1971c2];
 @override Widget build(BuildContext context){final palette=deckPalette563(master);final layout=master['layout'] as String;
  void setPalette(int i,int c){final next=palette.toList();next[i]=c;onChange({...master,'palette572':next},true);}
  Json preset(Json patch)=>{...master,...patch,'palette572':null};
  return Column(children:[Row(children:[ Expanded(child:Padding(padding:EdgeInsets.all(8),child:Text(avsMessage822(context,'gui.33f436fdf0868d61')))),TextButton.icon(onPressed:onClose,icon:const Icon(Icons.close),label: Text(avsMessage822(context,'gui.b063ae84ae73d2a0')))]),const Divider(height:1),Expanded(child:ListView(padding:const EdgeInsets.all(12),children:[
   Wrap(spacing:12,runSpacing:4,crossAxisAlignment:WrapCrossAlignment.center,children:[
    DropdownButton<String>(value:master['theme'] as String,items:[for(final t in deckThemes563.keys)DropdownMenuItem(value:t,child:Text(avsText822(context,deckLabel583(t))))],onChanged:enabled?(v){if(v!=null)onChange(preset({'theme':v,'variant':0}),true);}:null),
    DropdownButton<int>(value:master['variant'] as int,items:[for(var i=0;i<4;i++)DropdownMenuItem(value:i,child:Text(avsFormat822(context,'format.28651b1795897f4f',{'v1': (i + 1).toString()})))],onChanged:enabled?(v){if(v!=null)onChange(preset({'variant':v}),true);}:null),
    DropdownButton<String>(value:master['font'] as String,items:[for(final t in deckFonts563)DropdownMenuItem(value:t,child:Text(avsText822(context,deckLabel583(t))))],onChanged:enabled?(v){if(v!=null)onChange({...master,'font':v},true);}:null),
    DropdownButton<String>(value:layout,items:[for(final e in deckLayouts563.entries)DropdownMenuItem(value:e.key,child:Text(avsText822(context,e.value)))],onChanged:enabled?(v){if(v!=null)onChange({...master,'layout':v},false);}:null),
   ]),
    Text(avsMessage822(context,'gui.288d4c95f22b88fa')),Wrap(spacing:8,runSpacing:8,children:[for(var i=0;i<palette.length;i++)PopupMenuButton<int>(enabled:enabled,tooltip:avsText822(context,slots[i]),onSelected:(v)=>setPalette(i,v),itemBuilder:(_)=>[for(final color in swatches)PopupMenuItem(value:color,child:Row(children:[Container(width:24,height:20,color:Color(color)),const SizedBox(width:8),Text('#${(color&0xffffff).toRadixString(16).padLeft(6,'0')}')]))],child:Column(mainAxisSize:MainAxisSize.min,children:[Container(width:62,height:28,decoration:BoxDecoration(color:Color(palette[i]),border:Border.all(color:Theme.of(context).colorScheme.outline))),Text(avsText822(context,slots[i]),style:const TextStyle(fontSize:10))]))]),
   Align(alignment:Alignment.centerLeft,child:TextButton(onPressed:enabled&&master.containsKey('palette572')?()=>onChange(preset({}),true):null,child: Text(avsMessage822(context,'gui.02bb30527de877a8')))),
    Text(avsMessage822(context,'gui.b8829e6dbce444cd')),const SizedBox(height:8),Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:720),child:AspectRatio(aspectRatio:16/9,child:LayoutBuilder(builder:(context,c){final scale=c.maxWidth/1280;final placeholders=deckLayoutObjects563(layout,master);return ColoredBox(color:Color(palette[1]),child:Stack(clipBehavior:Clip.hardEdge,children:[for(final r in placeholders)Positioned(left:(r['x'] as num).toDouble()*scale,top:(r['y'] as num).toDouble()*scale,width:(r['w'] as num).toDouble()*scale,height:(r['h'] as num).toDouble()*scale,child:Container(decoration:BoxDecoration(border:Border.all(color:Color(palette[2]))),alignment:r['align']=='center'?Alignment.center:Alignment.topLeft,child:Text(r['text'] as String,maxLines:2,overflow:TextOverflow.ellipsis,style:TextStyle(color:Color(palette[0]),fontFamily: r['fontFamily'] as String?,fontSize:(r['fontSize'] as num).toDouble()*scale,fontWeight:r['bold']==true?FontWeight.bold:FontWeight.normal))))]));})))),
   const SizedBox(height:8), Text(avsMessage822(context,'gui.947a169e3f455399')),
  ]))]);
 }
}
