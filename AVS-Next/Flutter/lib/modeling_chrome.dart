import 'avs_language822.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';

/// One dock, two internal editor regions. Narrow layouts expose the same
/// panels via a tab, not by creating OS-specific or independent editor docks.
class ModelingWorkbench extends StatefulWidget {
  const ModelingWorkbench({super.key,required this.viewport,required this.outliner,required this.properties});
  final Widget viewport,outliner,properties;
  @override State<ModelingWorkbench> createState()=>_ModelingWorkbenchState();
}
class _ModelingWorkbenchState extends State<ModelingWorkbench>{
  int page=0; double sidebarFraction=.19,treeFraction=.38;
  @override Widget build(BuildContext context)=>LayoutBuilder(builder:(context,c){
    final scheme=Theme.of(context).colorScheme;
    Widget panels()=>LayoutBuilder(builder:(context,p){
      final available=(p.maxHeight-6).clamp(0.0,double.infinity).toDouble();
      final top=(available*treeFraction).clamp(100.0,available-100).toDouble();
      return Column(children:[SizedBox(height:top,child:widget.outliner),
        GestureDetector(behavior:HitTestBehavior.opaque,onVerticalDragUpdate:available>0?(d)=>setState(()=>treeFraction=(treeFraction+d.delta.dy/available).clamp(.22,.65).toDouble()):null,child:MouseRegion(cursor:SystemMouseCursors.resizeRow,child:Container(height:6,color:scheme.surfaceContainerHighest,alignment:Alignment.center,child:Container(height:2,width:28,color:scheme.outlineVariant)))),
        Expanded(child:widget.properties)]);
    });
    if(c.maxWidth<660||c.maxHeight<330)return Column(children:[
      SizedBox(height:34,child:Row(children:[for(final item in const [(0,'3Dビュー',Icons.view_in_ar),(1,'アウトライナー',Icons.account_tree_outlined),(2,'プロパティ',Icons.tune)])Expanded(child:c.maxWidth<360?IconButton(tooltip:avsText822(context,item.$2),onPressed:()=>setState(()=>page=item.$1),icon:Icon(item.$3,size:17,color:page==item.$1?scheme.primary:scheme.onSurfaceVariant)):TextButton.icon(onPressed:()=>setState(()=>page=item.$1),icon:Icon(item.$3,size:15),label:Text(avsText822(context,item.$2),overflow:TextOverflow.ellipsis,style:TextStyle(color:page==item.$1?scheme.primary:scheme.onSurfaceVariant,fontSize:11))))])),
      Expanded(child:IndexedStack(index:page,sizing:StackFit.expand,children:[widget.viewport,widget.outliner,widget.properties]))]);
    final available=c.maxWidth-6;
    final width=(available*sidebarFraction).clamp(230.0,available-340).toDouble();
    return Row(children:[Expanded(child:widget.viewport),GestureDetector(behavior:HitTestBehavior.opaque,onHorizontalDragUpdate:(d)=>setState(()=>sidebarFraction=(sidebarFraction-d.delta.dx/available).clamp(.18,.5).toDouble()),child:MouseRegion(cursor:SystemMouseCursors.resizeColumn,child:Container(width:6,color:scheme.surfaceContainerHighest))),SizedBox(width:width,child:panels())]);
  });
}

Widget modelingIcon(String label,IconData icon,VoidCallback? action,{bool selected=false,Color? color})=>Builder(builder:(context)=>Tooltip(message:avsText822(context,label),child:SizedBox(width:30,height:30,child:IconButton(padding:EdgeInsets.zero,visualDensity:VisualDensity.compact,style:IconButton.styleFrom(shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(5))),iconSize:17,isSelected:selected,color:color,onPressed:action,icon:Icon(icon)))));
Widget modelingMenu<T>(String label,List<PopupMenuEntry<T>> items,ValueChanged<T> onSelected,{bool enabled=true})=>Builder(builder:(context)=>PopupMenuButton<T>(tooltip:avsText822(context,label),enabled:enabled,onSelected:onSelected,itemBuilder:(_)=>items,child:Padding(padding:const EdgeInsets.symmetric(horizontal:7,vertical:7),child:Row(mainAxisSize:MainAxisSize.min,children:[Text(avsText822(context,label),style:const TextStyle(fontSize:12)),const Icon(Icons.arrow_drop_down,size:13)]))));
Widget modelingHeader(BuildContext context,List<Widget> items,{List<Widget> trailing=const []})=>Material(color:Theme.of(context).colorScheme.surfaceContainerHigh,child:SizedBox(height:32,child:LayoutBuilder(builder:(context,c)=>Row(children:[Expanded(child:SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:[...items,if(c.maxWidth<540)...trailing]))),if(c.maxWidth>=540)...trailing]))));
Widget modelingPanelTitle(BuildContext context,String label,IconData icon)=>Container(height:28,color:Theme.of(context).colorScheme.surfaceContainerHigh,padding:const EdgeInsets.symmetric(horizontal:8),child:Row(children:[Icon(icon,size:15),const SizedBox(width:5),Expanded(child:Text(avsText822(context,label),overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:12,fontWeight:FontWeight.w600)))]));

/// Translated from Foundation05.39 StudioMeshViewportFix56.BlenderAxis446,
/// StudioModelingView457.GridAxes473/Label473 and Grid475. Only the UI coordinate
/// adapter changes; the mesh documents and their Y-up storage remain intact.
List<double> modelingAxisVector(int axis)=>switch(axis){0=>[1,0,0],1=>[0,0,-1],2=>[0,1,0],_=>throw RangeError.index(axis,const [0,1,2])};
(int,int) modelingGridAxes(double yaw,double pitch){
  if(pitch.abs()>89.999)return (0,1);
  if(pitch.abs()<.001){if((yaw.abs()-90).abs()<.001)return (1,2);if(yaw.abs()<.001||(yaw.abs()-180).abs()<.001)return (0,2);}
  return (0,1);
}
String modelingViewLabel(double yaw,double pitch){
  if(pitch>89.999)return '上面・平行投影';if(pitch< -89.999)return '下面・平行投影';
  if(pitch.abs()<.001){if(yaw.abs()<.001)return '正面・平行投影';if((yaw.abs()-180).abs()<.001)return '背面・平行投影';if((yaw-90).abs()<.001)return '右面・平行投影';if((yaw+90).abs()<.001)return '左面・平行投影';}
  return 'ユーザー・平行投影';
}
const modelingAxisColors=[Color(0xffc85b5b),Color(0xff72a454),Color(0xff659ad7)];
typedef ModelingGridLine=({Offset a,Offset b,int axis,bool major});
List<ModelingGridLine> modelingGridLines(Size size,Offset Function(List<double>) project,double yaw,double pitch){
  if(size.isEmpty)return [];
  final origin=project([0,0,0]);final axes=modelingGridAxes(yaw,pitch);
  final scale=math.max((project(modelingAxisVector(axes.$1))-origin).distance,(project(modelingAxisVector(axes.$2))-origin).distance);
  if(!scale.isFinite||scale<=0)return [];
  final base=math.pow(10,(math.log(45/scale)/math.ln10).floor()).toDouble();final ratio=45/scale/base;final step=base*(ratio>5?5:ratio>2?2:1);
  Offset axis(int i)=>project(modelingAxisVector(i).map((x)=>x*step).toList())-origin;
  final h=axis(axes.$1),v=axis(axes.$2),lines=<ModelingGridLine>[];
  double dot(Offset a,Offset b)=>a.dx*b.dx+a.dy*b.dy;
  (Offset,Offset)? clip(Offset p,Offset d){
    var lo=double.negativeInfinity,hi=double.infinity;
    bool slab(double x,double delta,double limit){if(delta.abs()<1e-7)return x>=0&&x<=limit;var a=-x/delta,b=(limit-x)/delta;if(a>b){final t=a;a=b;b=t;}lo=math.max(lo,a);hi=math.min(hi,b);return lo<=hi;}
    if(!slab(p.dx,d.dx,size.width)||!slab(p.dy,d.dy,size.height)||!lo.isFinite||!hi.isFinite)return null;
    Offset bound(Offset q)=>Offset(q.dx.clamp(0.0,size.width).toDouble(),q.dy.clamp(0.0,size.height).toDouble());
    final a=bound(p+d*lo),b=bound(p+d*hi);return (a-b).distanceSquared>.0001?(a,b):null;
  }
  void family(Offset along,Offset offset,int axis){
    if(along.distanceSquared<1e-8)return;final d=along/along.distance,n=Offset(-d.dy,d.dx),spacing=dot(offset,n);
    void add(Offset p,bool major){final line=clip(p,d);if(line!=null)lines.add((a:line.$1,b:line.$2,axis:axis,major:major));}
    if(spacing.abs()>.0001){
      final stride=math.max(1,(4/spacing.abs()).ceil()),gap=spacing*stride;
      final range=[for(final q in [Offset.zero,Offset(size.width,0),Offset(0,size.height),Offset(size.width,size.height)])dot(q-origin,n)/gap];
      var first=(range.reduce(math.min)-1e-5).ceil();final last=(range.reduce(math.max)+1e-5).floor();final skip=math.max(1,((last-first+1)/512).ceil());first=(first/skip).ceil()*skip;
      for(var k=first;k<=last;k+=skip){if(k!=0)add(origin+n*(k*gap),false);}
    }
    add(origin,true);
  }
  family(h,v,axes.$1);family(v,h,axes.$2);lines.sort((a,b)=>(a.major?1:0).compareTo(b.major?1:0));return lines;
}
void paintModelingGrid(Canvas canvas,Size size,Offset Function(List<double>) project,double yaw,double pitch){
  final paint=Paint();for(final line in modelingGridLines(size,project,yaw,pitch)){paint.color=line.major?modelingAxisColors[line.axis]:const Color(0xff494949);paint.strokeWidth=line.major?1.05:.65;canvas.drawLine(line.a,line.b,paint);}
}

/// The same six world-axis endpoints as the Avalonia navigation gizmo.
class ModelingAxisGizmo extends StatelessWidget{
  const ModelingAxisGizmo({super.key,required this.transform,required this.onAxis,required this.onOrbit});
  final List<double> Function(List<double>) transform;
  final void Function(int,bool)? onAxis;
  final ValueChanged<Offset>? onOrbit;
  @override Widget build(BuildContext context){
    final points=[for(var a=0;a<3;a++)for(final sign in [1,-1])transform(modelingAxisVector(a).map((v)=>v*sign).toList())];
    final order=List<int>.generate(6,(i)=>i)..sort((a,b)=>points[a][2].compareTo(points[b][2]));
    Offset point(int i)=>Offset(39+points[i][0]*26,39-points[i][1]*26);
    return SizedBox(width:78,height:78,child:GestureDetector(behavior:HitTestBehavior.opaque,onPanUpdate:onOrbit==null?null:(d)=>onOrbit!(d.delta),child:Stack(children:[
      Positioned.fill(child:CustomPaint(painter:_AxisGizmoPainter([for(var i=0;i<6;i++)point(i)]))),
      for(final i in order)Positioned(left:point(i).dx-10,top:point(i).dy-10,child:Tooltip(message:avsFormat822(context,'format.950d22194f89db62',{'v1': (i.isOdd?'-':'+').toString(), 'v2': ('XYZ'[i~/2]).toString()}),child:GestureDetector(behavior:HitTestBehavior.opaque,onTap:onAxis==null?null:()=>onAxis!(i~/2,i.isOdd),child:Container(width:20,height:20,alignment:Alignment.center,decoration:BoxDecoration(shape:BoxShape.circle,color:i.isOdd?const Color(0xff303030):modelingAxisColors[i~/2],border:Border.all(color:modelingAxisColors[i~/2])),child:Text(i.isOdd?'−':'XYZ'[i~/2],style:const TextStyle(fontSize:10,color:Colors.white,fontWeight:FontWeight.bold))))))
    ])));
  }
}
class _AxisGizmoPainter extends CustomPainter{
  const _AxisGizmoPainter(this.points);final List<Offset> points;
  @override void paint(Canvas canvas,Size size){final center=size.center(Offset.zero);canvas.drawCircle(center,37,Paint()..color=const Color(0x553f3f3f)..style=PaintingStyle.fill);for(var i=0;i<6;i++){canvas.drawLine(center,points[i],Paint()..color=modelingAxisColors[i~/2].withAlpha(i.isOdd?90:210)..strokeWidth=1.2);}}
  @override bool shouldRepaint(covariant _AxisGizmoPainter old)=>true;
}

/// Blender Z-up render coordinates are converted only for viewport projection.
List<double> modelingWorldToMesh(List<double> p)=>[p[0],p[2],-p[1]];
List<double> modelingRotate(List<double> v,List<double> degrees){
  var x=v[0],y=v[1],z=v[2];final a=degrees[0]*math.pi/180,b=degrees[1]*math.pi/180,c=degrees[2]*math.pi/180;
  final y1=y*math.cos(a)-z*math.sin(a),z1=y*math.sin(a)+z*math.cos(a);y=y1;z=z1;
  final x1=x*math.cos(b)+z*math.sin(b),z2=-x*math.sin(b)+z*math.cos(b);x=x1;z=z2;
  return [x*math.cos(c)-y*math.sin(c),x*math.sin(c)+y*math.cos(c),z];
}
/// Real folder camera/light settings, not synthetic mesh geometry. Directional
/// lamps have no stored position; their icon is a direction indicator only.
class ModelingSceneGuides extends CustomPainter{
  ModelingSceneGuides(this.settings,this.project,this.selected,{this.cursor=const [0,0,0]});
  final Map<String,dynamic> settings;final Offset Function(List<double>,Size) project;final String? selected;final List<double> cursor;
  @override void paint(Canvas canvas,Size size){
    canvas.save();canvas.clipRect(Offset.zero&size);
    List<double> vec(dynamic v)=>(v as List).map((x)=>(x as num).toDouble()).toList();
    Offset at(List<double> v)=>project(modelingWorldToMesh(v),size);
    Paint line(String id)=>Paint()..color=(selected==id?const Color(0xffee9b39):const Color(0xff171717))..style=PaintingStyle.stroke..strokeWidth=(selected==id?1.8:1.3);
    void cameraGuide(Map camera,bool selectedCamera){
    final loc=vec(camera['location']),rot=vec(camera['rotation']),center=at(loc),cp=Paint()..color=(selectedCamera?const Color(0xffee9b39):const Color(0xff171717))..style=PaintingStyle.stroke..strokeWidth=(selectedCamera?1.8:1.3);
    List<double> world(List<double> p){final q=modelingRotate(p,rot);return List.generate(3,(i)=>q[i]+loc[i]);}
    final w=camera['perspective']==true?math.tan((camera['fov'] as num).toDouble()*math.pi/360)*1.2:(camera['ortho_scale'] as num).toDouble()/2;
    final h=w/((settings['output_aspect'] as num?)?.toDouble()??(16/9)),corner=[for(final xy in [[-w,-h],[w,-h],[w,h],[-w,h]])at(world([xy[0],xy[1],-1.2]))];
    final frame=Path()..moveTo(corner[0].dx,corner[0].dy);for(final q in corner.skip(1)){frame.lineTo(q.dx,q.dy);}frame.close();canvas.drawPath(frame,cp);
    for(final q in corner)canvas.drawLine(center,q,cp);
    final top=at(world([0,h*1.5,-1.2]));canvas.drawPath(Path()..moveTo(corner[2].dx,corner[2].dy)..lineTo(top.dx,top.dy)..lineTo(corner[3].dx,corner[3].dy),cp);
    }
    final cameras=settings['camera_guides'];if(cameras is List){for(final c in cameras){if(c is Map&&c['settings'] is Map)cameraGuide(c['settings'] as Map,selected=='camera'&&c['name']==settings['selected_camera']);}}else{cameraGuide(settings,selected=='camera');}
    void lamp(String id,List<double> position,{List<double>? direction}){final q=at(position),p=line(id);canvas.drawCircle(q,7,p);canvas.drawCircle(q,3,p);for(var i=0;i<8;i++){final a=i*math.pi/4,d=Offset(math.cos(a),math.sin(a));canvas.drawLine(q+d*10,q+d*15,p);}if(direction!=null)canvas.drawLine(q,at(List.generate(3,(i)=>position[i]-direction[i]*1.4)),p);}
    if((settings['light_strength'] as num)>0){final d=modelingRotate([0,0,1],vec(settings['light_rotation']));lamp('light',d.map((v)=>v*3).toList(),direction:d);}
    final lights=settings['extra_lights'] as List;for(var i=0;i<lights.length;i++){final l=lights[i] as Map;if((l['strength'] as num)<=0)continue;final d=modelingRotate([0,0,1],vec(l['rotation']));lamp('light:$i',l['kind']=='directional'?d.map((v)=>v*3).toList():vec(l['location']),direction:l['kind']=='point'?null:d);}
    final q=at(cursor),red=Paint()..color=const Color(0xffdc5b54)..style=PaintingStyle.stroke..strokeWidth=1.5,white=Paint()..color=Colors.white..strokeWidth=1;
    canvas.drawCircle(q,8,red);canvas.drawLine(q-const Offset(12,0),q+const Offset(12,0),white);canvas.drawLine(q-const Offset(0,12),q+const Offset(0,12),white);
    canvas.restore();
  }
  @override bool shouldRepaint(covariant ModelingSceneGuides old)=>true;
}
