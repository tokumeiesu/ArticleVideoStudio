part of 'mesh_editor.dart';

class GeometryNodesEditor849 extends StatefulWidget{
  const GeometryNodesEditor849({super.key,required this.initial,required this.preview});
  final GeometryGraph849 initial;
  final MeshDocument Function(GeometryGraph849) preview;
  @override State<GeometryNodesEditor849> createState()=>_GeometryNodesEditor849State();
}

class _GeometryNodesEditor849State extends State<GeometryNodesEditor849>{
  late GeometryGraph849 graph=widget.initial;
  MeshDocument? evaluated;
  int? from,selected;
  String error='';
  @override void initState(){super.initState();refresh(graph);}
  void refresh(GeometryGraph849 next){
    graph=next;
    try{evaluated=widget.preview(next);error='';}catch(e){error=e.toString();evaluated=null;}
  }
  void change(GeometryGraph849 Function() f){
    setState((){try{refresh(f());}catch(e){error=e.toString();}});
  }
  void connect(int source,int receiver,int port){
    try{final next=graph.link(source,receiver,port);setState((){from=null;refresh(next);});}
    catch(e){setState(()=>error=e.toString());}
  }
  Future<void> values(GeometryNode849 n)async{
    final result=await showDialog<GeometryNode849>(context:context,builder:(_)=>_GeometryValues849(node:n));
    if(mounted&&result!=null&&graph.nodes.any((e)=>e.id==n.id)){
      change(()=>graph.set(result.copy(position:graph.node(n.id).position,inputs:graph.node(n.id).inputs)));
    }
  }
  static const available850=[GeometryKind849.translate_instances,GeometryKind849.scale_instances,GeometryKind849.set_position,GeometryKind849.flip_faces,GeometryKind849.subdivide_mesh,GeometryKind849.ico_sphere,GeometryKind849.merge_by_distance,GeometryKind849.cube,GeometryKind849.grid,GeometryKind849.uv_sphere,GeometryKind849.cylinder,GeometryKind849.cone,GeometryKind849.transform,GeometryKind849.join_geometry,
    GeometryKind849.mesh_to_points,GeometryKind849.distribute_points_on_faces,GeometryKind849.instance_on_points,GeometryKind849.realize_instances];
  Widget card(GeometryNode849 n)=>Positioned(left:n.position.dx,top:n.position.dy,width:176,
    child:Material(color:const Color(0xff313338),borderRadius:BorderRadius.circular(8),child:Column(mainAxisSize:MainAxisSize.min,children:[
      GestureDetector(behavior:HitTestBehavior.opaque,onTap:()=>setState(()=>selected=n.id),onPanUpdate:(v){
        final p=graph.node(n.id).position+v.delta;
        setState((){selected=n.id;graph=graph.set(graph.node(n.id).copy(position:Offset(p.dx.clamp(0,998).toDouble(),p.dy.clamp(0,750).toDouble())));});
      },child:Container(height:34,padding:const EdgeInsets.symmetric(horizontal:8),alignment:Alignment.centerLeft,
        decoration:BoxDecoration(color:selected==n.id?const Color(0xff487363):const Color(0xff274b40),borderRadius:const BorderRadius.vertical(top:Radius.circular(8))),
        child:Text(n.kind.label,style:const TextStyle(color:Colors.white,fontSize:12)))),
      if(n.kind!=GeometryKind849.group_output)SizedBox(height:29,child:Align(alignment:Alignment.centerRight,
        child:Draggable<int>(data:n.id,feedback:const Material(color:Colors.transparent,child:Icon(Icons.circle,color:Color(0xff67d5bb),size:14)),
          child:TextButton(key:ValueKey('geometry849-out-'+n.id.toString()),onPressed:()=>setState(()=>from=from==n.id?null:n.id),
            style:TextButton.styleFrom(foregroundColor:from==n.id?Colors.amber:const Color(0xff67d5bb),padding:const EdgeInsets.symmetric(horizontal:7),tapTargetSize:MaterialTapTargetSize.shrinkWrap),
            child:Text(n.kind.output850+'  ●',style:const TextStyle(fontSize:11)))))),
      for(var i=0;i<n.inputs.length;i++)SizedBox(height:29,child:Align(alignment:Alignment.centerLeft,
        child:Row(children:[Expanded(child:Align(alignment:Alignment.centerLeft,child:DragTarget<int>(onWillAcceptWithDetails:(v)=>v.data!=n.id,onAcceptWithDetails:(v)=>connect(v.data,n.id,i),
          builder:(context,candidates,rejected)=>TextButton(
            key:ValueKey('geometry849-in-'+n.id.toString()+'-'+i.toString()),onPressed:from!=null?()=>connect(from!,n.id,i):null,
            style:TextButton.styleFrom(foregroundColor:const Color(0xff67d5bb),disabledForegroundColor:Colors.white70,
              backgroundColor:candidates.isEmpty?null:const Color(0xff487363),padding:const EdgeInsets.symmetric(horizontal:7),tapTargetSize:MaterialTapTargetSize.shrinkWrap),
            child:Text('●  '+n.kind.input850(i),style:const TextStyle(fontSize:11)))))),
          if(n.kind==GeometryKind849.join_geometry)...[
            _joinButton877('入力を上へ',Icons.arrow_upward,i==0?null:()=>change(()=>graph.moveJoinInputUp877(n.id,i))),
            _joinButton877('入力を削除',Icons.close,n.inputs.length==1?null:()=>change(()=>graph.removeJoinInput877(n.id,i))),
          ],
        ]))),
      if(n.kind==GeometryKind849.join_geometry&&n.inputs.length<8)
        SizedBox(height:29,child:DragTarget<int>(
          onWillAcceptWithDetails:(v)=>v.data!=n.id,
          onAcceptWithDetails:(v)=>connect(v.data,n.id,n.inputs.length),
          builder:(context,candidates,rejected)=>TextButton(
            key:ValueKey('geometry877-join-add-'+n.id.toString()),
            onPressed:from==null||from==n.id?null:()=>connect(from!,n.id,n.inputs.length),
            style:TextButton.styleFrom(foregroundColor:const Color(0xff67d5bb),disabledForegroundColor:Colors.white70,
              backgroundColor:candidates.isEmpty?null:const Color(0xff487363),tapTargetSize:MaterialTapTargetSize.shrinkWrap),
            child: Text(avsMessage822(context,'gui.b7bed56b0be29bd0'),style:TextStyle(fontSize:11))))),
      if(n.kind==GeometryKind849.set_position)TextButton(onPressed:()=>values(n),
        style:TextButton.styleFrom(foregroundColor:Colors.white70,tapTargetSize:MaterialTapTargetSize.shrinkWrap),
        child:Text(avsMessage822(context,'gui.078e64953debc722')+n.a.map((v)=>v.toStringAsFixed(2)).join(' / '),style:const TextStyle(fontSize:11))),
      if(n.kind==GeometryKind849.subdivide_mesh)Row(mainAxisAlignment:MainAxisAlignment.center,children:[
        _joinButton877('レベルを下げる',Icons.remove,n.a[0]<=0?null:()=>change(()=>graph.set(n.copy(a:[n.a[0]-1,0,0])))),
        TextButton(onPressed:()=>values(n),child:Text(avsMessage822(context,'gui.d70e3839e31bc501')+n.a[0].toInt().toString(),style:const TextStyle(color:Colors.white70,fontSize:11))),
        _joinButton877('レベルを上げる',Icons.add,n.a[0]>=6?null:()=>change(()=>graph.set(n.copy(a:[n.a[0]+1,0,0])))),
      ]),
      if(n.kind.adjustable850&&n.kind!=GeometryKind849.subdivide_mesh&&n.kind!=GeometryKind849.set_position)TextButton(onPressed:()=>values(n),
        style:TextButton.styleFrom(foregroundColor:Colors.white70,tapTargetSize:MaterialTapTargetSize.shrinkWrap),
        child: Text(avsMessage822(context,'gui.d5d63528298a913c'),style:TextStyle(fontSize:11))),
    ])));
  Widget _joinButton877(String tooltip,IconData icon,VoidCallback? onPressed)=>IconButton(
    tooltip:tooltip,onPressed:onPressed,icon:Icon(icon,size:15),color:const Color(0xff67d5bb),
    disabledColor:Colors.white24,padding:EdgeInsets.zero,constraints:const BoxConstraints.tightFor(width:25,height:27));
  @override Widget build(BuildContext context){
    final palette=Theme.of(context).colorScheme,out=evaluated;
    final chosen=selected==null?null:graph.node(selected!);
    return LayoutBuilder(builder:(context,box)=>Dialog(insetPadding:const EdgeInsets.all(12),
      child:SizedBox(width:math.min(1100,box.maxWidth-24),height:math.min(740,box.maxHeight-24),child:Column(children:[
        Padding(padding:const EdgeInsets.all(8),child:Wrap(spacing:8,runSpacing:4,crossAxisAlignment:WrapCrossAlignment.center,children:[
           Text(avsMessage822(context,'gui.2883050294b81f45'),style:TextStyle(fontSize:17,fontWeight:FontWeight.bold)),
          PopupMenuButton<GeometryKind849>(tooltip:avsMessage822(context,'gui.6304cbb77d778288'),enabled:graph.nodes.length<16,icon:const Icon(Icons.add_box_outlined),
            onSelected:(k)=>change(()=>graph.add(k,Offset(44+((graph.nodes.length-2)%4)*200.0,220+((graph.nodes.length-2)~/4)*170.0))),
            itemBuilder:(_)=>[for(final k in available850)PopupMenuItem(value:k,child:Text(k.label))]),
          if(chosen!=null&&chosen.kind!=GeometryKind849.group_input&&chosen.kind!=GeometryKind849.group_output)
            IconButton(tooltip:avsMessage822(context,'gui.707b62bea509efd1'),onPressed:(){final id=chosen.id;setState((){selected=null;if(from==id)from=null;refresh(graph.remove(id));});},icon:const Icon(Icons.delete_outline)),
          Text(out==null?avsMessage822(context,'gui.b813d486ab33c84c'):avsMessage822(context,'gui.82795b6e4605e18a')+out.vertices.length.toString()+avsMessage822(context,'gui.b314605f78d4c285')+out.faces.length.toString()+avsMessage822(context,'gui.2a673d78a8469b13')),
        ])),
        if(error.isNotEmpty)Padding(padding:const EdgeInsets.symmetric(horizontal:12,vertical:5),child:Text(error,style:TextStyle(color:palette.error))),
        Expanded(child:LayoutBuilder(builder:(context,size){
          final canvas=ColoredBox(color:const Color(0xff222325),child:InteractiveViewer(
            constrained:false,minScale:.28,maxScale:2.2,boundaryMargin:const EdgeInsets.all(180),
            child:SizedBox(width:1180,height:900,child:Stack(children:[
              Positioned.fill(child:CustomPaint(painter:_GeometryLinks849(graph))),for(final n in graph.nodes)card(n),
            ]))));
          final preview=out==null? Center(child:Text(avsMessage822(context,'gui.adcb74b883cbb0c2'))):AspectRatio(aspectRatio:16/9,child:MeshTextureImages(
            textures:out.textureMaps,builder:(images)=>RepaintBoundary(child:CustomPaint(painter:MeshPainter(out,false,solidPreview:true,workbenchGrid:true,textures:images)))));
          if(size.maxWidth<650)return Column(children:[Expanded(flex:3,child:canvas),Expanded(child:Center(child:preview))]);
          return Row(children:[Expanded(child:canvas),SizedBox(width:252,child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
             Text(avsMessage822(context,'gui.dd8539e3ec584c80')),const SizedBox(height:8),preview,
             Padding(padding:EdgeInsets.all(8),child:Text(avsMessage822(context,'gui.0fc25df5ef6bcbe4'))),
          ]))]);
        })),
        Padding(padding:const EdgeInsets.all(8),child:Row(mainAxisAlignment:MainAxisAlignment.end,children:[
          TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),const SizedBox(width:8),
          FilledButton(onPressed:out==null?null:()=>Navigator.pop(context,graph),child: Text(avsMessage822(context,'gui.22257e98449acaa8'))),
        ])),
      ])),
    ));
  }
}

class _GeometryLinks849 extends CustomPainter{
  const _GeometryLinks849(this.graph);
  final GeometryGraph849 graph;
  @override void paint(Canvas canvas,Size size){
    final grid=Paint()..color=const Color(0xff38393b);
    for(var x=0.0;x<size.width;x+=20){for(var y=0.0;y<size.height;y+=20){canvas.drawCircle(Offset(x,y),.8,grid);}}
    final wire=Paint()..color=const Color(0xff67d5bb)..style=PaintingStyle.stroke..strokeWidth=2;
    for(final n in graph.nodes){for(var i=0;i<n.inputs.length;i++){
      final a=graph.node(n.inputs[i]).position+const Offset(166,48);
      final b=n.position+Offset(12,48+29.0*i+(n.kind==GeometryKind849.group_output?0:29));
      final reach=math.max(40.0,(a.dx-b.dx).abs()*.4);
      canvas.drawPath(Path()..moveTo(a.dx,a.dy)..cubicTo(a.dx+reach,a.dy,b.dx-reach,b.dy,b.dx,b.dy),wire);
    }}
  }
  @override bool shouldRepaint(covariant _GeometryLinks849 old)=>!identical(graph,old.graph);
}

class _GeometryValues849 extends StatefulWidget{
  const _GeometryValues849({required this.node});
  final GeometryNode849 node;
  @override State<_GeometryValues849> createState()=>_GeometryValues849State();
}
class _GeometryValues849State extends State<_GeometryValues849>{
  late final rows=[for(final v in [widget.node.a,widget.node.b,widget.node.c])[for(final n in v)TextEditingController(text:n.toString())]];
  late int cylinderFill=(widget.node.kind==GeometryKind849.cone?widget.node.c[0]:widget.node.b[2]).toInt();
  late int mergeMode=widget.node.a[1].toInt();
  String error='';
  @override void dispose(){for(final r in rows){for(final c in r){c.dispose();}}super.dispose();}
  @override Widget build(BuildContext context){
    final n=widget.node;
    final instanceTransform=n.kind==GeometryKind849.translate_instances||n.kind==GeometryKind849.scale_instances;
    final settings=switch(n.kind){
      GeometryKind849.transform=>[(0,'移動',3),(1,'回転 °',3),(2,'拡大縮小',3)],
      GeometryKind849.cube=>[(0,'サイズ',3)],
      GeometryKind849.ico_sphere=>[(0,'ICO球の入力',2)],
      GeometryKind849.translate_instances=>[(0,"移動 (Blender XYZ)",3)],
      GeometryKind849.scale_instances=>[(0,"倍率 (Blender XYZ)",3),(1,"中心 (Blender XYZ)",3)],
      GeometryKind849.set_position=>[(0,"オフセット (Blender XYZ)",3)],
      GeometryKind849.subdivide_mesh=>[(0,"レベル (0〜6)",1)],
      GeometryKind849.merge_by_distance=>[(0,'マージ距離',1)],
      GeometryKind849.cone=>[(0,'円錐の分割',cylinderFill==2?2:3),(1,'円錐の寸法',3)],
      GeometryKind849.cylinder=>[(0,'円柱の分割',cylinderFill==2?2:3),(1,'円柱の寸法',2)],
      GeometryKind849.uv_sphere=>[(1,'UV球の入力',3)],
      GeometryKind849.grid=>[(0,'サイズ',2),(1,'頂点数',2)],
      GeometryKind849.distribute_points_on_faces=>[(0,'密度 (0–128)',1),(1,'シード (0–65535)',1)],
      GeometryKind849.instance_on_points=>[(1,'回転 °',3),(2,'拡大縮小',3)],
      _=><(int,String,int)>[],
    };
    return AlertDialog(title:Text(n.kind.label),content:SingleChildScrollView(child:SizedBox(width:350,child:Column(mainAxisSize:MainAxisSize.min,children:[
      if(n.kind==GeometryKind849.cylinder||n.kind==GeometryKind849.cone)DropdownButton<int>(
        value:cylinderFill,onChanged:(mode)=>setState(()=>cylinderFill=mode!),
        items:[for(final (i,name) in [(0,'Nゴン'),(1,'三角形ファン'),(2,'なし')])
          DropdownMenuItem(value:i,child:Text(name))]),
      if(n.kind==GeometryKind849.merge_by_distance)DropdownButtonFormField<int>(
        initialValue:mergeMode,decoration: InputDecoration(labelText:avsMessage822(context,'gui.65554eeade287ca1')),
        onChanged:(mode)=>setState(()=>mergeMode=mode!),
        items:[for(final (i,name) in [(0,'すべて'),(1,'接続のみ')])DropdownMenuItem(value:i,child:Text(name))]),
      if(instanceTransform)SwitchListTile(contentPadding:EdgeInsets.zero,
        title: Text(avsMessage822(context,'gui.9189e65e9cb24afa')),value:rows[2][0].text=='1.0'||rows[2][0].text=='1',
        onChanged:(value)=>setState(()=>rows[2][0].text=value?'1':'0')),
      for(final (i,label,count) in settings)...[
        Text(label),Row(children:[for(var j=0;j<count;j++)Expanded(child:Padding(
          padding:const EdgeInsets.symmetric(horizontal:4),child:TextField(controller:rows[i][j],decoration:InputDecoration(labelText:n.kind==GeometryKind849.subdivide_mesh?avsMessage822(context,'gui.01b234782487c638'):n.kind==GeometryKind849.ico_sphere?_geometryLabelsL10n0(context)[j]:n.kind==GeometryKind849.merge_by_distance?avsMessage822(context,'gui.bcca376427ad9953'):n.kind==GeometryKind849.uv_sphere?_geometryLabelsL10n1(context)[j]:(n.kind==GeometryKind849.cylinder||n.kind==GeometryKind849.cone)?(i==0?_geometryLabelsL10n2(context)[j]:n.kind==GeometryKind849.cone?_geometryLabelsL10n3(context)[j]:_geometryLabelsL10n4(context)[j]):'XYZ'[j]),
          keyboardType:const TextInputType.numberWithOptions(signed:true,decimal:true))))]),
      ],
      if(error.isNotEmpty)Text(error),
    ]))),actions:[
      TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),
      FilledButton(onPressed:(){
        final v=[for(final r in rows)[for(final c in r)double.tryParse(c.text)]];
        if(v.expand((x)=>x).any((x)=>x==null||!x.isFinite)){setState(()=>error='有効な数値を入力してください');return;}
        if(n.kind==GeometryKind849.cylinder)v[1][2]=cylinderFill.toDouble();
        if(n.kind==GeometryKind849.cone)v[2][0]=cylinderFill.toDouble();
        if(n.kind==GeometryKind849.merge_by_distance)v[0][1]=mergeMode.toDouble();
        Navigator.pop(context,n.copy(a:v[0].cast<double>(),b:v[1].cast<double>(),c:v[2].cast<double>()));
      },child: Text(avsMessage822(context,'gui.27c55bf4ef6632d4'))),
    ]);
  }
}

List<String> _geometryLabelsL10n0(BuildContext context)=>[avsText822(context,'半径','Radius'),avsText822(context,'細分化','Subdivisions')];

List<String> _geometryLabelsL10n1(BuildContext context)=>[avsText822(context,'セグメント','Segments'),avsText822(context,'リング','Rings'),avsText822(context,'半径','Radius')];

List<String> _geometryLabelsL10n2(BuildContext context)=>[avsText822(context,'頂点数','Vertex Count'),avsText822(context,'側面の分割','Side Segments'),avsText822(context,'ふたの分割','Cap Segments')];

List<String> _geometryLabelsL10n3(BuildContext context)=>[avsText822(context,'上面の半径','Top Radius'),avsText822(context,'底面の半径','Base Radius'),avsText822(context,'深度','Depth')];

List<String> _geometryLabelsL10n4(BuildContext context)=>[avsText822(context,'半径','Radius'),avsText822(context,'深度','Depth')];
