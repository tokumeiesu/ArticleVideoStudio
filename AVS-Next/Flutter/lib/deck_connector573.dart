import 'avs_language822.dart';
import 'package:flutter/material.dart';
import 'dart:math' as math;
import 'core.dart';
import 'preview_geometry.dart';
import 'vector_editor.dart' show vectorAdjustmentPoint573,vectorAdjustmentDelta573,vectorPolygon564;

// Mirror the Core endpoint eligibility rule; unknown image sizes are excluded.
bool deckImageEndpoint581(Json node,Json? asset,Json? recipe){final l=asset?['legacy'],nl=node['legacy'];if(asset?['kind']!='image'||l is! Map||recipe?['kind']=='background'||(nl is Map&&nl['deckCaption568']==true)||l.containsKey('subtitle436'))return false;final w=l['width'],h=l['height'];return w is int&&h is int&&w>0&&h>0&&w<=0xffffffff&&h<=0xffffffff;}

/// No separate Apply button. Choosing the second valid endpoint commits both.
class DeckConnectorPane573 extends StatefulWidget {
 const DeckConnectorPane573({super.key,required this.nodes,required this.link,required this.enabled,required this.onChange});
 final List<Json> nodes;final Json? link;final bool enabled;final void Function(String?,String?) onChange;
 @override State<DeckConnectorPane573> createState()=>_DeckConnectorPane573State();
}
class _DeckConnectorPane573State extends State<DeckConnectorPane573>{
 String? from,to;
 @override void initState(){super.initState();sync();}
 void sync(){from=widget.link?['from'] as String?;to=widget.link?['to'] as String?;}
 @override void didUpdateWidget(covariant DeckConnectorPane573 old){super.didUpdateWidget(old);if(old.link?['from']!=widget.link?['from']||old.link?['to']!=widget.link?['to'])sync();}
 void changed(String? value,bool first){setState((){if(first){from=value;if(to==value)to=null;}else{to=value;if(from==value)from=null;}});if(from!=null&&to!=null&&from!=to)widget.onChange(from,to);}
 Widget menu(String label,bool first){final other=first?to:from,selected=first?from:to;final nodes=widget.nodes.where((n)=>n['id']!=other).toList();return DropdownButton<String>(isExpanded:true,hint:Text(label),value:nodes.any((n)=>n['id']==selected)?selected:null,items:[for(final n in nodes)DropdownMenuItem(value:n['id'] as String,child:Text(n['name'].toString(),overflow:TextOverflow.ellipsis))],onChanged:widget.enabled?(v)=>changed(v,first):null);}
 @override Widget build(BuildContext context)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[ Text(avsMessage822(context,'gui.a724b578408aaa95')),menu('始点を選択',true),menu('終点を選択',false),if(widget.link!=null)TextButton(onPressed:widget.enabled?(){setState((){from=null;to=null;});widget.onChange(null,null);}:null,child: Text(avsMessage822(context,'gui.33620bb81b28ae3a'))), Text(avsMessage822(context,'gui.34fb5189226397c9'),style:TextStyle(fontSize:11))]);
}

/// The temporary outline and handle track the pointer. The immutable backing
/// asset is replaced once at release, through the existing project transaction.
class DeckAdjustHandle573 extends StatefulWidget{
 const DeckAdjustHandle573({super.key,required this.kind,required this.value,required this.visual,required this.revision,required this.epoch,required this.onChange});
 final String kind;final double value;final Json visual;final int revision;final Object? epoch;final ValueChanged<double> onChange;
 @override State<DeckAdjustHandle573> createState()=>_DeckAdjustHandle573State();
}
class _DeckAdjustHandle573State extends State<DeckAdjustHandle573>{
 double? draft;int? startRevision;Object? startEpoch;
 @override void didUpdateWidget(covariant DeckAdjustHandle573 old){super.didUpdateWidget(old);if(old.revision!=widget.revision||old.epoch!=widget.epoch||old.kind!=widget.kind)draft=null;}
 @override Widget build(BuildContext context)=>LayoutBuilder(builder:(_,c){
  final g=PreviewGeometry(Size(c.maxWidth,c.maxHeight),const Size(960,540),widget.visual['transform'] as Json),w=g.fitted.width*g.scaleX,h=g.fitted.height*g.scaleY;if(w<8||h<8)return const SizedBox.shrink();
  final value=draft??widget.value,q=vectorAdjustmentPoint573(widget.kind,value),point=g.center+g.rotate(Offset((q.dx-.5)*w,(q.dy-.5)*h));
  return Stack(clipBehavior:Clip.hardEdge,children:[if(draft!=null)Positioned.fill(child:IgnorePointer(child:CustomPaint(painter:_AdjustmentOutline573(g,widget.kind,value)))),Positioned(left:point.dx-12,top:point.dy-12,width:24,height:24,child:GestureDetector(behavior:HitTestBehavior.opaque,onPanStart:(_){setState(()=>draft=widget.value);startRevision=widget.revision;startEpoch=widget.epoch;},onPanUpdate:(d){if(draft==null)return;final local=Offset(d.delta.dx*math.cos(g.radians)+d.delta.dy*math.sin(g.radians),-d.delta.dx*math.sin(g.radians)+d.delta.dy*math.cos(g.radians));setState(()=>draft=vectorAdjustmentDelta573(widget.kind,draft!,Offset(local.dx/w,local.dy/h)));},onPanCancel:()=>setState(()=>draft=null),onPanEnd:(_){final v=draft;setState(()=>draft=null);if(v!=null&&startRevision==widget.revision&&startEpoch==widget.epoch&&(v-widget.value).abs()>1e-6)widget.onChange(v);},child: Tooltip(message:avsMessage822(context,'gui.873c850f8d87ea85'),child:Center(child:Icon(Icons.diamond,size:15,color:Colors.amber))))) ]);
 });
}
class _AdjustmentOutline573 extends CustomPainter{
 _AdjustmentOutline573(this.g,this.kind,this.value);final PreviewGeometry g;final String kind;final double value;
 @override void paint(Canvas c,Size size){final pts=vectorPolygon564(kind,value);if(pts==null)return;final w=g.fitted.width*g.scaleX,h=g.fitted.height*g.scaleY;final path=Path()..addPolygon(pts.map((p)=>g.center+g.rotate(Offset((p.dx-.5)*w,(p.dy-.5)*h))).toList(),true);c.drawPath(path,Paint()..color=Colors.amber..style=PaintingStyle.stroke..strokeWidth=2);}
 @override bool shouldRepaint(covariant _AdjustmentOutline573 old)=>true;
}
