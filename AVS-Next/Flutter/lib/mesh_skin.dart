part of 'mesh_editor.dart';

/// Rest-space binding; pose rotations are local, in degrees, R_y R_x R_z.
class MeshSkin {
  MeshSkin._(List<List<(int,double)>> rows,Map<int,List<double>> pose,[Map<int,List<BoneFrame857>> tracks=const {},Map<int,BoneTrs858> transforms=const {},this.strip859,List<BoneLayer860> layers=const []]):layers860=List.unmodifiable(layers),trs858=Map.unmodifiable(transforms),animation857=Map.unmodifiable(tracks.map((k,v)=>MapEntry(k,List<BoneFrame857>.unmodifiable(v)))),rows=List.unmodifiable(rows.map((r)=>List<(int,double)>.unmodifiable(r))),pose=Map.unmodifiable(pose.map((k,v)=>MapEntry(k,List<double>.unmodifiable(v))));
  final List<List<(int,double)>> rows;
  final Map<int,List<double>> pose;
  final Map<int,List<BoneFrame857>> animation857;
  final Map<int,BoneTrs858> trs858;
  final BoneStrip859? strip859;
  final List<BoneLayer860> layers860;
  static const zero=<double>[0,0,0];
  static MeshSkin parse(Object? raw,MeshArmature? rig,int count){
    if(rig==null||raw is! Map||raw.keys.any((k)=>!const {'weights','pose','animation857','trs858','strip859','layers860'}.contains(k))||raw['weights'] is! List||raw['pose'] is! List)throw const FormatException('スキン設定不正');
    final weights=raw['weights'] as List,rotations=raw['pose'] as List;
    if(weights.length!=count||rotations.length>rig.joints.length)throw const FormatException('スキン頂点・関節数不正');
    final rows=<List<(int,double)>>[],pose=<int,List<double>>{};
    for(final row in weights){if(row is! List||row.isEmpty||row.length>4)throw const FormatException('ウェイトは1～4関節');final out=<(int,double)>[],seen=<int>{};var sum=0.0;
      for(final x in row){if(x is! List||x.length!=2||x[0] is! int||!rig.byId.containsKey(x[0])||!seen.add(x[0] as int)||x[1] is! num||!(x[1] as num).isFinite||(x[1] as num)<=0||(x[1] as num)>1)throw const FormatException('ウェイト不正');final w=(x[1] as num).toDouble();out.add((x[0] as int,w));sum+=w;}
      if((sum-1).abs()>1e-5)throw const FormatException('ウェイト合計は1');rows.add(out);
    }
    for(final x in rotations){if(x is! List||x.length!=4||x[0] is! int||!rig.byId.containsKey(x[0])||pose.containsKey(x[0])||x.skip(1).any((v)=>v is! num||!v.isFinite||v.abs()>360))throw const FormatException('ポーズ回転不正');pose[x[0] as int]=x.skip(1).map((v)=>(v as num).toDouble()).toList();}
    final tracks=raw.containsKey('animation857')?parseBoneTracks857(raw['animation857'],rig):const <int,List<BoneFrame857>>{};
    return MeshSkin._(rows,pose,tracks,raw.containsKey('trs858')?parseStaticTrs858(raw['trs858'],rig):const {},raw.containsKey('strip859')?BoneStrip859.parse(raw['strip859'],tracks):null,raw.containsKey('layers860')?BoneLayer860.parse(raw['layers860'],rig):const []);
  }
  Json toJson()=>{'weights':rows.map((r)=>r.map((w)=>[w.$1,w.$2]).toList()).toList(),'pose':[for(final e in pose.entries)[e.key,...e.value]],if(layers860.isNotEmpty)'layers860':layers860.map((l)=>l.toJson()).toList(),if(strip859!=null)'strip859':strip859!.toJson(),if(trs858.values.any((x)=>!x.identity))'trs858':[for(final e in trs858.entries)if(!e.value.identity)[e.key,e.value.toJson()]],if(animation857.isNotEmpty)'animation857':[for(final e in animation857.entries){'joint':e.key,'keys':e.value.map((k)=>k.toJson()).toList()}]};
  static MeshSkin bind(MeshDocument doc){final rig=doc.armature;if(rig==null||rig.joints.isEmpty||!doc.canBind855)throw const FormatException('骨格を作成し、カーブ・モディファイアを確定してください');
    final rows=doc.vertices.map((p){final near=rig.joints.map((j){final d=MeshArmature._sub(p,rig.world[j.id]!);return (j.id,MeshDocument.dot(d,d));}).toList()..sort((a,b){final c=a.$2.compareTo(b.$2);return c==0?a.$1.compareTo(b.$1):c;});if(near.first.$2<=1e-12)return <(int,double)>[(near.first.$1,1.0)];final raw=near.take(4).map((v)=>(v.$1,1/v.$2)).toList();final sum=raw.fold<double>(0,(s,w)=>s+w.$2);return raw.map((w)=>(w.$1,w.$2/sum)).toList();}).toList();return MeshSkin._(rows,{});
  }
  MeshSkin setWeight(int vertex,int id,double w){if(vertex<0||vertex>=rows.length||!w.isFinite||w<0||w>1)throw const FormatException('ウェイト範囲不正');final others=rows[vertex].where((x)=>x.$1!=id).toList()..sort((a,b){final c=b.$2.compareTo(a.$2);return c==0?a.$1.compareTo(b.$1):c;});final keep=others.take(w>0?3:4).toList();final sum=keep.fold<double>(0,(s,x)=>s+x.$2);if(w<1&&sum<=0)throw const FormatException('残りを配分する関節がありません');final row=<(int,double)>[if(w>0)(id,w),if(w<1)for(final x in keep)(x.$1,x.$2*(1-w)/sum)];return MeshSkin._([for(var i=0;i<rows.length;i++)i==vertex?row:rows[i]],pose,animation857,trs858,strip859,layers860);}
  MeshSkin rotate(int id,List<double> angles)=>MeshSkin._(rows,{...pose,id:angles},animation857,trs858,strip859,layers860);
  MeshSkin transform858(int id,BoneTrs858 t)=>MeshSkin._(rows,pose,animation857,{...trs858,id:t},strip859,layers860);
  MeshSkin resetPose()=>MeshSkin._(rows,{},animation857,const {},strip859,layers860);
  static List<double> _rotate(List<double> v,List<double> a){final x=a[0]*math.pi/180,y=a[1]*math.pi/180,z=a[2]*math.pi/180;final u=v[0]*math.cos(z)-v[1]*math.sin(z),w=v[0]*math.sin(z)+v[1]*math.cos(z);final q=w*math.cos(x)-v[2]*math.sin(x),r=w*math.sin(x)+v[2]*math.cos(x);return [u*math.cos(y)+r*math.sin(y),q,-u*math.sin(y)+r*math.cos(y)];}
  Map<int,(List<double>,List<List<double>>)> frames(MeshArmature rig){final out=<int,(List<double>,List<List<double>>)>{};
    List<double> apply(List<List<double>> basis,List<double> v)=>List.generate(3,(k)=>basis[0][k]*v[0]+basis[1][k]*v[1]+basis[2][k]*v[2]);
    (List<double>,List<List<double>>) visit(int id){if(out.containsKey(id))return out[id]!;final j=rig.joint(id),a=pose[id]??zero,tr=trs858[id]??const BoneTrs858();final local=List.generate(3,(k)=>_rotate(List.generate(3,(i)=>i==k?tr.scale[k]:0.0),a));final pivot=MeshArmature._add(j.local,tr.location);if(j.parent==null)return out[id]=(pivot,local);final p=visit(j.parent!);return out[id]=(MeshArmature._add(p.$1,apply(p.$2,pivot)),local.map((v)=>apply(p.$2,v)).toList());}
    for(final j in rig.joints){visit(j.id);}return out;
  }
  List<List<double>> deform(MeshDocument doc,{List<List<double>>? points}){final input=points??doc.vertices;if(pose.values.every((a)=>a.every((x)=>x==0))&&trs858.values.every((x)=>x.identity))return input;final rig=doc.armature!,f=frames(rig);return List.generate(input.length,(i){final p=input[i],v=[0.0,0.0,0.0];for(final w in rows[i]){final q=MeshArmature._sub(p,rig.world[w.$1]!),frame=f[w.$1]!;for(var k=0;k<3;k++){v[k]+=w.$2*(frame.$1[k]+frame.$2[0][k]*q[0]+frame.$2[1][k]*q[1]+frame.$2[2][k]*q[2]);}}return v;});}
}

class _MeshSkinDialog extends StatefulWidget {
  const _MeshSkinDialog(this.source,this.view,{this.time855,this.clock857});final MeshDocument source;final MeshView view;final int? time855;final ShapeClock853? clock857;
  @override State<_MeshSkinDialog> createState()=>_MeshSkinDialogState();
}
class _MeshSkinDialogState extends State<_MeshSkinDialog>{
  late MeshDocument doc=widget.source;late MeshView view=widget.view;late int joint=doc.armature!.joints.first.id;int vertex=0;double weight=1;String error='';bool finalStack=false;
  void change(MeshSkin Function() fn){try{final next=doc.withSkin(fn());setState((){doc=next;error='';});}on FormatException catch(e){setState(()=>error=e.message);}}
  final drafts=<int,List<double>>{};
  final trsDraft=<int,BoneTrs858>{};
  bool get pending=>drafts.isNotEmpty||trsDraft.isNotEmpty;
  int channel=1;
  bool sourceEdit860=false;
  int? get sourceTime=>widget.clock857?.us??widget.time855;
  void insert857(){
    final us=sourceTime;
    if(widget.clock857==null||us==null||us<0||us>86400000000)return;
    final skin=doc.skin!,keys=skin.animation857[joint]??const <BoneFrame857>[];
    if(keys.length>=256&&!keys.any((k)=>k.us==us))return;
    final rotation=drafts[joint]??skin.at857(us).pose[joint]??MeshSkin.zero;
    change(()=>skin.putBoneKey857(joint,us,rotation,trs:trsDraft[joint]??skin.at857(us).trs858[joint]??const BoneTrs858()));
    if(error.isEmpty)setState((){drafts.remove(joint);trsDraft.remove(joint);});
  }
  void delete857(){
    final us=sourceTime;
    if(us==null)return;
    change(()=>doc.skin!.removeBoneKey857(joint,us));
    if(error.isEmpty)setState((){drafts.remove(joint);trsDraft.remove(joint);});
  }
  @override Widget build(BuildContext context){
    final skin=doc.skin!,us=sourceTime,keys=skin.animation857[joint]??const <BoneFrame857>[];
    final current=keys.where((k)=>k.us==us).firstOrNull;
    final clock=widget.clock857;
    final jumps=keys.where((k)=>clock?.canJump(k.us)==true).toList();
    final prev=us==null?null:jumps.where((k)=>k.us<us).lastOrNull;
    final next=us==null?null:jumps.where((k)=>k.us>us).firstOrNull;
    final layered=skin.layers860.isNotEmpty&&!sourceEdit860;
    final strip=sourceEdit860?null:skin.strip859;
    final startOffset=clock==null?0:(clock.sourceIn*1000000+clock.rate~/2)~/clock.rate;
    final template=strip??skin.defaultAction859(startOffset);
    final canKey=!layered&&strip==null&&clock!=null&&us!=null&&us>=0&&us<=86400000000;
    final sampled=(sourceEdit860?skin.sourceOnly860():skin).at857(us);
    final angles=drafts[joint]??sampled.pose[joint]??MeshSkin.zero;
    final trs=trsDraft[joint]??sampled.trs858[joint]??const BoneTrs858();
    final working=!pending?sampled:MeshSkin._(skin.rows,{...sampled.pose,...drafts},const {},{...sampled.trs858,...trsDraft});
    var rendered=doc;var frame=doc.evaluated;String? invalid;
    try{
      rendered=identical(working,skin)?doc:doc.withSkin(working);
      frame=finalStack?rendered.evaluate855(us):rendered.boundPreview855(us);
    }on FormatException catch(e){rendered=doc;invalid=e.message;}

    void jump(BoneFrame857 k){Navigator.pop(context,doc);clock?.jump(k.us);}
    return Focus(autofocus:true,onKeyEvent:(_,e){
      if(e is! KeyDownEvent||e.logicalKey!=LogicalKeyboardKey.keyI||!canKey)return KeyEventResult.ignored;
      if(HardwareKeyboard.instance.isAltPressed){if(current!=null)delete857();}else if(invalid==null){insert857();}
      return KeyEventResult.handled;
    },child:AlertDialog(scrollable:true,title: Text(avsMessage822(context,'gui.c9d06cd1444b9e6e')),content:SizedBox(width:520,child:Column(mainAxisSize:MainAxisSize.min,children:[
    SizedBox(width:double.infinity,height:math.min(292.5,MediaQuery.sizeOf(context).height*.34),child:LayoutBuilder(builder:(context,c){final size=Size(c.maxWidth,c.maxHeight);return GestureDetector(onTapUp:finalStack?null:(d){var best=144.0;int? hit;for(var i=0;i<frame.vertices.length;i++){final p=view.project(view.transform(doc.transform(frame.vertices[i])),size),dist=(p-d.localPosition).distanceSquared;if(dist<best){best=dist;hit=i;}}if(hit!=null)setState(()=>vertex=hit!);},onPanUpdate:(d)=>setState(()=>view=view.edit(pitch:(view.pitch+d.delta.dy)%360,yaw:(view.yaw+d.delta.dx)%360)),child:MeshTextureImages(textures:doc.textureMaps,builder:(im)=>CustomPaint(key:const ValueKey('character-pose-surface856'),painter:MeshPainter(frame,!finalStack,mode:finalStack?MeshMode.object:MeshMode.vertex,picked:finalStack?{}:{vertex},view:view,textures:im),foregroundPainter:_PoseOverlay(rendered,view,joint),child:const SizedBox.expand())));})),
    if(invalid!=null)Text(avsFormat822(context,'format.dc8946a59a8b79dc',{'v1': (invalid).toString()}),style:TextStyle(color:Theme.of(context).colorScheme.error)),
    if(doc.hasDeformation855) Text(avsMessage822(context,'gui.99115697fd6af9aa')),
    if(doc.modifiers.isNotEmpty)SwitchListTile(dense:true,title: Text(avsMessage822(context,'gui.cded215dc5aee520')),subtitle: Text(avsMessage822(context,'gui.25c9f088d716342b')),value:finalStack,onChanged:(v)=>setState(()=>finalStack=v)),
    DropdownButton<int>(isExpanded:true,value:joint,items:[for(final j in doc.armature!.hierarchy)DropdownMenuItem(value:j.id,child:Text('${'  '*doc.armature!.depth(j.id)}${j.name} #${j.id}'))],onChanged:(v)=>setState(()=>joint=v!)),
    Wrap(spacing:6,crossAxisAlignment:WrapCrossAlignment.center,children:[
      OutlinedButton(key:const ValueKey('stack-open860'),onPressed:pending?null:()async{
        final layers=await showDialog<List<BoneLayer860>>(context:context,builder:(_)=>BoneStackEditor860(skin,clock,doc));
        if(mounted&&layers!=null){change(()=>doc.skin!.withLayers860(layers));setState(()=>sourceEdit860=false);}
      },child:Text(avsFormat822(context,'format.0968345df0a8ccb7',{'v1': (skin.layers860.length).toString()}))),
      if(skin.layers860.isNotEmpty)TextButton(key:const ValueKey('stack-edit-keys860'),onPressed:pending?null:(){
        if(!sourceEdit860&&skin.strip859!=null)change(()=>doc.skin!.withAction859(null));
        setState(()=>sourceEdit860=!sourceEdit860);
      },child:Text(sourceEdit860?avsMessage822(context,'gui.e61728ccb249428a'):avsMessage822(context,'gui.377917494d4e28cb'))),
    ]),
    if(template!=null&&skin.layers860.isEmpty)Wrap(crossAxisAlignment:WrapCrossAlignment.center,spacing:6,children:[
      OutlinedButton(key:const ValueKey('action-open859'),onPressed:pending?null:()async{
        final value=await showDialog<BoneStrip859>(context:context,builder:(_)=>_ActionDialog859(skin,template,clock));
        if(mounted&&value!=null)change(()=>doc.skin!.withAction859(value));
      },child:Text(strip==null?'Push Down':avsMessage822(context,'gui.de05cfa6affe0326'))),
      if(strip!=null)...[
        TextButton(key:const ValueKey('action-lift859'),onPressed:()=>change(()=>doc.skin!.withAction859(null)),child: Text(avsMessage822(context,'gui.bf88001797c55d67'))),
        Text(avsFormat822(context,'format.4c5a1d255c5c6c40',{'v1': (strip.name).toString(), 'v2': (strip.repeat).toString(), 'v3': (strip.speed).toString(), 'v4': (strip.reverse?avsMessage822(context,'gui.6e4e87028735fe20'):'').toString()})),
        if(us!=null)Text(avsFormat822(context,'format.aa6279b858620e65',{'v1': ((strip.actionUs(us) / 1000000).toStringAsFixed(3)).toString()})),
      ],
    ]),
    if(clock!=null&&strip==null&&!layered)Wrap(crossAxisAlignment:WrapCrossAlignment.center,children:[
      IconButton(key:const ValueKey('bone-key-insert857'),tooltip:current==null?avsMessage822(context,'gui.bebbd168297bf568'):avsMessage822(context,'gui.e4a43783f23378ca'),icon:Icon(current==null?Icons.diamond_outlined:Icons.diamond),onPressed:canKey&&invalid==null&&(current!=null||keys.length<256)?insert857:null),
      IconButton(key:const ValueKey('bone-key-delete857'),tooltip:avsMessage822(context,'gui.9acc7e0e58a38297'),icon:const Icon(Icons.remove_circle_outline),onPressed:current==null?null:delete857),
      IconButton(tooltip:avsMessage822(context,'gui.bf5a1c9da12bdecf'),icon:const Icon(Icons.skip_previous),onPressed:prev==null||pending?null:()=>jump(prev)),
      IconButton(tooltip:avsMessage822(context,'gui.3bfe29077ed4fd79'),icon:const Icon(Icons.skip_next),onPressed:next==null||pending?null:()=>jump(next)),
      Text(us==null?avsMessage822(context,'gui.087cd90aa5813c9c'):avsFormat822(context,'format.067f5b1a38c83f99',{'v1': ((us/1000000).toStringAsFixed(3)).toString(), 'v2': (keys.length).toString()})),
      if(current!=null)DropdownButton<ShapeEase853>(value:current.ease,
        items:[for(final mode in ShapeEase853.values)DropdownMenuItem(value:mode,child:Text(switch(mode){ShapeEase853.constant=>avsMessage822(context,'gui.677ed7e2c32f919d'),ShapeEase853.linear=>avsMessage822(context,'gui.85ec2e18cd50658a'),ShapeEase853.smooth=>avsMessage822(context,'gui.48a288d22e97a88d')}))],
        onChanged:(mode){if(mode!=null)change(()=>skin.putBoneKey857(joint,current.us,current.rotation,ease:mode));}),
    ]),
    if(pending)TextButton(onPressed:()=>setState((){drafts.clear();trsDraft.clear();}),child: Text(avsMessage822(context,'gui.fc5070c5df1f24c5'))),
    Wrap(spacing:8,children:[for(var c=0;c<3;c++)ChoiceChip(key:ValueKey('bone-channel858-$c'),label:Text(const ['位置','回転','拡縮'][c]),selected:channel==c,onSelected:(_)=>setState(()=>channel=c))]),
    for(var k=0;k<3;k++)Builder(builder:(_){
      final values=[trs.location,angles,trs.scale][channel];
      final min=const [-2.0,-180.0,.25][channel],max=const [2.0,180.0,2.0][channel];
      return Row(children:[Text('XYZ'[k]),Expanded(child:Slider(key:ValueKey('bone-transform858-$channel-$k'),min:min,max:max,value:values[k].clamp(min,max).toDouble(),
      onChanged:layered||strip!=null||keys.isNotEmpty&&!canKey?null:(v){
        final a=[for(var i=0;i<3;i++)i==k?v:values[i]];
        if(channel==1){if(keys.isNotEmpty){setState(()=>drafts[joint]=a);}else{change(()=>skin.rotate(joint,a));}}
        else{final input=channel==0?BoneTrs858(a,trs.scale):BoneTrs858(trs.location,a);
          if(keys.isNotEmpty){setState(()=>trsDraft[joint]=input);}else{change(()=>skin.transform858(joint,input));}}
      })),Text(values[k].toStringAsFixed(channel==1?0:3))]);
    }),
    TextButton(onPressed:skin.animation857.isEmpty&&skin.layers860.isEmpty?()=>change(skin.resetPose):null,child: Text(avsMessage822(context,'gui.e519ae928a20dd9e'))),
    OutlinedButton(onPressed:skin.animation857.isEmpty&&skin.layers860.isEmpty&&skin.trs858.values.every((t)=>t.identity)&&doc.armature!.joints.any((j)=>MeshIk.eligible(doc.armature!,j.id))?() async {final next=await showDialog<MeshDocument>(context:context,builder:(_)=>_MeshIkDialog(doc,view,joint));if(mounted&&next!=null)setState((){doc=next;error='';});}:null,child: Text(avsMessage822(context,'gui.33e4adb96b8fd1b8'))),
    OutlinedButton(onPressed:() async {final next=await showDialog<MeshDocument>(context:context,builder:(_)=>_MeshWeightPaintDialog(doc,view,joint));if(mounted&&next!=null)setState((){doc=next;error='';});},child: Text(avsMessage822(context,'gui.14b73a67b4377216'))),
    Text(avsFormat822(context,'format.cfb5ccdc8f5fc8f9',{'v1': (vertex).toString(), 'v2': (skin.rows.length - 1).toString()})),Row(children:[IconButton(onPressed:vertex>0?()=>setState(()=>vertex--):null,icon:const Icon(Icons.chevron_left)),Expanded(child:Slider(min:0,max:(skin.rows.length-1).toDouble(),divisions:skin.rows.length-1,value:vertex.toDouble(),onChanged:(v)=>setState(()=>vertex=v.round()))),IconButton(onPressed:vertex<skin.rows.length-1?()=>setState(()=>vertex++):null,icon:const Icon(Icons.chevron_right))]),
    for(final w in skin.rows[vertex])Text('${doc.armature!.joint(w.$1).name}: ${(w.$2*100).toStringAsFixed(2)}%'),
    Row(children:[ Text(avsMessage822(context,'gui.25c361a27e791231')),Expanded(child:Slider(value:weight,onChanged:(v)=>setState(()=>weight=v))),Text(weight.toStringAsFixed(2))]),
    OutlinedButton(onPressed:()=>change(()=>skin.setWeight(vertex,joint,weight)),child: Text(avsMessage822(context,'gui.1a777d08dfc906bc'))),
    if(error.isNotEmpty)Text(error,style:TextStyle(color:Theme.of(context).colorScheme.error)),
     Text(avsMessage822(context,'gui.3df0372c04e125c5'))
  ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),TextButton(onPressed:!pending?()=>Navigator.pop(context,doc):null,child: Text(avsMessage822(context,'gui.27c55bf4ef6632d4')))]));}
}

class _PoseOverlay extends CustomPainter {
  _PoseOverlay(this.doc,this.view,this.selected);final MeshDocument doc;final MeshView view;final int selected;
  @override void paint(Canvas canvas,Size size){final frames=doc.skin!.frames(doc.armature!);Offset point(int id)=>view.project(view.transform(doc.transform(frames[id]!.$1)),size);for(final j in doc.armature!.joints){final p=point(j.id),color=j.id==selected?Colors.amber:Colors.cyanAccent;if(j.parent!=null)canvas.drawLine(point(j.parent!),p,Paint()..color=color..strokeWidth=2);canvas.drawCircle(p,4,Paint()..color=color);}}
  @override bool shouldRepaint(covariant _PoseOverlay old)=>true;
}
