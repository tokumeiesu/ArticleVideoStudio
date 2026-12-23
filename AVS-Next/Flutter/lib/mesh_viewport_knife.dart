part of 'mesh_editor.dart';

/// Orthographic editor picking, in the same transformed space as MeshPainter.
/// Canonical edge fractions are independent of camera angle and face winding.
class MeshKnifeViewport {
  MeshKnifeViewport(this.source,this.view,this.size):camera=source.vertices.map((p)=>view.transform(source.transform(p))).toList(){screen=camera.map((p)=>view.project(p,size)).toList();}
  final MeshDocument source;final MeshView view;final Size size;
  final List<List<double>> camera;late final List<Offset> screen;
  Offset project(List<double> p)=>view.project(view.transform(source.transform(p)),size);
  List<double> edgePosition((int,int) e,double t)=>List.generate(3,(i)=>source.vertices[e.$1][i]*(1-t)+source.vertices[e.$2][i]*t);
  /// Returns triangle index, interpolated camera depth and source-local point.
  (int,double,List<double>)? front(Offset point,{Iterable<int>? candidates}){
    (int,double,List<double>)? best;
    for(final i in candidates??Iterable<int>.generate(source.faces.length)){
      final f=source.faces[i],a=screen[f[0]],b=screen[f[1]],c=screen[f[2]],area=MeshKnife.cross(a,b,c);
      if(area.abs()<1e-8)continue;
      final w=[MeshKnife.cross(point,b,c)/area,MeshKnife.cross(a,point,c)/area,MeshKnife.cross(a,b,point)/area];
      if(w.any((x)=>x< -1e-7||x>1+1e-7))continue;
      final z=List.generate(3,(j)=>camera[f[j]][2]*w[j]).fold<double>(0,(s,x)=>s+x);
      if(best!=null&&(candidates==null?z<=best.$2:z<best.$2))continue;
      best=(i,z,List.generate(3,(k)=>List.generate(3,(j)=>source.vertices[f[j]][k]*w[j]).fold<double>(0,(s,x)=>s+x)));
    }return best;
  }
  /// Only explicit eligible edges, never a hidden triangulation diagonal.
  /// Pick nearest visible interior position; optional exact midpoint snap.
  ((int,int),double)? snap(Offset point,Iterable<(int,int)> eligible,{bool midpoint=false}){
    final candidates=<((int,int),double,double,double,Offset)>[];
    for(final e in eligible){final a=screen[e.$1],b=screen[e.$2],d=b-a;if(d.distanceSquared<4)continue;
      final r=point-a,raw=(r.dx*d.dx+r.dy*d.dy)/d.distanceSquared;
      final t=midpoint ? .5 : raw;if(t<=.001||t>=.999)continue;
      final q=a+d*t,dist=(q-point).distance;if(dist>12)continue;
      final z=camera[e.$1][2]*(1-t)+camera[e.$2][2]*t;candidates.add((e,t,dist,z,q));
    }
    candidates.sort((a,b)=>a.$3.compareTo(b.$3));
    ((int,int),double)? best;double? distance,depth;
    for(final c in candidates){if(distance!=null&&c.$3>distance+.5)break;final hit=front(c.$5);
      if(hit==null||hit.$2>c.$4+1e-6)continue;
      if(best==null||c.$4>depth!+1e-6){best=(c.$1,c.$2);distance??=c.$3;depth=c.$4;}
    }return best;
  }
  Offset? interior(MeshKnife knife,Offset point){final hit=front(point);if(hit==null||!knife.selected.contains(hit.$1))return null;final q=knife.project(hit.$3);return knife.inside(q)?q:null;}
}

class _ViewportKnifeDialog extends StatefulWidget {
  const _ViewportKnifeDialog(this.source,this.selection,this.initialView,{this.single,this.chain});
  final MeshDocument source;final Set<int> selection;final MeshView initialView;final MeshKnife? single;final MeshChainKnife? chain;
  @override State<_ViewportKnifeDialog> createState()=>_ViewportKnifeDialogState();
}
class _ViewportKnifeDialogState extends State<_ViewportKnifeDialog>{
  late MeshView view=widget.initialView;bool midpoint=false,pan=false,reverse=false;
  final hits=<((int,int),double)>[],bends=<Offset>[];
  MeshDocument? candidate;String error='';
  Iterable<(int,int)> get eligible{
    final chain=widget.chain;
    if(chain!=null){if(hits.isEmpty)return reverse?chain.endsAt:chain.starts;if(hits.length<=chain.shared.length)return [reverse?chain.shared.reversed.elementAt(hits.length-1):chain.shared[hits.length-1]];if(hits.length==chain.chain.length)return reverse?chain.starts:chain.endsAt;return const [];}
    final keys=MeshChainKnife.keys(widget.single!);return hits.isEmpty?keys:hits.length==1?keys.where((e)=>e!=hits.first.$1):const [];
  }
  bool get complete=>hits.length==(widget.chain==null?2:widget.chain!.chain.length+1);
  void evaluate(){candidate=null;error='';if(!complete)return;try{final chain=widget.chain;if(chain!=null){final ordered=reverse?hits.reversed.toList():hits;candidate=chain.cut(ordered.first.$1,ordered.last.$1,ordered.map((h)=>h.$2).toList());}else{final k=widget.single!,keys=MeshChainKnife.keys(k),a=keys.indexOf(hits.first.$1),b=keys.indexOf(hits.last.$1);double local(int i,double t)=>k.loop[i]<k.loop[(i+1)%k.loop.length]?t:1-t;candidate=k.cut(a,local(a,hits.first.$2),b,local(b,hits.last.$2),bends);}}on FormatException catch(e){error=e.message;}}
  void tap(Offset point,Size size){if(complete)return;final vp=MeshKnifeViewport(widget.source,view,size),hit=vp.snap(point,eligible,midpoint:midpoint);setState((){
    if(hit!=null){hits.add(hit);evaluate();return;}
    final k=widget.single;if(k!=null&&hits.length==1){final p=vp.interior(k,point);if(p!=null&&bends.length<8){bends.add(p);error='';return;}}
    error='表示中の黄色い候補辺をタップしてください（面内点は単一面のみ・最大8点）';
  });}
  void undoPoint(){setState((){if(complete||widget.chain!=null||bends.isEmpty){if(hits.isNotEmpty)hits.removeLast();}else{bends.removeLast();}evaluate();});}
  @override Widget build(BuildContext context){final chain=widget.chain,k=widget.single,colors=Theme.of(context).colorScheme;
    final message=complete?'切断経路を確認して確定してください':hits.isEmpty?'始点の境界辺をタップ':chain==null?'面内点または終点辺をタップ':'次の黄色い共有辺・終点辺をタップ';
    return AlertDialog(scrollable:true,title: Text(avsMessage822(context,'gui.ddb80e93fc69a3a8')),content:SizedBox(width:560,child:Column(mainAxisSize:MainAxisSize.min,children:[
      Text(message),Text(avsFormat822(context,'format.914d970fb2deb49c',{'v1': (hits.length).toString(), 'v2': (chain == null ? 2 : chain.chain.length + 1).toString(), 'v3': (bends.length).toString()})),
      AspectRatio(aspectRatio:1.4,child:LayoutBuilder(builder:(_,c){final size=Size(c.maxWidth,c.maxHeight),vp=MeshKnifeViewport(widget.source,view,size),path=<List<double>>[];
        if(hits.isNotEmpty){path.add(vp.edgePosition(hits.first.$1,hits.first.$2));if(k!=null){path.addAll(bends.map(k.unproject));}path.addAll(hits.skip(1).map((h)=>vp.edgePosition(h.$1,h.$2)));}
        return GestureDetector(behavior:HitTestBehavior.opaque,onTapUp:(d)=>tap(d.localPosition,size),onPanUpdate:(d)=>setState(()=>view=pan?view.edit(pan:view.pan+d.delta):view.edit(yaw:view.yaw+d.delta.dx*.6,pitch:(view.pitch+d.delta.dy*.6).clamp(-180.0,180.0).toDouble())),child:MeshTextureImages(textures:widget.source.textureMaps,builder:(im)=>CustomPaint(painter:MeshPainter(widget.source,false,mode:MeshMode.face,picked:widget.selection,view:view,textures:im,logical:true),foregroundPainter:_ViewportKnifeOverlay(vp,eligible.toList(),path))));
      })),
      Row(children:[ Text(avsMessage822(context,'gui.3072c2b88154c8df')),Expanded(child:Slider(min:.5,max:5,value:view.zoom,onChanged:(v)=>setState(()=>view=view.edit(zoom:v))))]),
      Wrap(spacing:4,children:[FilterChip(label: Text(avsMessage822(context,'gui.60d590833369548e')),selected:pan,onSelected:(v)=>setState(()=>pan=v)),FilterChip(label: Text(avsMessage822(context,'gui.81a23405035ea8f0')),selected:midpoint,onSelected:(v)=>setState(()=>midpoint=v)),if(chain!=null)FilterChip(label: Text(avsMessage822(context,'gui.9f5e2bd93cc9fad6')),selected:reverse,onSelected:hits.isNotEmpty?null:(v)=>setState(()=>reverse=v)),TextButton(onPressed:()=>setState(()=>view=widget.initialView),child: Text(avsMessage822(context,'gui.d91f7f231a457287')))]),
      Wrap(spacing:4,children:[for(final p in const [('正面',0.0,0.0),('背面',0.0,180.0),('右',0.0,90.0),('左',0.0,-90.0),('上',90.0,0.0),('下',-90.0,0.0),('斜め',25.0,35.0)])TextButton(onPressed:()=>setState(()=>view=view.edit(pitch:p.$2,yaw:p.$3)),child:Text(p.$1))]),
      Wrap(spacing:4,children:[TextButton(onPressed:hits.isEmpty?null:undoPoint,child: Text(avsMessage822(context,'gui.0bcab87970e6a230'))),TextButton(onPressed:hits.isEmpty?null:()=>setState((){hits.clear();bends.clear();evaluate();}),child: Text(avsMessage822(context,'gui.9701f9bc2917b347')))]),
      if(error.isNotEmpty)Text(error,style:TextStyle(color:colors.error)),if(candidate!=null)Text(avsFormat822(context,'format.f7726d0d2fc8dcbb',{'v1': (candidate!.vertices.length).toString(), 'v2': (candidate!.faces.length).toString()})),
       Text(avsMessage822(context,'gui.b014ec70b909d7f7')),
    ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:candidate==null?null:()=>Navigator.pop(context,candidate),child: Text(avsMessage822(context,'gui.c309675ec7d5e9ce')))]);
  }
}
class _ViewportKnifeOverlay extends CustomPainter{
  _ViewportKnifeOverlay(this.vp,this.edges,this.path);final MeshKnifeViewport vp;final List<(int,int)> edges;final List<List<double>> path;
  @override void paint(Canvas canvas,Size size){canvas.save();canvas.clipRect(Offset.zero&size);final guide=Paint()..color=Colors.yellowAccent..strokeWidth=2,cut=Paint()..color=Colors.lightGreenAccent..strokeWidth=3;
    for(final e in edges){canvas.drawLine(vp.screen[e.$1],vp.screen[e.$2],guide);}
    final p=path.map(vp.project).toList();for(var i=1;i<p.length;i++){canvas.drawLine(p[i-1],p[i],cut);}for(final q in p){canvas.drawCircle(q,4,cut);}canvas.restore();}
  @override bool shouldRepaint(covariant _ViewportKnifeOverlay old)=>true;
}
