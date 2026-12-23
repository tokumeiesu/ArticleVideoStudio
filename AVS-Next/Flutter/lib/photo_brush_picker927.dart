import 'avs_language822.dart';
import 'dart:ui' as ui;
import 'photo_native_brush934.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'image_canvas.dart';
import 'photo_brush927.dart';
import 'photo_brush_catalog928.dart';
class PhotoBrushPicker927 extends StatefulWidget {
 const PhotoBrushPicker927({super.key,required this.controls,required this.enabled,this.showName933=false});
 final RasterControls controls;
 final bool enabled,showName933;
 @override State<PhotoBrushPicker927> createState()=>_PhotoBrushPicker928State();
}
class _PhotoBrushPicker928State extends State<PhotoBrushPicker927> {
 RasterControls get controls=>widget.controls;
 bool get enabled=>widget.enabled;
 final open=<String>{for(final item in photoBrushCatalog928)item.group};
 final filter=TextEditingController();
 bool grid=false,settings=false;
 double cardScale=1;
 @override void dispose(){filter.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>MenuAnchor(
   style:MenuStyle(backgroundColor:WidgetStatePropertyAll(Theme.of(context).brightness==Brightness.dark?const Color(0xff4e4e4e):const Color(0xfff1f1f1))),

   builder:(context,menu,_)=>TextButton.icon(key:const ValueKey('photo-brush-picker-927'),
     onPressed:enabled?(){if(menu.isOpen){menu.close();}else{menu.open();}}:null,
     icon:CustomPaint(size:const Size.square(22),painter:_Tip927(controls.brush927)),
     label:Row(mainAxisSize:MainAxisSize.min,children:[Flexible(child:Text(widget.showName933?controls.brushPreset933:avsMessage822(context,'gui.994032242c4ed7ae')+controls.brushPreset933,maxLines:1,overflow:TextOverflow.ellipsis)),const Icon(Icons.arrow_drop_down,size:17)])),
   menuChildren:[SizedBox(width:370,height:math.min(660,MediaQuery.sizeOf(context).height*.86),child:ListenableBuilder(listenable:controls,builder:(context,_){
     final v=controls.brush927;
     Widget field(String label,double value,double low,double high,String suffix,ValueChanged<double> set)=>SizedBox(height:37,child:Row(children:[
       SizedBox(width:71,child:Text(label)),Expanded(child:Slider(key:ValueKey('brush-927-'+label),min:low,max:high,
         value:value.clamp(low,high).toDouble(),onChanged:enabled?set:null)),
       SizedBox(width:54,child:Text((suffix=='%'?(value*100).round():value.round()).toString()+suffix)),
     ]));
     void use(PhotoBrush927 b)=>controls.change(()=>controls.brush927=b);
     return SizedBox.expand(child:Column(children:[
      if(settings) Padding(padding:const EdgeInsets.symmetric(horizontal:10),child:Row(children:[
       Expanded(child:Text(settings?avsMessage822(context,'gui.734490ac0a69f823'):avsMessage822(context,'gui.fbb83a209932e6ac'),style:Theme.of(context).textTheme.titleMedium)),
       IconButton(isSelected:settings,tooltip:avsMessage822(context,'gui.734490ac0a69f823'),onPressed:()=>setState(()=>settings=!settings),
         icon:const Icon(Icons.tune),key:const ValueKey('brush-928-back')),
      ])),
      Expanded(child:settings ? SingleChildScrollView(primary:false,padding:const EdgeInsets.symmetric(horizontal:8),child:Column(
       crossAxisAlignment:CrossAxisAlignment.start,children:[
         Text(avsMessage822(context,'gui.d2f3f28ca4199ea5')),
        Center(child:CustomPaint(size:const Size(92,48),painter:_Tip927(v))),
        field('サイズ',controls.width,1,5000,' px',(x)=>controls.change(()=>controls.width=x)),
        field('硬さ',v.hardness,0,1,'%',(x)=>use(v.withSettings(hardness:x))),
        field('角度',v.angle,-180,180,'°',(x)=>use(v.withSettings(angle:x))),
        field('真円率',v.roundness,.05,1,'%',(x)=>use(v.withSettings(roundness:x))),
        field('間隔',v.spacing,.02,2,'%',(x)=>use(v.withSettings(spacing:x))),
        CheckboxListTile(key:const ValueKey('brush-927-pressure-flow'),dense:true,contentPadding:EdgeInsets.zero,
          title: Text(avsMessage822(context,'gui.6bfe374074e4d185')),value:v.pressureFlow,onChanged:enabled?(on)=>use(v.withSettings(pressureFlow:on)):null),
       ])) : Column(children:[
        Padding(padding:const EdgeInsets.fromLTRB(9,4,10,6),child:Row(children:[
          CustomPaint(size:const Size.square(78),painter:_Dial928(v)),
          const SizedBox(width:10),
          Expanded(child:Column(children:[
            Row(children:[ Expanded(child:Text(avsMessage822(context,'gui.b9f7a52a255a1aa3'))),SizedBox(width:78,child:TextFormField(
              key:ValueKey('brush-size-input-${controls.width}'),initialValue:'${controls.width.round()}',
              keyboardType:TextInputType.number,enabled:enabled,
              decoration:const InputDecoration(suffixText:'px',isDense:true,contentPadding:EdgeInsets.symmetric(vertical:3,horizontal:5),border:OutlineInputBorder()),
              onFieldSubmitted:(raw){final x=double.tryParse(raw);if(x!=null&&x.isFinite){
                controls.change(()=>controls.width=x.clamp(1.0,5000.0).toDouble());}}))]),
            SizedBox(height:26,child:Slider(value:photoBrushTrackPosition933(controls.width),onChanged:enabled?(x)=>controls.change(()=>controls.width=photoBrushSizeAtTrack933(x)):null)),
            Row(children:[ Expanded(child:Text(avsMessage822(context,'gui.3cebf0ec1b600e1c'))),Text('${(100*v.hardness).round()} %')]),
            SizedBox(height:26,child:Slider(value:v.hardness,onChanged:enabled?(x)=>use(v.withSettings(hardness:x)):null)),
          ])),
         ])),
         const Divider(height:1),
         Padding(padding:const EdgeInsets.fromLTRB(9,4,6,4),child:Row(children:[
          Expanded(child:TextField(controller:filter,
           key:const ValueKey('brush-928-search'),onChanged:(_)=>setState((){}),
           decoration: InputDecoration(isDense:true,prefixIcon:Icon(Icons.search,size:16),prefixIconConstraints:BoxConstraints.tightFor(width:26),
             border:OutlineInputBorder(),contentPadding:EdgeInsets.all(5),hintText:avsMessage822(context,'gui.3c2220c03a030f40')))),
          const SizedBox(width:15),
          IconButton(tooltip:avsMessage822(context,'gui.734490ac0a69f823'),onPressed:()=>setState(()=>settings=true),icon:const Icon(Icons.tune,size:18),key:const ValueKey('brush-928-settings')),
         ])),
         Expanded(child:_catalog(context)),
         const Divider(height:1),
         SizedBox(height:39,child:Row(children:[
          IconButton(isSelected:grid,tooltip:grid?avsMessage822(context,'gui.87da835bc87bd559'):avsMessage822(context,'gui.973d93fed0b51e7f'),
            onPressed:()=>setState(()=>grid=!grid),icon:Icon(grid?Icons.view_list:Icons.grid_view,size:17)),
          Expanded(child:Slider(min:.65,max:1.55,value:cardScale,onChanged:(x)=>setState(()=>cardScale=x))),
          Text(avsFormat822(context,'format.cce327bb04bece30',{'v1': (controls.brushLibrary934.length).toString()}),style:const TextStyle(fontSize:11)),
          const SizedBox(width:12),
         ])),
      ])),
     ]));
   }))],
 );
 Widget preview934(BrushPreset928 p,bool stroke){
  if(!controls.nativeBrush934)return CustomPaint(size:const Size.square(23),painter:_Tip927(p.brush,stroke:stroke));
  return FutureBuilder<ui.Image?>(future:PhotoNativeBrush934.thumbnail(p,stroke),builder:(context,shot){
    final im=shot.data;
    return im==null?const SizedBox.shrink():RawImage(image:im,fit:BoxFit.contain);
  });
 }
 Widget _catalog(BuildContext context){
  final q=filter.text.toLowerCase().trim();
  final defs=controls.brushLibrary934.where((p)=>p.name.toLowerCase().contains(q)||p.group.toLowerCase().contains(q)).toList();
  if(defs.isEmpty)return Center(child:Text(controls.nativeBrushError934??avsMessage822(context,'gui.9b3d484a72ed786d')));
  Widget card(BrushPreset928 p){
   final current=p.name==controls.brushPreset933;
   return Semantics(button:true,selected:current,label:p.name,child:InkWell(
    key:ValueKey('brush-927-preset-'+p.name),onTap:enabled?(){
     controls.change((){final flow=controls.brush927.flow;controls.brush927=controls.nativeBrush934||p.brush.buildRate>0?p.brush:p.brush.withSettings(flow:flow);controls.brushPreset933=p.name;if(!p.keepsSize)controls.width=p.size;});
    }:null,child:Container(height:grid?43*cardScale:math.max(31,33*cardScale),padding:const EdgeInsets.symmetric(horizontal:4,vertical:2),
      color:current?Theme.of(context).colorScheme.secondaryContainer:null,
      child:grid?Tooltip(message:p.name,child:Column(children:[
       Expanded(child:preview934(p,false)),Text('${p.size.round()}',style:const TextStyle(fontSize:9)),
      ])):Row(children:[
       const SizedBox(width:29),
       Container(width:88*cardScale,height:23*cardScale,
        decoration:BoxDecoration(color:const Color(0xff3d3d3d),border:Border.all(color:const Color(0xff232323))),
        child:preview934(p,true)),
       const SizedBox(width:5),
       Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisAlignment:MainAxisAlignment.center,children:[
        Text(p.name,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:11,height:1.08)),
        Text('${p.size.round()} px',style:TextStyle(fontSize:10,height:1.02,color:Theme.of(context).colorScheme.onSurfaceVariant)),
       ])),
      ]))));
  }
  return ListView(primary:false,padding:const EdgeInsets.fromLTRB(7,0,7,6),children:[
    for(final group in defs.map((p)=>p.group).toSet()) ...[
      InkWell(onTap:()=>setState((){if(!open.remove(group))open.add(group);}),
       child:SizedBox(height:30,child:Row(children:[
        Icon(open.contains(group)||q.isNotEmpty?Icons.expand_more:Icons.chevron_right,size:16),
        const Icon(Icons.folder_outlined,size:16),const SizedBox(width:5),
        Text(group,style:const TextStyle(fontSize:12)),const Spacer(),
        Text(avsFormat822(context,'format.cce327bb04bece30',{'v1': (defs.where((p) => p.group == group).length).toString()}),style:const TextStyle(fontSize:10)),const SizedBox(width:10),
       ]))),
      if(open.contains(group)||q.isNotEmpty)
        if(grid) Wrap(children:[for(final p in defs.where((p)=>p.group==group))SizedBox(width:47*cardScale,child:card(p))])
        else ...[for(final p in defs.where((p)=>p.group==group))card(p)],
    ],
  ]);
 }

}
class _Tip927 extends CustomPainter {
 const _Tip927(this.profile,{this.stroke=false});
 final bool stroke;
 final PhotoBrush927 profile;
 @override void paint(Canvas canvas,Size size){
   const color=Color(0xfff2f2f2);
   if(!stroke){
     drawPhotoDab927(canvas,(center:size.center(Offset.zero),radius:size.shortestSide*.43,alpha:1,direction:0),profile,color);
     return;
   }
   canvas.save();canvas.clipRect(Offset.zero&size);
   final raw=[for(var i=0;i<=26;i++)
     (Offset(8+(size.width-16)*i/26,size.height*(.50-.17*math.sin(i*2*math.pi/25))),.25+.75*(1-(i-13).abs()/13))];
   for(final dab in photoBrushDabs927(raw, size.height*.59,profile))drawPhotoDab927(canvas,dab,profile,color);
   canvas.restore();
 }
 @override bool shouldRepaint(covariant _Tip927 old)=>old.profile!=profile;
}

const _sizeTrack928=[(0.0,1.0),(.25,51.0),(.5,100.0),(.75,197.0),(.8,275.0),(.875,437.0),(.9,480.0),(.95,2165.0),(1.0,5000.0)];
double photoBrushTrackPosition933(double size){
 final px=size.clamp(1.0,5000.0);
 for(var i=1;i<_sizeTrack928.length;i++){
   final a=_sizeTrack928[i-1],b=_sizeTrack928[i];
   if(px>b.$2)continue;
   final f=i==8?math.log(px/a.$2)/math.log(b.$2/a.$2):(px-a.$2)/(b.$2-a.$2);
   return a.$1+(b.$1-a.$1)*f;
 }return 1;
}
double photoBrushSizeAtTrack933(double t){
 for(var i=1;i<_sizeTrack928.length;i++){
   final a=_sizeTrack928[i-1],b=_sizeTrack928[i];
   if(t>b.$1)continue;
   final f=(t-a.$1)/(b.$1-a.$1);
   return i==8?a.$2*math.pow(b.$2/a.$2,f):a.$2+(b.$2-a.$2)*f;
 }return 5000;
}

class _Dial928 extends CustomPainter{
 const _Dial928(this.brush);
 final PhotoBrush927 brush;
 @override void paint(Canvas canvas,Size size){
   final center=size.center(Offset.zero),r=size.shortestSide*.46;
   canvas.save();canvas.translate(center.dx,center.dy);
   canvas.drawCircle(Offset.zero,r,Paint()..color=const Color(0xff636363));
   canvas.drawCircle(Offset.zero,r,Paint()..color=const Color(0xff757575)..style=PaintingStyle.stroke);
   canvas.rotate(brush.angle*math.pi/180);
   canvas.drawOval(Rect.fromCenter(center:Offset.zero,width:2*r-7,height:(2*r-7)*brush.roundness),
     Paint()..color=const Color(0xfff3f3f3)..strokeWidth=1.4..style=PaintingStyle.stroke);
   final blue=Paint()..color=const Color(0xff3988de)..strokeWidth=1.5;
   canvas.drawLine(Offset.zero,Offset(r-2,0),blue);
   canvas.drawPath(Path()..moveTo(r-2,0)..lineTo(r-9,-3)..lineTo(r-9,3)..close(),blue);
   for(final sign in [-1,1]){
     final point=Offset(0,sign*(r-3.5)*brush.roundness);
     canvas.drawCircle(point,3.4,blue);canvas.drawCircle(point,2.3,Paint()..color=Colors.white);
   }
   canvas.restore();
 }
 @override bool shouldRepaint(covariant _Dial928 old)=>old.brush!=brush;
}
