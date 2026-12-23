part of 'mesh_editor.dart';

enum MeshWeightBrush { draw, subtract, smooth }

/// Rest-space vertex painting, with a frozen per-stroke weight snapshot.
class MeshWeightPaint {
  static double weight(List<(int,double)> row,int id)=>row.fold<double>(0,(s,w)=>s+(w.$1==id?w.$2:0));
  static List<(int,double)> distribute(List<(int,double)> row,int id,double target,int? fallback){
    final w=target.clamp(0.0,1.0).toDouble();
    if((weight(row,id)-w).abs()<1e-10)return row;
    final other=row.where((p)=>p.$1!=id).toList()..sort((a,b){final c=b.$2.compareTo(a.$2);return c==0?a.$1.compareTo(b.$1):c;});
    final keep=other.take(w>0?3:4).toList();
    if(keep.isEmpty&&w<1){if(fallback==null||fallback==id)return row;keep.add((fallback,1.0));}
    final sum=keep.fold<double>(0,(s,p)=>s+p.$2);
    return [if(w>0)(id,w),if(w<1)for(final p in keep)(p.$1,p.$2*(1-w)/sum)];
  }
  static List<int> mirrorPairs(List<List<double>> vertices){
    // Ambiguous or missing matches are excluded. Reciprocal matching is required.
    final result=List<int>.filled(vertices.length,-1);
    for(var i=0;i<vertices.length;i++){
      final p=vertices[i];int match=-1;
      for(var j=0;j<vertices.length;j++){final q=vertices[j];if((p[0]+q[0]).abs()>1e-6||(p[1]-q[1]).abs()>1e-6||(p[2]-q[2]).abs()>1e-6)continue;if(match!=-1){match=-2;break;}match=j;}
      if(match>=0)result[i]=match;
    }
    return List.generate(result.length,(i)=>result[i]>=0&&result[result[i]]==i?result[i]:-1);
  }
  static MeshSkin apply(MeshDocument doc,int joint,List<double> coverage,{required MeshWeightBrush mode,required double target,int? mirrorJoint}){
    final skin=doc.skin,rig=doc.armature;
    if(skin==null||rig==null||!rig.byId.containsKey(joint)||(mirrorJoint!=null&&!rig.byId.containsKey(mirrorJoint))||coverage.length!=doc.vertices.length||coverage.any((v)=>!v.isFinite||v<0||v>1)||!target.isFinite||target<0||target>1)throw const FormatException('ウェイトブラシ設定不正');
    final old=skin.rows,rows=old.toList(),neighbors=List.generate(old.length,(_)=><int>{});
    for(final f in doc.faces){for(var k=0;k<3;k++){final a=f[k],b=f[(k+1)%3];neighbors[a].add(b);neighbors[b].add(a);}}
    final pairs=mirrorJoint==null?null:mirrorPairs(doc.vertices);
    void edit(int i,int id,double alpha){if(alpha<=0)return;final current=weight(old[i],id),adj=neighbors[i];final goal=mode==MeshWeightBrush.smooth?(adj.isEmpty?current:adj.fold<double>(0,(s,j)=>s+weight(old[j],id))/adj.length):mode==MeshWeightBrush.subtract?0.0:target;
      final desired=current+(goal-current)*alpha;int? fallback;var distance=double.infinity;
      if(desired<1&&!old[i].any((w)=>w.$1!=id)){for(final j in rig.joints){if(j.id==id)continue;final d=MeshArmature._sub(doc.vertices[i],rig.world[j.id]!);final d2=MeshDocument.dot(d,d);if(d2<distance||(d2==distance&&(fallback==null||j.id<fallback))){distance=d2;fallback=j.id;}}}
      rows[i]=distribute(old[i],id,desired,fallback);
    }
    for(var i=0;i<rows.length;i++){
      final j=pairs?[i]??-1;
      if(j<0||j==i){edit(i,joint,coverage[i]);continue;}
      if(i>j)continue;
      // Strongest primary coverage wins; ties use stable vertex order.
      final primary=coverage[i]>=coverage[j]?i:j,secondary=primary==i?j:i,alpha=coverage[primary];
      edit(primary,joint,alpha);edit(secondary,mirrorJoint!,alpha);
    }
    if(List.generate(rows.length,(i)=>identical(rows[i],old[i])).every((v)=>v))return skin;
    return MeshSkin._(rows,skin.pose);
  }
  static List<double> strokeCoverage(MeshDocument doc,MeshView view,Size size,List<(Offset,double)> points,{required double diameter,required double strength,required bool pressure,bool through=false}){
    if(size.isEmpty||!size.width.isFinite||!size.height.isFinite||points.isEmpty||points.length>2048||!diameter.isFinite||diameter<2||diameter>128||!strength.isFinite||strength<0||strength>1||points.any((p)=>!p.$1.dx.isFinite||!p.$1.dy.isFinite||!p.$2.isFinite||p.$2<0||p.$2>1))throw const FormatException('ウェイトストローク不正');
    final vp=MeshKnifeViewport(doc,view,size),coverage=List<double>.filled(doc.vertices.length,0),visible=<int,bool>{};
    var dabs=0,work=0;
    void dab(Offset p,double force){if(++dabs>2048||dabs*doc.vertices.length>8000000)throw const FormatException('ストローク上限：短く分けてください');final f=pressure?force:1.0,r=diameter*.5*(.25+.75*f);if(f<=0||strength<=0)return;
      for(var i=0;i<coverage.length;i++){final q=vp.screen[i];if(!(Offset.zero&size).contains(q))continue;final t=1-(q-p).distance/r;if(t<=0)continue;final alpha=strength*f*t*t*(3-2*t);if(alpha<=coverage[i])continue;
        if(!through&&!visible.putIfAbsent(i,(){work+=doc.faces.length;if(work>34000000)throw const FormatException('可視性計算上限');final front=vp.front(q);return front!=null&&front.$2<=vp.camera[i][2]+1e-6;}))continue;
        coverage[i]=alpha;
      }
    }
    var prev=points.first;dab(prev.$1,prev.$2);final spacing=math.max(1.0,diameter*.1);var remaining=spacing;
    for(final next in points.skip(1)){final delta=next.$1-prev.$1,len=delta.distance;if(!len.isFinite)throw const FormatException('入力距離不正');var at=remaining;while(at<=len){final t=at/len;dab(prev.$1+delta*t,prev.$2+(next.$2-prev.$2)*t);at+=spacing;}remaining=at-len;prev=next;}
    if(points.length>1)dab(prev.$1,prev.$2);
    return coverage;
  }
  static Color heat(double w){final t=w.clamp(0.0,1.0).toDouble()*4;const colors=[Color(0xff1236c4),Color(0xff16c8ed),Color(0xff24bd55),Color(0xffffdc32),Color(0xffe32323)];final i=math.min(3,t.floor());return Color.lerp(colors[i],colors[i+1],t-i)!;}
}

class _WeightHeatPainter extends CustomPainter{
  _WeightHeatPainter(this.doc,this.view,this.joint);final MeshDocument doc;final MeshView view;final int joint;
  @override void paint(Canvas canvas,Size size){canvas.clipRect(Offset.zero&size);canvas.drawColor(const Color(0xff24262e),BlendMode.src);final vp=MeshKnifeViewport(doc,view,size),skin=doc.skin!;
    final colors=skin.rows.map((row)=>MeshWeightPaint.heat(MeshWeightPaint.weight(row,joint))).toList();
    final depths=doc.faces.map((f)=>f.fold<double>(0,(s,i)=>s+vp.camera[i][2])).toList();final order=List.generate(doc.faces.length,(i)=>i)..sort((a,b){final c=depths[a].compareTo(depths[b]);return c==0?a.compareTo(b):c;});
    for(final i in order){final f=doc.faces[i],p=f.map((j)=>vp.screen[j]).toList();final mesh=ui.Vertices(ui.VertexMode.triangles,p,colors:f.map((j)=>colors[j]).toList());canvas.drawVertices(mesh,BlendMode.modulate,Paint()..color=Colors.white);mesh.dispose();}
  }
  @override bool shouldRepaint(covariant _WeightHeatPainter old)=>old.doc!=doc||old.view!=view||old.joint!=joint;
}
class _MeshWeightPaintDialog extends StatefulWidget{
  const _MeshWeightPaintDialog(this.source,this.initialView,this.initialJoint);final MeshDocument source;final MeshView initialView;final int initialJoint;
  @override State<_MeshWeightPaintDialog> createState()=>_MeshWeightPaintDialogState();
}
class _MeshWeightPaintDialogState extends State<_MeshWeightPaintDialog>{
  late MeshDocument doc=widget.source;late MeshView view=widget.initialView;late int joint=widget.initialJoint,mirrorJoint=joint;
  final undo=<MeshDocument>[],redo=<MeshDocument>[],points=<(Offset,double)>[];MeshWeightBrush mode=MeshWeightBrush.draw;
  bool pressure=true,orbit=false,through=false,mirror=false;double diameter=48,strength=.5,target=1;int? pointer;Size? strokeSize;String error='';
  double force(PointerEvent e){if(e.kind!=ui.PointerDeviceKind.stylus&&e.kind!=ui.PointerDeviceKind.invertedStylus)return 1;final span=e.pressureMax-e.pressureMin;return span>1e-6?((e.pressure-e.pressureMin)/span).clamp(0.0,1.0).toDouble():1;}
  void push(List<MeshDocument> list,MeshDocument d){list.add(d);while(list.length>8)list.removeAt(0);}
  void step(List<MeshDocument> from,List<MeshDocument> to){if(pointer!=null||from.isEmpty)return;setState((){push(to,doc);doc=from.removeLast();error='';});}
  void start(PointerDownEvent e,Size size){if(pointer!=null||e.kind==ui.PointerDeviceKind.mouse&&e.buttons!=kPrimaryButton)return;setState((){pointer=e.pointer;strokeSize=size;error='';points..clear()..add((e.localPosition,force(e)));});}
  void move(PointerMoveEvent e,Size size){if(pointer!=e.pointer)return;setState((){if(size!=strokeSize||points.length>=2048){pointer=null;points.clear();error='表示サイズ変更またはストローク上限';return;}if(orbit){view=view.edit(yaw:view.yaw+e.delta.dx*.5,pitch:(view.pitch+e.delta.dy*.5).clamp(-89.0,89.0).toDouble());return;}if((points.last.$1-e.localPosition).distance>=.5||(points.last.$2-force(e)).abs()>=.05)points.add((e.localPosition,force(e)));});}
  void finish(int id,{bool cancel=false}){if(pointer!=id)return;setState((){if(!cancel&&!orbit){try{final coverage=MeshWeightPaint.strokeCoverage(doc,view,strokeSize!,points,diameter:diameter,strength:strength,pressure:pressure,through:through);final next=MeshWeightPaint.apply(doc,joint,coverage,mode:mode,target:target,mirrorJoint:mirror?mirrorJoint:null);if(!identical(next,doc.skin)){final result=doc.withSkin(next);push(undo,doc);doc=result;redo.clear();}else{error='変更対象の頂点がありません';}}on FormatException catch(e){error=e.message;}}pointer=null;points.clear();});}
  @override Widget build(BuildContext context){final active=pointer!=null,rig=doc.armature!;Widget select(int id,void Function(int) change)=>DropdownButton<int>(isExpanded:true,value:id,items:[for(final j in rig.hierarchy)DropdownMenuItem(value:j.id,child:Text('${j.name} #${j.id}',overflow:TextOverflow.ellipsis))],onChanged:active?null:(v)=>setState(()=>change(v!)));
    return Dialog(child:SizedBox(width:760,height:math.min(740.0,MediaQuery.sizeOf(context).height*.88),child:Padding(padding:const EdgeInsets.all(10),child:Column(children:[
       Text(avsMessage822(context,'gui.c2dd2f7de4b16256')),
      Row(children:[ Text(avsMessage822(context,'gui.7ebe8e1795567873')),Expanded(child:select(joint,(v){joint=v;if(!mirror)mirrorJoint=v;})),if(mirror)...[ Text(avsMessage822(context,'gui.b5d3eaa710a0774a')),Expanded(child:select(mirrorJoint,(v)=>mirrorJoint=v))]]),
      Wrap(spacing:4,runSpacing:2,children:[for(final m in MeshWeightBrush.values)ChoiceChip(label:Text(['描画','削除','平滑化'][m.index]),selected:mode==m,onSelected:active?null:(_)=>setState(()=>mode=m)),FilterChip(label: Text(avsMessage822(context,'gui.9cfd3b00946d487c')),selected:mirror,onSelected:active?null:(v)=>setState(()=>mirror=v)),FilterChip(label: Text(avsMessage822(context,'gui.eb4537806b906e19')),selected:through,onSelected:active?null:(v)=>setState(()=>through=v)),FilterChip(label: Text(avsMessage822(context,'gui.c9fdbe253fee958b')),selected:pressure,onSelected:active?null:(v)=>setState(()=>pressure=v)),FilterChip(label: Text(avsMessage822(context,'gui.cb60a90c04a861c0')),selected:orbit,onSelected:active?null:(v)=>setState(()=>orbit=v)),IconButton(tooltip:'Undo',onPressed:active||undo.isEmpty?null:()=>step(undo,redo),icon:const Icon(Icons.undo)),IconButton(tooltip:'Redo',onPressed:active||redo.isEmpty?null:()=>step(redo,undo),icon:const Icon(Icons.redo))]),
      Expanded(child:LayoutBuilder(builder:(context,c){final size=Size(c.maxWidth,c.maxHeight);return Listener(behavior:HitTestBehavior.opaque,onPointerDown:(e)=>start(e,size),onPointerMove:(e)=>move(e,size),onPointerUp:(e)=>finish(e.pointer),onPointerCancel:(e)=>finish(e.pointer,cancel:true),child:CustomPaint(painter:_WeightHeatPainter(doc,view,joint),foregroundPainter:_SurfaceBrushOverlay(orbit?const []:points.toList(),diameter,Colors.white,pressure),child:const SizedBox.expand()));})),
      Row(children:[const Text('0 '),Expanded(child:Container(height:10,decoration:BoxDecoration(gradient:LinearGradient(colors:List.generate(5,(i)=>MeshWeightPaint.heat(i/4))))),),const Text(' 1')]),
      SizedBox(height:96,child:SingleChildScrollView(child:Column(children:[for(final s in [('ブラシ径',diameter,2.0,128.0,(double v)=>diameter=v),('強度',strength,0.0,1.0,(double v)=>strength=v),('目標',target,0.0,1.0,(double v)=>target=v),('倍率',view.zoom,.5,5.0,(double v)=>view=view.edit(zoom:v))])Row(children:[SizedBox(width:64,child:Text(s.$1)),Expanded(child:Slider(min:s.$3,max:s.$4,value:s.$2.clamp(s.$3,s.$4).toDouble(),onChanged:active?null:(v)=>setState(()=>s.$5(v)))),Text(s.$2.toStringAsFixed(2))])]))),
      Text(error.isEmpty?avsMessage822(context,'gui.1384584407f6f279'):error,maxLines:2,overflow:TextOverflow.ellipsis,style:TextStyle(color:error.isEmpty?null:Theme.of(context).colorScheme.error)),
      Row(mainAxisAlignment:MainAxisAlignment.end,children:[TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),FilledButton(onPressed:active||identical(doc,widget.source)?null:()=>Navigator.pop(context,doc),child: Text(avsMessage822(context,'gui.26f3161d96c7ddfc')))])
    ]))));
  }
}
