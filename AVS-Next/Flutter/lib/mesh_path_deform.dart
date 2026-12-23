part of 'mesh_editor.dart';

/// Open sampled path, normalized longitudinal fit, rotation-minimizing frame.
/// The source is not resampled; array/subdivision stages can precede this stage.
class MeshPathDeform {
  static const initial=<List<double>>[[-2,0,0],[2,0,0]];
  static List<List<double>> parse(Object? raw){
    if(raw is! List||raw.length<2||raw.length>513)throw const FormatException('経路は2～513点です');
    final result=<List<double>>[];
    for(final p in raw){if(p is! List||p.length!=3||p.any((x)=>x is! num||!x.isFinite||x.abs()>4))throw const FormatException('経路の座標は±4以内です');result.add(List<double>.unmodifiable(p.map((x)=>(x as num).toDouble())));}
    final end=MeshUv.sub(result.first,result.last);if(MeshUv.dot(end,end)<1e-16)throw const FormatException('経路の始点と終点は異なる必要があります');
    frames(result);return List<List<double>>.unmodifiable(result);
  }
  static List<double> add(List<double> a,List<double> b)=>MeshCurveTube.add(a,b);
  static List<double> mul(List<double> a,double b)=>MeshCurveTube.mul(a,b);
  static List<double> mix(List<double> a,List<double> b,double t)=>add(mul(a,1-t),mul(b,t));
  static ({List<double> lengths,List<List<double>> segments,List<List<double>> tangents,List<List<double>> normals}) frames(List<List<double>> points,{int axis=0}){
    final lengths=<double>[0],segments=<List<double>>[];
    for(var i=1;i<points.length;i++){final d=MeshUv.sub(points[i],points[i-1]);segments.add(MeshCurveTube.unit(d));lengths.add(lengths.last+math.sqrt(MeshUv.dot(d,d)));}
    final tangents=List.generate(points.length,(i)=>i==0?segments.first:i==points.length-1?segments.last:MeshCurveTube.unit(add(segments[i-1],segments[i])));
    final seed=List<double>.filled(3,0)..[(axis+1)%3]=1;
    if(MeshUv.dot(seed,tangents.first).abs()>=.9){seed[(axis+1)%3]=0;seed[(axis+2)%3]=1;}
    final normals=[MeshCurveTube.unit(MeshUv.sub(seed,mul(tangents.first,MeshUv.dot(seed,tangents.first))))];
    for(var i=1;i<points.length;i++){normals.add(MeshCurveTube.transport(normals.last,tangents[i-1],tangents[i]));}
    return (lengths:lengths,segments:segments,tangents:tangents,normals:normals);
  }
  static List<List<double>> fromSpline(MeshCurveSpec s){
    if(s.closed)throw const FormatException('変形経路には開いたスプラインを指定してください');
    return parse(MeshCurveTube.path(s.controls,s.kind,s.resolution,s.weights,s.radii,s.tilts,false,s.trimStart,s.trimEnd,s.reverse,degree:s.degree,knots:s.knots).points);
  }
  static MeshDocument evaluate(MeshDocument d,int axis,double scale,List<List<double>> path){
    final frame=frames(path,axis:axis),lengths=frame.lengths,ts=frame.tangents,ns=frame.normals;
    final bs=List.generate(path.length,(i)=>MeshUv.cross(ts[i],ns[i]));
    final r=(axis+1)%3,b=(axis+2)%3;
    final lo=List.generate(3,(a)=>d.vertices.map((p)=>p[a]).reduce(math.min)),hi=List.generate(3,(a)=>d.vertices.map((p)=>p[a]).reduce(math.max));
    final span=hi[axis]-lo[axis];if(span<1e-8)throw const FormatException('変形軸方向の幅がありません');
    List<double> place(int i,double y,double z)=>add(path[i],add(mul(ns[i],y*scale),mul(bs[i],z*scale)));
    // The entire transverse bounding rectangle must progress on every segment.
    for(var i=0;i<path.length-1;i++){for(final y in [lo[r],hi[r]]){for(final z in [lo[b],hi[b]]){if(MeshUv.dot(MeshUv.sub(place(i+1,y,z),place(i,y,z)),frame.segments[i])<=1e-8)throw const FormatException('経路に対し断面が太すぎます。断面倍率を下げてください');}}}
    final out=<List<double>>[],rotations=<List<List<double>>>[];
    for(final p in d.vertices){
      final s=((p[axis]-lo[axis])/span).clamp(0.0,1.0).toDouble()*lengths.last;
      var j=1;while(j<lengths.length-1&&lengths[j]<s){j++;}final a=((s-lengths[j-1])/(lengths[j]-lengths[j-1])).clamp(0.0,1.0).toDouble();
      final t=MeshCurveTube.unit(mix(ts[j-1],ts[j],a)),n0=mix(ns[j-1],ns[j],a),n=MeshCurveTube.unit(MeshUv.sub(n0,mul(t,MeshUv.dot(t,n0)))),bin=MeshUv.cross(t,n);
      final q=add(mix(path[j-1],path[j],a),add(mul(n,p[r]*scale),mul(bin,p[b]*scale)));
      if(q.any((x)=>!x.isFinite||x.abs()>4))throw const FormatException('経路変形後の座標範囲外');out.add(q);rotations.add([t,n,bin]);
    }
    // Compare to the transported normal, accounting for longitudinal/transverse scale.
    final along=lengths.last/span;
    for(final f in d.faces){final old=MeshDocument.normal(d.vertices,f),next=MeshDocument.normal(out,f);var expected=<double>[0,0,0];for(final i in f){final axes=rotations[i];expected=add(expected,add(mul(axes[0],old[axis]/along),add(mul(axes[1],old[r]/scale),mul(axes[2],old[b]/scale))));}if(MeshUv.dot(next,next)<=1e-12||MeshUv.dot(expected,next)<=0)throw const FormatException('経路変形で面が反転・退化します。先に細分化してください');}
    return d.geometry(out,d.faces);
  }
}

/// A path snapshot can be authored without an external object or imported from AVSM.
class _PathDeformDialog extends StatefulWidget {
  const _PathDeformDialog(this.initial,this.sources);
  final List<List<double>> initial;
  final List<({String name,Future<MeshDocument> Function() load})> sources;
  @override State<_PathDeformDialog> createState()=>_PathDeformDialogState();
}
class _PathDeformDialogState extends State<_PathDeformDialog>{
  late List<List<double>> points=widget.initial.map((p)=>List<double>.of(p)).toList();
  int selected=0;String error='';bool loading=false;
  List<MeshCurveSpec> imported=[];
  void useRecipe(MeshCurveRecipe? recipe){
    final open=recipe?.splines.where((s)=>!s.closed).toList()??<MeshCurveSpec>[];
    if(open.isEmpty)throw const FormatException('開いたスプラインが保存されたカーブ素材が必要です');
    final sampled=MeshPathDeform.fromSpline(open.first);
    if(mounted)setState((){imported=open;points=sampled.map((p)=>List<double>.of(p)).toList();selected=0;error='';});
  }
  Future<void> importSource(int i)async{
    setState(()=>loading=true);try{final source=await widget.sources[i].load();if(mounted)useRecipe(source.curveRecipe);}catch(e){if(mounted)setState(()=>error='$e');}finally{if(mounted)setState(()=>loading=false);}
  }
  Future<void> importPath()async{
    setState(()=>loading=true);
    try{final file=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'AVSM カーブ素材',extensions:['avsm'],uniformTypeIdentifiers:['public.data'])]);if(file==null||!mounted)return;
      if(await file.length()>MeshDocument.maxBytes)throw const FormatException('AVSMが大きすぎます');
      final raw=jsonDecode(await file.readAsString());if(raw is! Map||!raw.containsKey('curve_recipe'))throw const FormatException('カーブ編集設定が保存されたAVSMが必要です');
      if(mounted)useRecipe(MeshCurveRecipe.parse(raw['curve_recipe']));
    }catch(e){if(mounted)setState(()=>error='$e');}finally{if(mounted)setState(()=>loading=false);}
  }
  void choose(MeshCurveSpec s){try{final p=MeshPathDeform.fromSpline(s);setState((){points=p.map((p)=>List<double>.of(p)).toList();selected=0;error='';});}on FormatException catch(e){setState(()=>error=e.message);}}
  @override Widget build(BuildContext context)=>AlertDialog(title: Text(avsMessage822(context,'gui.aa089cf4cca52a53')),content:SizedBox(width:400,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
    Wrap(spacing:4,children:[OutlinedButton(onPressed:loading?null:importPath,child: Text(avsMessage822(context,'gui.7aa2dd783f18d8c3'))),OutlinedButton(onPressed:loading?null:()=>setState((){points=MeshCurveTube.sample([[-2,0,0],[-1,1,0],[1,-1,0],[2,0,0]],'bezier',16,[1,1,1,1]);selected=0;}),child: Text(avsMessage822(context,'gui.34fba0686001d74d'))),OutlinedButton(onPressed:loading?null:()=>setState((){points=points.reversed.toList();selected=0;}),child: Text(avsMessage822(context,'gui.73728f04913dc377')))]),
    if(widget.sources.isNotEmpty)DropdownButton<int>(isExpanded:true,hint: Text(avsMessage822(context,'gui.833d556dae57e95a')),items:[for(var i=0;i<widget.sources.length;i++)DropdownMenuItem(value:i,child:Text(widget.sources[i].name,overflow:TextOverflow.ellipsis))],onChanged:loading?null:(i){if(i!=null)importSource(i);}),
    if(loading)const LinearProgressIndicator(),
    SizedBox(height:120,width:double.infinity,child:CustomPaint(painter:_PathPreview(points,selected,Theme.of(context).colorScheme))),
    if(imported.isNotEmpty)Wrap(spacing:4,children:[for(var i=0;i<imported.length;i++)TextButton(onPressed:loading?null:()=>choose(imported[i]),child:Text(avsFormat822(context,'format.92ae16c8d42c8971',{'v1': (i + 1).toString()})))]),
    Row(children:[IconButton(onPressed:selected>0?()=>setState(()=>selected--):null,icon:const Icon(Icons.chevron_left)),Expanded(child:Text(avsFormat822(context,'format.e0c3cf5eb7b8a0c0',{'v1': (selected + 1).toString(), 'v2': (points.length).toString()}))),IconButton(onPressed:selected<points.length-1?()=>setState(()=>selected++):null,icon:const Icon(Icons.chevron_right))]),
    for(var a=0;a<3;a++)Row(children:[Text(['X','Y','Z'][a]),Expanded(child:Slider(min:-4,max:4,value:points[selected][a],onChanged:loading?null:(v)=>setState(()=>points[selected][a]=v))),SizedBox(width:55,child:Text(points[selected][a].toStringAsFixed(3)))]),
    Wrap(spacing:4,children:[OutlinedButton(onPressed:points.length<513&&selected<points.length-1?()=>setState((){points.insert(selected+1,MeshPathDeform.mix(points[selected],points[selected+1],.5));selected++;}):null,child: Text(avsMessage822(context,'gui.db0bd1d37d9ccf41'))),OutlinedButton(onPressed:points.length>2?()=>setState((){points.removeAt(selected);selected=math.min(selected,points.length-1);}):null,child: Text(avsMessage822(context,'gui.b7b5ba393c008b99')))]),
     Text(avsMessage822(context,'gui.b96bd73d29a4bc41')),if(error.isNotEmpty)Text(error,style:TextStyle(color:Theme.of(context).colorScheme.error)),
  ]))),actions:[TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:loading?null:(){try{Navigator.pop(context,MeshPathDeform.parse(points));}on FormatException catch(e){setState(()=>error=e.message);}},child: Text(avsMessage822(context,'gui.27c55bf4ef6632d4')))]);
}

class _PathPreview extends CustomPainter{
  _PathPreview(List<List<double>> p,this.selected,this.colors):points=p.map((v)=>List<double>.of(v)).toList();
  final List<List<double>> points;final int selected;final ColorScheme colors;
  @override void paint(Canvas canvas,Size size){
    final a=Paint()..color=colors.outlineVariant..strokeWidth=1;
    canvas.drawLine(Offset(0,size.height/2),Offset(size.width,size.height/2),a);canvas.drawLine(Offset(size.width/2,0),Offset(size.width/2,size.height),a);
    Offset xy(List<double> p)=>size.center(Offset.zero)+Offset(p[0]+p[2]*.4,-p[1]+p[2]*.25)*(math.min(size.width,size.height)/10);
    final path=Path()..moveTo(xy(points.first).dx,xy(points.first).dy);for(final p in points.skip(1)){final q=xy(p);path.lineTo(q.dx,q.dy);}canvas.drawPath(path,Paint()..color=colors.primary..style=PaintingStyle.stroke..strokeWidth=2);
    for(var i=0;i<points.length;i++){canvas.drawCircle(xy(points[i]),i==selected?5:2,Paint()..color=i==selected?colors.tertiary:colors.primary);}
  }
  @override bool shouldRepaint(covariant _PathPreview oldDelegate)=>true;
}
