part of 'mesh_editor.dart';

/// A local plane and uniformly scaled 2D coordinates; no camera-dependent cut.
class MeshKnife {
  MeshKnife(this.source,Set<int> selection):selected=Set.unmodifiable(selection){
    if(source.hasModifiers)throw const FormatException('先にモディファイアを適用してください');
    source._boundaries(source.faces);
    partition=source.logicalTopology._partition;
    if(partition.any((g)=>g.any(selected.contains)&&!g.every(selected.contains)))throw const FormatException('論理面全体を選択してください');
    final patch=source._planarPatch(selected);loop=patch.$1;normal=patch.$2;uvAt=patch.$3;material=patch.$4;
    if(loop.length>32)throw const FormatException('ナイフは32境界頂点までです');
    origin=source.vertices[loop.first];u=MeshUv.unit(MeshUv.sub(source.vertices[loop[1]],origin));v=MeshUv.cross(normal,u);
    scale=loop.map((i)=>math.sqrt(MeshUv.dot(MeshUv.sub(source.vertices[i],origin),MeshUv.sub(source.vertices[i],origin)))).reduce(math.max);
    boundary=loop.map((i)=>project(source.vertices[i])).toList();
  }
  final MeshDocument source;final Set<int> selected;
  late final List<List<int>> partition;late final List<int> loop;late final List<double> normal,origin,u,v;
  late final Offset Function(List<double>) uvAt;late final int material;late final double scale;late final List<Offset> boundary;
  static const eps=1e-9;
  Offset project(List<double> p){final q=MeshUv.sub(p,origin);return Offset(MeshUv.dot(q,u)/scale,MeshUv.dot(q,v)/scale);}
  List<double> unproject(Offset p)=>List.generate(3,(k)=>origin[k]+scale*(u[k]*p.dx+v[k]*p.dy));
  Offset edgePoint(int i,double t)=>Offset.lerp(boundary[i],boundary[(i+1)%loop.length],t)!;
  static double cross(Offset a,Offset b,Offset c)=>(b.dx-a.dx)*(c.dy-a.dy)-(b.dy-a.dy)*(c.dx-a.dx);
  static bool hit(Offset a,Offset b,Offset c,Offset d)=>MeshCurveTube.sectionHit([a.dx,a.dy],[b.dx,b.dy],[c.dx,c.dy],[d.dx,d.dy]);
  bool inside(Offset p)=>p.dx.isFinite&&p.dy.isFinite&&List.generate(boundary.length,(i)=>cross(boundary[i],boundary[(i+1)%boundary.length],p)).every((x)=>x>1e-7);
  /// Ear clipping permits collinear boundary vertices but never emits a zero-area triangle.
  static List<List<int>> triangles(List<int> ids,Offset Function(int) at){
    final r=List<int>.of(ids),out=<List<int>>[];
    while(r.length>3){var found=false;for(var i=0;i<r.length;i++){
      final a=r[(i+r.length-1)%r.length],b=r[i],c=r[(i+1)%r.length],x=at(a),y=at(b),z=at(c);
      if(cross(x,y,z)<=eps||r.any((j)=>j!=a&&j!=b&&j!=c&&cross(x,y,at(j))>=-eps&&cross(y,z,at(j))>=-eps&&cross(z,x,at(j))>=-eps))continue;
      out.add([a,b,c]);r.removeAt(i);found=true;break;
    }if(!found)throw const FormatException('ナイフの三角形化に失敗しました');}
    if(r.length!=3||cross(at(r[0]),at(r[1]),at(r[2]))<=eps)throw const FormatException('ナイフ面が退化します');out.add(r);return out;
  }
  List<Offset> _validatePath(int first,double t,int last,double s,List<Offset> bends){
    if(first<0||last<0||first>=loop.length||last>=loop.length||first==last||!t.isFinite||!s.isFinite||t<=.001||t>=.999||s<=.001||s>=.999||bends.length>8||!bends.every(inside))throw const FormatException('異なる辺の内側と最大8個の面内点を指定してください');
    final path=[edgePoint(first,t),...bends,edgePoint(last,s)];
    for(var i=0;i<path.length;i++){for(var j=i+1;j<path.length;j++){if((path[i]-path[j]).distance<=1e-6)throw const FormatException('ナイフ点が重複しています');}if(i>0&&i+1<path.length&&cross(path[i-1],path[i],path[i+1]).abs()<=eps)throw const FormatException('直線上の中間点・折り返しを除いてください');}
    for(var i=0;i+1<path.length;i++){for(var j=i+2;j+1<path.length;j++){if(hit(path[i],path[i+1],path[j],path[j+1]))throw const FormatException('ナイフ経路が自己交差しています');}}
    return path;
  }
  MeshDocument cut(int first,double t,int last,double s,List<Offset> bends)=>_cutMany(source,[(this,first,t,last,s,bends)]);
  /// Register crossings once on the original mesh before rebuilding any face.
  static MeshDocument _cutMany(MeshDocument source,List<(MeshKnife,int,double,int,double,List<Offset>)> plans){
    if(plans.isEmpty||plans.length>16)throw const FormatException('ナイフは最大16面です');
    final partition=source.logicalTopology._partition,selected=<int>{},vertices=[...source.vertices],splits=<(int,int),(int,double)>{};
    final patches=<(MeshKnife,List<int>,List<int>)>[];
    int append(List<double> p){if(vertices.length>=MeshDocument.maxVertices)throw const FormatException('メッシュ上限');vertices.add(p);return vertices.length-1;}
    int split(MeshKnife k,int edge,double fraction){final a=k.loop[edge],b=k.loop[(edge+1)%k.loop.length],key=MeshWeights.key(a,b),f=a<b?fraction:1-fraction,old=splits[key];
      if(old!=null){if((old.$2-f).abs()>1e-9)throw const FormatException('共有辺の切断位置が一致しません');return old.$1;}
      final id=append(List.generate(3,(j)=>source.vertices[key.$1][j]+(source.vertices[key.$2][j]-source.vertices[key.$1][j])*f));splits[key]=(id,f);return id;
    }
    for(final (k,first,t,last,s,bends) in plans){
      if(!identical(k.source,source)||k.selected.any(selected.contains))throw const FormatException('切断面が重複しています');selected.addAll(k.selected);
      final path=k._validatePath(first,t,last,s,bends),x=split(k,first,t),y=split(k,last,s),pathIds=[x,...path.skip(1).take(path.length-2).map((p)=>append(k.unproject(p))),y];
      List<int> arc(int a,int b,int start,int end){final r=<int>[start];var i=(a+1)%k.loop.length;while(true){r.add(k.loop[i]);if(i==b)break;i=(i+1)%k.loop.length;}r.add(end);return r;}
      final left=[...arc(first,last,x,y),...pathIds.reversed.skip(1).take(pathIds.length-2)],right=[...arc(last,first,y,x),...pathIds.skip(1).take(pathIds.length-2)];
      patches.add((k,left,right));
    }
    for(final (k,left,right) in patches){final ids={...left,...right};for(var i=0;i<k.loop.length;i++){final split=splits[MeshWeights.key(k.loop[i],k.loop[(i+1)%k.loop.length])];if(split!=null&&!ids.contains(split.$1))throw const FormatException('選択面に余分な切断点があります');}}
    final faces=<List<int>>[],groups=<List<int>>[],materials=<int>[],uv=source.uv==null?null:<Offset>[];
    void add(List<int> f,int m,Offset Function(int) tex,List<int> group){if(faces.length>=MeshDocument.maxFaces)throw const FormatException('メッシュ上限');group.add(faces.length);faces.add(f);materials.add(m);uv?.addAll(f.map(tex));}
    for(final ids in partition){if(ids.any(selected.contains))continue;final group=<int>[];
      for(final i in ids){final f=source.faces[i],poly=<int>[],coords=<int,Offset>{};
        for(var j=0;j<3;j++){final a=f[j],b=f[(j+1)%3],key=MeshWeights.key(a,b),cut=splits[key],ua=source.uv?[3*i+j]??Offset.zero,ub=source.uv?[3*i+(j+1)%3]??Offset.zero;poly.add(a);coords[a]=ua;if(cut!=null){poly.add(cut.$1);coords[cut.$1]=Offset.lerp(ua,ub,a<b?cut.$2:1-cut.$2)!;}}
        if(poly.length==3){add(f,source.slotAt(i),(j)=>coords[j]!,group);continue;}
        final o=vertices[f[0]],a=MeshUv.unit(MeshUv.sub(vertices[f[1]],o)),n=MeshUv.unit(MeshDocument.normal(vertices,f)),b=MeshUv.cross(n,a);
        final extent=f.map((j)=>math.sqrt(MeshUv.dot(MeshUv.sub(vertices[j],o),MeshUv.sub(vertices[j],o)))).reduce(math.max);
        Offset local(int j){final q=MeshUv.sub(vertices[j],o);return Offset(MeshUv.dot(q,a)/extent,MeshUv.dot(q,b)/extent);}
        for(final tri in triangles(poly,local)){add(tri,source.slotAt(i),(j)=>coords[j]!,group);}
      }groups.add(group);
    }
    for(final (k,left,right) in patches){for(final poly in [left,right]){final group=<int>[];for(final tri in triangles(poly,(i)=>k.project(vertices[i]))){add(tri,k.material,(j)=>k.uvAt(vertices[j]),group);}groups.add(group);}}
    // Uncut edge weights remain untouched; divided edges inherit their parent's value.
    Map<(int,int),double> marks(Map<(int,int),double> m){final out=<(int,int),double>{};for(final e in m.entries){final k=e.key,split=splits[k];if(split==null){out[k]=e.value;}else{out[MeshWeights.key(k.$1,split.$1)]=e.value;out[MeshWeights.key(k.$2,split.$1)]=e.value;}}return out;}
    final w=source.weights,weights=MeshWeights(edgeCrease:marks(w.edgeCrease),edgeBevel:marks(w.edgeBevel),vertexCrease:w.vertexCrease,vertexBevel:w.vertexBevel);
    source._boundaries(faces);return source.geometry(vertices,faces,assignments:materials,uvMapping:uv,logicalMapping:groups,weightMapping:weights);
  }
}

class _KnifeDialog extends StatefulWidget {
  const _KnifeDialog(this.knife);final MeshKnife knife;
  @override State<_KnifeDialog> createState()=>_KnifeDialogState();
}
class _KnifeDialogState extends State<_KnifeDialog>{
  int start=0,end=1;double t=.5,s=.5;final bends=<Offset>[];
  @override Widget build(BuildContext context){final k=widget.knife;MeshDocument? candidate;String error='';try{candidate=k.cut(start,t,end,s,bends);}on FormatException catch(e){error=e.message;}
    final result=candidate;
    return AlertDialog(scrollable:true,title: Text(avsMessage822(context,'gui.d7c1ab7e438dd6f8')),content:SizedBox(width:400,child:Column(mainAxisSize:MainAxisSize.min,children:[
       Text(avsMessage822(context,'gui.072b878daf01b1c0')),
      for(final first in [true,false])...[
        Row(children:[Text(first?avsMessage822(context,'gui.87e903f5b52cb48a'):avsMessage822(context,'gui.ce02ad947c68e527')),const SizedBox(width:8),Expanded(child:DropdownButton<int>(isExpanded:true,value:first?start:end,items:[for(var i=0;i<k.loop.length;i++)DropdownMenuItem(value:i,child:Text(avsFormat822(context,'format.ba5a7ed66afbbf4e',{'v1': (i + 1).toString(), 'v2': (k.loop[i]).toString(), 'v3': (k.loop[(i + 1) % k.loop.length]).toString()})))],onChanged:(v){if(v!=null)setState((){if(first){start=v;}else{end=v;}});}))]),
        Slider(min:.01,max:.99,value:first?t:s,onChanged:(v)=>setState((){if(first){t=v;}else{s=v;}})),
      ],
      SizedBox(height:230,width:double.infinity,child:LayoutBuilder(builder:(_,c){final size=Size(c.maxWidth,c.maxHeight),map=_KnifeMap(k.boundary,size);return GestureDetector(behavior:HitTestBehavior.opaque,onTapUp:(d){final p=map.fromScreen(d.localPosition);if(bends.length<8&&k.inside(p))setState(()=>bends.add(p));},child:CustomPaint(painter:_KnifePainter(k,map,[k.edgePoint(start,t),...bends,k.edgePoint(end,s)],Theme.of(context).colorScheme)));})),
      Wrap(spacing:4,children:[TextButton(onPressed:bends.isEmpty?null:()=>setState(()=>bends.removeLast()),child: Text(avsMessage822(context,'gui.4ecde93c06a43396'))),TextButton(onPressed:bends.isEmpty?null:()=>setState(bends.clear),child: Text(avsMessage822(context,'gui.a073beae528a1aaa')))]),
      Text(avsFormat822(context,'format.999a97eb0f22de7d',{'v1': (bends.length).toString()})),if(error.isNotEmpty)Text(error,style:TextStyle(color:Theme.of(context).colorScheme.error)),if(result!=null)Text(avsFormat822(context,'format.c7972767bc9a9e02',{'v1': (result.vertices.length).toString(), 'v2': (result.faces.length).toString()})),
    ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:result==null?null:()=>Navigator.pop(context,result),child: Text(avsMessage822(context,'gui.c309675ec7d5e9ce')))]);
  }
}
class _KnifeMap {
  _KnifeMap(List<Offset> p,Size size){final minX=p.map((q)=>q.dx).reduce(math.min),maxX=p.map((q)=>q.dx).reduce(math.max),minY=p.map((q)=>q.dy).reduce(math.min),maxY=p.map((q)=>q.dy).reduce(math.max);center=Offset((minX+maxX)/2,(minY+maxY)/2);screen=Offset(size.width/2,size.height/2);factor=math.max(1.0,math.min((size.width-40)/(maxX-minX),(size.height-40)/(maxY-minY)));}
  late final Offset center,screen;late final double factor;
  Offset toScreen(Offset p)=>screen+Offset(p.dx-center.dx,center.dy-p.dy)*factor;
  Offset fromScreen(Offset p)=>center+Offset(p.dx-screen.dx,screen.dy-p.dy)/factor;
}
class _KnifePainter extends CustomPainter {
  _KnifePainter(this.k,this.map,this.path,this.colors);final MeshKnife k;final _KnifeMap map;final List<Offset> path;final ColorScheme colors;
  @override void paint(Canvas canvas,Size size){final points=k.boundary.map(map.toScreen).toList(),poly=Path()..addPolygon(points,true);canvas.drawPath(poly,Paint()..color=colors.primaryContainer);canvas.drawPath(poly,Paint()..color=colors.outline..style=PaintingStyle.stroke..strokeWidth=1.5);
    for(var i=0;i<points.length;i++){final p=(points[i]+points[(i+1)%points.length])/2,txt=TextPainter(text:TextSpan(text:'${i+1}',style:TextStyle(color:colors.onPrimaryContainer,fontSize:12)),textDirection:TextDirection.ltr)..layout();txt.paint(canvas,p-Offset(txt.width/2,txt.height/2));}
    final q=path.map(map.toScreen).toList();canvas.drawPath(Path()..addPolygon(q,false),Paint()..color=colors.tertiary..style=PaintingStyle.stroke..strokeWidth=2);for(final p in q){canvas.drawCircle(p,4,Paint()..color=colors.tertiary);}
  }
  @override bool shouldRepaint(covariant _KnifePainter oldDelegate)=>true;
}
