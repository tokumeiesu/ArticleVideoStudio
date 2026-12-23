part of 'mesh_editor.dart';

/// Orthographic screen-space brush, projected back into per-corner UVs.
/// All mutations are confined to a temporary RGB buffer until stroke commit.
class MeshSurfacePaint {
  MeshSurfacePaint(this.source,this.slot,this.view,this.size){
    if(slot<0||slot>source.slots.length||source.uv==null||size.isEmpty||!size.width.isFinite||!size.height.isFinite)throw const FormatException('3Dペイント設定不正');
    final uv=source.uv!;
    final vp=MeshKnifeViewport(source,view,size);
    for(var i=0;i<source.faces.length;i++){
      final f=source.faces[i],p=f.map((j)=>vp.screen[j]).toList(),z=f.map((j)=>vp.camera[j][2]).toList();
      final u=uv.sublist(i*3,i*3+3).map((q)=>Offset(q.dx,1-q.dy)).toList();
      final t=_SurfaceTriangle(i,p,z,u,source.slotAt(i)==slot);
      if(t.target&&(u.any((q)=>q.dx<0||q.dx>1||q.dy<0||q.dy>1)||t.uvArea.abs()<1e-12))throw const FormatException('3Dペイントには0～1内の非退化UVが必要です');
      if(t.area.abs()<1e-8)continue;
      final rect=t.bounds.intersect(Offset.zero&size);if(rect.isEmpty)continue;
      final x0=(rect.left/32).floor(),x1=(rect.right/32).floor(),y0=(rect.top/32).floor(),y1=(rect.bottom/32).floor();
      for(var y=y0;y<=y1;y++){for(var x=x0;x<=x1;x++){if(++_entries>500000)throw const FormatException('3Dペイント投影容量上限');_bins.putIfAbsent((x,y),()=>[]).add(t);}}
    }
  }
  final MeshDocument source;final int slot;final MeshView view;final Size size;
  final _bins=<(int,int),List<_SurfaceTriangle>>{};int _entries=0;
  Iterable<_SurfaceTriangle> _at(Offset p)=>_bins[((p.dx/32).floor(),(p.dy/32).floor())]??const <_SurfaceTriangle>[];
  (int,Offset)? pick(Offset p){final hit=_front(p,()=>{});return hit==null||!hit.$1.target?null:(hit.$1.index,hit.$1.map(hit.$2,hit.$1.uv));}
  (_SurfaceTriangle,List<double>,double)? _front(Offset p,void Function() tick){
    (_SurfaceTriangle,List<double>,double)? best;
    for(final t in _at(p)){tick();final w=t.weights(p,t.screen,t.area);if(!t.inside(w))continue;final depth=t.depth(w);if(best==null||depth>best.$3+1e-9||(depth-best.$3).abs()<=1e-9&&t.index>best.$1.index)best=(t,w,depth);}
    return best;
  }
  /// Samples use logical screen pixels and normalized pressure. No UV-space
  /// interpolation across seams: every dab projects independently to visible faces.
  MeshTexture stroke(MeshTexture initial,List<(Offset,double)> points,{required double diameter,required Color color,double opacity=1,double hardness=.75,bool pressure=true,bool Function(Offset)? allowed}){
    if(points.isEmpty||points.length>2048||!diameter.isFinite||diameter<2||diameter>128||!opacity.isFinite||opacity<0||opacity>1||!hardness.isFinite||hardness<0||hardness>1||points.any((p)=>!p.$1.dx.isFinite||!p.$1.dy.isFinite||!p.$2.isFinite||p.$2<0||p.$2>1))throw const FormatException('3Dブラシ入力不正');
    final w=initial.width,h=initial.height,base=initial.copyRgba(),out=Uint8List.fromList(base),coverage=Uint8List(w*h);
    final argb=color.toARGB32(),ink=[(argb>>16)&255,(argb>>8)&255,argb&255];int work=0,dabs=0;bool changed=false;
    void tick(){if(++work>8000000)throw const FormatException('ストローク計算上限：短く分けるかブラシを小さくしてください');}
    void dab(Offset p,double force){
      if(++dabs>2048)throw const FormatException('ストローク点数上限：短く分けてください');
      if(pressure&&force<=0)return;
      final f=pressure?force:1.0,radius=diameter*.5*(.25+.75*f),box=Rect.fromCircle(center:p,radius:radius);
      final clipped=box.intersect(Offset.zero&size);if(clipped.isEmpty)return;
      final candidates=<_SurfaceTriangle>{};
      for(var y=(clipped.top/32).floor();y<=(clipped.bottom/32).floor();y++){for(var x=(clipped.left/32).floor();x<=(clipped.right/32).floor();x++){candidates.addAll(_bins[(x,y)]??const []);}}
      for(final t in candidates){tick();if(!t.target||!t.bounds.overlaps(box))continue;
        // Affine map of the brush bounding square gives a conservative UV box.
        final q=[box.topLeft,box.topRight,box.bottomLeft,box.bottomRight].map((s)=>t.map(t.weights(s,t.screen,t.area),t.uv)).toList();
        final uvBox=_SurfaceTriangle.rect(q).intersect(_SurfaceTriangle.rect(t.uv)).intersect(const Rect.fromLTWH(0,0,1,1));if(uvBox.isEmpty)continue;
        final x0=(uvBox.left*w).floor().clamp(0,w-1).toInt(),x1=(uvBox.right*w).floor().clamp(0,w-1).toInt(),y0=(uvBox.top*h).floor().clamp(0,h-1).toInt(),y1=(uvBox.bottom*h).floor().clamp(0,h-1).toInt();
        for(var y=y0;y<=y1;y++){for(var x=x0;x<=x1;x++){tick();final uv=Offset((x+.5)/w,(y+.5)/h),b=t.weights(uv,t.uv,t.uvArea);if(!t.inside(b))continue;
          final s=t.map(b,t.screen),dist=(s-p).distance/radius;if(dist>1||!(Offset.zero&size).contains(s)||(allowed!=null&&!allowed(s)))continue;
          final hit=_front(s,tick);if(hit==null||hit.$1.index!=t.index)continue;
          final falloff=hardness>=1||dist<=hardness?1.0:(1-dist)/(1-hardness);
          final a=(255*opacity*f*falloff).round().clamp(0,255).toInt(),i=y*w+x;if(a<=coverage[i])continue;coverage[i]=a;
          for(var k=0;k<3;k++){final j=i*4+k;out[j]=(base[j]*(255-a)+ink[k]*a+127)~/255;if(out[j]!=base[j])changed=true;}
        }}
      }
    }
    var previous=points.first;dab(previous.$1,previous.$2);
    for(final next in points.skip(1)){final distance=(next.$1-previous.$1).distance,steps=math.max(1,(distance/math.max(1,diameter*.1)).ceil());if(steps>2048-dabs)throw const FormatException('ストローク点数上限：短く分けてください');for(var i=1;i<=steps;i++){final t=i/steps;dab(previous.$1+(next.$1-previous.$1)*t,previous.$2+(next.$2-previous.$2)*t);}previous=next;}
    return changed?MeshTexture.fromRgba(w,h,out):initial;
  }
}
class _SurfaceTriangle {
  _SurfaceTriangle(this.index,this.screen,this.z,this.uv,this.target):area=MeshKnife.cross(screen[0],screen[1],screen[2]),uvArea=MeshKnife.cross(uv[0],uv[1],uv[2]),bounds=rect(screen);
  final int index;final List<Offset> screen,uv;final List<double> z;final bool target;final double area,uvArea;final Rect bounds;
  static Rect rect(List<Offset> p)=>Rect.fromLTRB(p.map((q)=>q.dx).reduce(math.min),p.map((q)=>q.dy).reduce(math.min),p.map((q)=>q.dx).reduce(math.max),p.map((q)=>q.dy).reduce(math.max));
  List<double> weights(Offset p,List<Offset> a,double den)=>[MeshKnife.cross(p,a[1],a[2])/den,MeshKnife.cross(a[0],p,a[2])/den,MeshKnife.cross(a[0],a[1],p)/den];
  bool inside(List<double> w)=>w.every((v)=>v>=-1e-7&&v<=1+1e-7);
  Offset map(List<double> w,List<Offset> p)=>p[0]*w[0]+p[1]*w[1]+p[2]*w[2];
  double depth(List<double> w)=>z[0]*w[0]+z[1]*w[1]+z[2]*w[2];
}

class _MeshSurfacePaintDialog extends StatefulWidget {
  const _MeshSurfacePaintDialog(this.source,this.slot,this.initialView);
  final MeshDocument source;final int slot;final MeshView initialView;
  @override State<_MeshSurfacePaintDialog> createState()=>_MeshSurfacePaintDialogState();
}
class _MeshSurfacePaintDialogState extends State<_MeshSurfacePaintDialog>{
  late MeshDocument preview=widget.source;late MeshTexture image=preview.ownTexture(widget.slot)!;
  late MeshView view=widget.initialView;final undo=<MeshTexture>[],redo=<MeshTexture>[];final points=<(Offset,double)>[];
  Color color=Colors.black;double diameter=24,opacity=1,hardness=.75;bool pressure=true,orbit=false;int? pointer;Size? strokeSize;String error='';
  double force(PointerEvent e){if(e.kind!=ui.PointerDeviceKind.stylus&&e.kind!=ui.PointerDeviceKind.invertedStylus)return 1;final span=e.pressureMax-e.pressureMin;return span>1e-6?((e.pressure-e.pressureMin)/span).clamp(0.0,1.0).toDouble():1;}
  void push(List<MeshTexture> list,MeshTexture t){list.add(t);while(list.length>8)list.removeAt(0);}
  void setImage(MeshTexture t){preview=widget.source.withTexture(t,slot:widget.slot);image=t;}
  void start(PointerDownEvent e,Size size){if(pointer!=null||e.buttons!=kPrimaryButton&&e.kind==ui.PointerDeviceKind.mouse)return;setState((){pointer=e.pointer;strokeSize=size;error='';points..clear()..add((e.localPosition,force(e)));});}
  void move(PointerMoveEvent e,Size size){if(pointer!=e.pointer)return;setState((){if(strokeSize!=size){pointer=null;points.clear();error='表示サイズが変わったため取り消しました';return;}if(orbit){view=view.edit(yaw:view.yaw+e.delta.dx*.5,pitch:(view.pitch+e.delta.dy*.5).clamp(-89.0,89.0).toDouble());return;}if(points.length>=2048){pointer=null;points.clear();error='ストローク点数上限：短く分けてください';return;}if((points.last.$1-e.localPosition).distance>=.5||(points.last.$2-force(e)).abs()>=.05)points.add((e.localPosition,force(e)));});}
  void finish(int id,{bool cancel=false}){if(pointer!=id)return;setState((){if(!cancel&&!orbit){try{final result=MeshSurfacePaint(preview,widget.slot,view,strokeSize!).stroke(image,points,diameter:diameter,color:color,opacity:opacity,hardness:hardness,pressure:pressure);if(!result.same(image)){final before=image;setImage(result);push(undo,before);redo.clear();}else{error='描画対象の可視テクセルがありません（材質・UV・倍率を確認）';}}on FormatException catch(e){error=e.message;}}pointer=null;points.clear();});}
  void step(List<MeshTexture> from,List<MeshTexture> to){if(pointer!=null||from.isEmpty)return;setState((){push(to,image);setImage(from.removeLast());error='';});}
  @override Widget build(BuildContext context){final active=pointer!=null;return Dialog(child:SizedBox(width:760,height:math.min(740.0,MediaQuery.sizeOf(context).height*.88),child:Padding(padding:const EdgeInsets.all(10),child:Column(children:[
     Text(avsMessage822(context,'gui.ff7443a753ab9d78')),
    Wrap(spacing:4,runSpacing:2,children:[IconButton(tooltip:avsMessage822(context,'gui.f92cfcd6d3ec1759'),onPressed:active?null:()async{final c=await showColorCircle(context,color);if(mounted&&c!=null)setState(()=>color=c);},icon:Icon(Icons.circle,color:color)),FilterChip(label: Text(avsMessage822(context,'gui.cb60a90c04a861c0')),selected:orbit,onSelected:active?null:(v)=>setState(()=>orbit=v)),FilterChip(label: Text(avsMessage822(context,'gui.c9fdbe253fee958b')),selected:pressure,onSelected:active?null:(v)=>setState(()=>pressure=v)),IconButton(tooltip:'Undo',onPressed:active||undo.isEmpty?null:()=>step(undo,redo),icon:const Icon(Icons.undo)),IconButton(tooltip:'Redo',onPressed:active||redo.isEmpty?null:()=>step(redo,undo),icon:const Icon(Icons.redo)),IconButton(tooltip:avsMessage822(context,'gui.26c13a56037f8c3d'),onPressed:active?null:()=>setState(()=>view=widget.initialView),icon:const Icon(Icons.center_focus_strong))]),
    Expanded(child:LayoutBuilder(builder:(context,c){final size=Size(c.maxWidth,c.maxHeight);return Listener(behavior:HitTestBehavior.opaque,onPointerDown:(e)=>start(e,size),onPointerMove:(e)=>move(e,size),onPointerUp:(e)=>finish(e.pointer),onPointerCancel:(e)=>finish(e.pointer,cancel:true),child:MeshTextureImages(textures:preview.textureMaps,builder:(im)=>CustomPaint(painter:MeshPainter(preview,false,view:view,textures:im),foregroundPainter:_SurfaceBrushOverlay(orbit?const []:points.toList(),diameter,color,pressure))));})),
    SizedBox(height:100,child:SingleChildScrollView(child:Column(children:[for(final s in [( 'ブラシ px',diameter,2.0,128.0,(double v)=>diameter=v),('不透明度',opacity,0.0,1.0,(double v)=>opacity=v),('硬さ',hardness,0.0,1.0,(double v)=>hardness=v),('倍率',view.zoom,.5,5.0,(double v)=>view=view.edit(zoom:v))])Row(children:[SizedBox(width:80,child:Text(s.$1)),Expanded(child:Slider(value:s.$2.clamp(s.$3,s.$4).toDouble(),min:s.$3,max:s.$4,onChanged:active?null:(v)=>setState(()=>s.$5(v))),),Text(s.$2.toStringAsFixed(2))])]))),
    Text(error.isEmpty?avsFormat822(context,'format.791f3dc3a438b933',{'v1': (widget.slot).toString()}):error,maxLines:2,overflow:TextOverflow.ellipsis,style:TextStyle(color:error.isEmpty?null:Theme.of(context).colorScheme.error)),
    Row(mainAxisAlignment:MainAxisAlignment.end,children:[TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),FilledButton(onPressed:active||image.same(widget.source.ownTexture(widget.slot))?null:()=>Navigator.pop(context,image),child: Text(avsMessage822(context,'gui.26f3161d96c7ddfc')))])
  ]))));}
}
class _SurfaceBrushOverlay extends CustomPainter{
  _SurfaceBrushOverlay(this.points,this.diameter,this.color,this.pressure);final List<(Offset,double)> points;final double diameter;final Color color;final bool pressure;
  @override void paint(Canvas canvas,Size size){canvas.clipRect(Offset.zero&size);if(points.isEmpty)return;final last=points.last,paint=Paint()..color=color.withValues(alpha:.8)..strokeWidth=1.5..style=PaintingStyle.stroke;canvas.drawCircle(last.$1,diameter*.5*(pressure ? .25+.75*last.$2:1),paint);}
  @override bool shouldRepaint(covariant _SurfaceBrushOverlay old)=>true;
}
