part of 'mesh_editor.dart';

/// Rest joint graph. A segment joins each child to its parent. Stable local IDs
/// are independent of mesh vertices, list ordering and renderer resources.
class MeshJoint {
  MeshJoint(this.id,this.parent,this.name,List<double> local):local=List.unmodifiable(local);
  final int id;final int? parent;final String name;final List<double> local;
  Json toJson()=>{'id':id,'parent':parent,'name':name,'local':local};
}
class MeshArmature {
  MeshArmature._(List<MeshJoint> joints):joints=List.unmodifiable(joints){world;}
  factory MeshArmature.empty()=>MeshArmature._([]);
  static const maxJoints=128,maxDepth=32,maxId=2147483647;
  final List<MeshJoint> joints;
  static List<double> _point(Object? v){if(v is! List||v.length!=3||v.any((x)=>x is! num||!x.isFinite||x< -4||x>4))throw const FormatException('骨格座標は −4〜4 です');return v.map((x)=>(x as num).toDouble()).toList();}
  static String _name(Object? v){if(v is! String||v.trim().isEmpty||v!=v.trim()||v.runes.length>80)throw const FormatException('関節名は前後空白なしの1〜80文字です');return v;}
  static List<double> _sub(List<double> a,List<double> b)=>List.generate(3,(i)=>a[i]-b[i]);
  static List<double> _add(List<double> a,List<double> b)=>List.generate(3,(i)=>a[i]+b[i]);
  static const _zero=<double>[0,0,0];
  factory MeshArmature.parse(Object? raw){
    if(raw is! List||raw.isEmpty||raw.length>maxJoints)throw const FormatException('骨格は1〜128関節です');
    return MeshArmature._(raw.map((j){if(j is! Map||j.length!=4||!['id','parent','name','local'].every(j.containsKey)||j['id'] is! int||(j['parent']!=null&&j['parent'] is! int))throw const FormatException('骨格項目不正');return MeshJoint(j['id'] as int,j['parent'] as int?,_name(j['name']),_point(j['local']));}).toList());
  }
  List<Json> toJson()=>joints.map((j)=>j.toJson()).toList();
  late final Map<int,MeshJoint> byId=Map.unmodifiable({for(final j in joints)j.id:j});
  late final Map<int,List<double>> world=_world();
  Map<int,List<double>> _world(){
    if(joints.length>maxJoints||byId.length!=joints.length)throw const FormatException('関節数またはID重複');
    final result=<int,List<double>>{},depths=<int,int>{},visiting=<int>{};
    for(final j in joints){if(j.id<1||j.id>maxId)throw const FormatException('関節ID不正');_name(j.name);_point(j.local);}
    List<double> visit(int id,int chain){
      if(chain>maxDepth)throw const FormatException('骨格階層は最大32段です');
      if(result.containsKey(id))return result[id]!;
      final j=byId[id];if(j==null||!visiting.add(id))throw const FormatException('親関節が存在しないか循環しています');
      var p=j.local;var depth=1;
      if(j.parent!=null){if(MeshDocument.dot(p,p)<1e-10)throw const FormatException('親子関節が近すぎます');p=_add(visit(j.parent!,chain+1),p);depth=depths[j.parent!]!+1;}
      if(depth>maxDepth)throw const FormatException('骨格階層は最大32段です');
      _point(p);depths[id]=depth;visiting.remove(id);return result[id]=List.unmodifiable(p);
    }
    for(final j in joints){visit(j.id,1);}return Map.unmodifiable(result);
  }
  MeshJoint joint(int id)=>byId[id]??(throw const FormatException('関節がありません'));
  int depth(int id){var d=0;var j=joint(id);while(j.parent!=null){d++;j=joint(j.parent!);}return d;}
  List<MeshJoint> branch(int id){final out=<MeshJoint>[];void collect(MeshJoint j){out.add(j);for(final c in joints.where((k)=>k.parent==j.id)){collect(c);}}collect(joint(id));return out;}
  List<MeshJoint> get hierarchy=>[for(final j in joints.where((j)=>j.parent==null))...branch(j.id)];
  List<double> _parentPosition(int? parent)=>parent==null?_zero:(world[parent]??(throw const FormatException('親関節がありません')));
  int _nextId(Set<int> used){for(var i=1;i<=maxJoints+1;i++){if(!used.contains(i))return i;}throw const FormatException('関節ID上限');}
  MeshArmature add(int? parent,String name,List<double> position){final id=_nextId(byId.keys.toSet());return MeshArmature._([...joints,MeshJoint(id,parent,_name(name.trim()),_sub(_point(position),_parentPosition(parent)))]);}
  MeshArmature _replace(MeshJoint j)=>MeshArmature._([for(final k in joints)k.id==j.id?j:k]);
  MeshArmature rename(int id,String name){final j=joint(id);return _replace(MeshJoint(id,j.parent,_name(name.trim()),j.local));}
  MeshArmature move(int id,List<double> position){final j=joint(id);return _replace(MeshJoint(id,j.parent,j.name,_sub(_point(position),_parentPosition(j.parent))));}
  MeshArmature reparent(int id,int? parent){final j=joint(id);return _replace(MeshJoint(id,parent,j.name,_sub(world[id]!,_parentPosition(parent))));}
  MeshArmature deleteLeaf(int id){joint(id);if(joints.any((j)=>j.parent==id))throw const FormatException('子関節を移動または削除してください');return MeshArmature._(joints.where((j)=>j.id!=id).toList());}
  MeshArmature mirror(int id,int axis){
    if(axis<0||axis>2)throw const FormatException('対称軸不正');final root=joint(id),nodes=branch(id);
    if(joints.length+nodes.length>maxJoints)throw const FormatException('関節数上限');
    if(root.parent!=null&&world[root.parent!]![axis].abs()>1e-5)throw const FormatException('分岐の親を対称面上に置いてください');
    final signs=nodes.map((j)=>world[j.id]![axis]);if(signs.every((v)=>v.abs()<=1e-5)||(signs.any((v)=>v>1e-5)&&signs.any((v)=>v< -1e-5)))throw const FormatException('分岐を対称面の片側に置いてください');
    List<double> reflect(List<double> v)=>List.generate(3,(k)=>k==axis?-v[k]:v[k]);
    final ids=<int,int>{},used=byId.keys.toSet();for(final j in nodes){final n=_nextId(used);used.add(n);ids[j.id]=n;}
    return MeshArmature._([...joints,for(final j in nodes)MeshJoint(ids[j.id]!,j.id==id?root.parent:ids[j.parent],String.fromCharCodes(j.name.runes.take(73))+'_mirror',_sub(reflect(world[j.id]!),j.id==id?_parentPosition(root.parent):reflect(world[j.parent!]!)))]);
  }
}

class _ArmatureOverlay extends CustomPainter {
  _ArmatureOverlay(this.doc,this.rig,this.view,this.selected);
  final MeshDocument doc;final MeshArmature rig;final MeshView view;final int? selected;
  Offset project(int id,Size s)=>view.project(view.transform(doc.transform(rig.world[id]!)),s);
  @override void paint(Canvas canvas,Size size){
    for(final j in rig.joints){if(j.parent==null)continue;final active=j.id==selected;final a=project(j.parent!,size),b=project(j.id,size);canvas.drawLine(a,b,Paint()..color=Colors.black54..strokeWidth=(active?6:4)..strokeCap=StrokeCap.round);canvas.drawLine(a,b,Paint()..color=(active?Colors.amber:Colors.cyanAccent)..strokeWidth=(active?3:2)..strokeCap=StrokeCap.round);}
    for(final j in rig.joints){final p=project(j.id,size);canvas.drawCircle(p,j.id==selected?7:5,Paint()..color=Colors.black87);canvas.drawCircle(p,j.id==selected?5:3,Paint()..color=(j.id==selected?Colors.amber:Colors.cyanAccent));}
  }
  @override bool shouldRepaint(covariant _ArmatureOverlay old)=>true;
}
class _MeshArmatureDialog extends StatefulWidget {
  const _MeshArmatureDialog(this.source,this.initialView);final MeshDocument source;final MeshView initialView;
  @override State<_MeshArmatureDialog> createState()=>_MeshArmatureDialogState();
}
class _MeshArmatureDialogState extends State<_MeshArmatureDialog>{
  late MeshArmature rig=widget.source.armature??MeshArmature.empty();late MeshView view=widget.initialView;
  int? selected;int mirrorAxis=0;String error='';bool wire=true;MeshDragTool tool=MeshDragTool.orbit;MeshArmature? dragBase;Offset dragTotal=Offset.zero;Size? dragSize;bool dragInvalid=false;final undo=<MeshArmature>[],redo=<MeshArmature>[];
  @override void initState(){super.initState();selected=rig.joints.isEmpty?null:rig.joints.first.id;}
  void change(MeshArmature Function() action,{bool selectNew=false}){if(dragBase!=null)return;try{final next=action();setState((){final old=rig;undo.add(old);if(undo.length>32)undo.removeAt(0);redo.clear();rig=next;if(selectNew&&rig.joints.isNotEmpty)selected=rig.joints.last.id;if(!rig.byId.containsKey(selected))selected=rig.joints.isEmpty?null:rig.joints.first.id;error='';});}on FormatException catch(e){setState(()=>error=e.message);}}
  void step(List<MeshArmature> from,List<MeshArmature> to){if(dragBase!=null||from.isEmpty)return;setState((){to.add(rig);rig=from.removeLast();if(!rig.byId.containsKey(selected))selected=rig.joints.isEmpty?null:rig.joints.first.id;error='';});}
  void add(bool child){change((){final parent=child?selected:null;final p=parent==null?[0.0,0.0,0.0]:rig.world[parent]!;if(parent==null)return rig.add(null,'Root',p);for(final k in [1,0,2]){for(final d in [.4,-.4]){final v=List<double>.of(p);v[k]+=d;try{return rig.add(parent,'Joint ${rig.joints.length+1}',v);}on FormatException{/* try the next local direction */}}}throw const FormatException('関節の追加位置を確保できません');},selectNew:true);}
  void pick(Offset p,Size s){if(dragBase!=null)return;double best=14*14;int? hit;double z=double.negativeInfinity;
    final projected={for(final j in rig.joints)j.id:view.transform(widget.source.transform(rig.world[j.id]!))};
    for(final j in rig.joints){final c=projected[j.id]!,d=(view.project(c,s)-p).distanceSquared;if(d<best-1e-6||(d<=best+1e-6&&c[2]>z)){best=d;z=c[2];hit=j.id;}}
    // If no joint was hit, select the child owning the closest bone segment.
    if(hit==null){best=10*10;for(final j in rig.joints){if(j.parent==null)continue;final a=projected[j.parent!]!,b=projected[j.id]!,start=view.project(a,s),v=view.project(b,s)-start;if(v.distanceSquared<1e-8)continue;final q=p-start,t=((q.dx*v.dx+q.dy*v.dy)/v.distanceSquared).clamp(0.0,1.0).toDouble(),d=(q-v*t).distanceSquared,depth=a[2]+(b[2]-a[2])*t;if(d<best-1e-6||(d<=best+1e-6&&depth>z)){best=d;z=depth;hit=j.id;}}}
    if(hit!=null)setState(()=>selected=hit);
  }
  Future<void> editJoint()async{if(dragBase!=null)return;final id=selected;if(id==null)return;final j=rig.joint(id),p=rig.world[id]!;var name=j.name;final xyz=p.map((v)=>v.toString()).toList();String? failure;
    final next=await showDialog<MeshArmature>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,update)=>AlertDialog(scrollable:true,title: Text(avsMessage822(context,'gui.45bbe4fc57086b2f')),content:Column(mainAxisSize:MainAxisSize.min,children:[TextFormField(initialValue:name,onChanged:(v)=>name=v,decoration: InputDecoration(labelText:avsMessage822(context,'gui.d896e617f5cd669e'))),for(var i=0;i<3;i++)TextFormField(initialValue:xyz[i],onChanged:(v)=>xyz[i]=v,keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true),decoration:InputDecoration(labelText:avsFormat822(context,'format.d8f37dbb9540ddc2',{'v1': ('XYZ'[i]).toString()}))),if(failure!=null)Text(failure!,style:TextStyle(color:Theme.of(ctx).colorScheme.error))]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),FilledButton(onPressed:(){try{final v=xyz.map((c)=>double.tryParse(c)??double.nan).toList();Navigator.pop(ctx,rig.rename(id,name).move(id,v));}on FormatException catch(e){update(()=>failure=e.message);}},child: Text(avsMessage822(context,'gui.27c55bf4ef6632d4')))])));if(mounted&&next!=null)change(()=>next);}
  void beginDrag(Size size){if(tool.index<2||selected==null)return;setState((){dragBase=rig;dragTotal=Offset.zero;dragSize=size;dragInvalid=false;});}
  void updateDrag(Offset delta){if(tool==MeshDragTool.orbit){setState(()=>view=view.edit(yaw:(view.yaw+delta.dx*.65)%360,pitch:(view.pitch+delta.dy*.65).clamp(-89.0,89.0).toDouble()));return;}if(tool==MeshDragTool.pan){setState(()=>view=view.edit(pan:view.pan+delta));return;}
    final base=dragBase,id=selected;if(base==null||id==null)return;dragTotal+=delta;final axis=tool.index-2,amount=meshAxisDelta(dragTotal,view.localAxis(widget.source,axis,dragSize!));
    if(amount==null){setState((){rig=base;dragInvalid=true;error='軸が視線と平行です。視点を回転してください';});return;}
    try{final p=List<double>.of(base.world[id]!);p[axis]+=amount;final next=base.move(id,p);setState((){rig=next;dragInvalid=false;error='';});}on FormatException catch(e){setState((){rig=base;dragInvalid=true;error=e.message;});}
  }
  void finishDrag({bool cancel=false}){final base=dragBase;if(base==null)return;setState((){if(cancel||dragInvalid){rig=base;}else if(!identical(rig,base)){undo.add(base);if(undo.length>32)undo.removeAt(0);redo.clear();}dragBase=null;dragSize=null;});}
  @override Widget build(BuildContext context){final j=selected==null?null:rig.byId[selected];final blocked=j==null?<int>{}:rig.branch(j.id).map((b)=>b.id).toSet();return Dialog(child:SizedBox(width:760,height:math.min(760.0,MediaQuery.sizeOf(context).height*.88),child:Padding(padding:const EdgeInsets.all(10),child:Column(children:[
    Text(avsFormat822(context,'format.49f6b3bed7ed32af',{'v1': (rig.joints.length).toString()})),
    Wrap(spacing:4,children:[IconButton(tooltip:avsMessage822(context,'gui.03398082eb68ddf0'),onPressed:rig.joints.length>=128?null:()=>add(false),icon:const Icon(Icons.add_box_outlined)),IconButton(tooltip:avsMessage822(context,'gui.52e5995556f80768'),onPressed:j==null||rig.joints.length>=128?null:()=>add(true),icon:const Icon(Icons.add)),IconButton(tooltip:avsMessage822(context,'gui.51e645701d5e0dd7'),onPressed:j==null?null:editJoint,icon:const Icon(Icons.edit_outlined)),IconButton(tooltip:avsMessage822(context,'gui.9dbfc279eb3e2e7d'),onPressed:j==null||rig.joints.any((k)=>k.parent==j.id)?null:()=>change(()=>rig.deleteLeaf(j.id)),icon:const Icon(Icons.delete_outline)),IconButton(tooltip:'Undo',onPressed:undo.isEmpty?null:()=>step(undo,redo),icon:const Icon(Icons.undo)),IconButton(tooltip:'Redo',onPressed:redo.isEmpty?null:()=>step(redo,undo),icon:const Icon(Icons.redo)),FilterChip(label: Text(avsMessage822(context,'gui.c5dc44ecec51af60')),selected:wire,onSelected:(v)=>setState(()=>wire=v)),IconButton(tooltip:avsMessage822(context,'gui.26c13a56037f8c3d'),onPressed:dragBase!=null?null:()=>setState(()=>view=widget.initialView),icon:const Icon(Icons.center_focus_strong))]),
    Wrap(spacing:4,children:[for(final t in MeshDragTool.values)ChoiceChip(label:Text(['回転','視点移動','X移動','Y移動','Z移動'][t.index]),selected:tool==t,onSelected:dragBase!=null||(t.index>=2&&j==null)?null:(_)=>setState(()=>tool=t))]),
    Expanded(flex:3,child:LayoutBuilder(builder:(context,c){final s=Size(c.maxWidth,c.maxHeight);return GestureDetector(behavior:HitTestBehavior.opaque,onTapUp:(e)=>pick(e.localPosition,s),onPanStart:(_)=>beginDrag(s),onPanUpdate:(e)=>updateDrag(e.delta),onPanEnd:(_)=>finishDrag(),onPanCancel:()=>finishDrag(cancel:true),child:MeshTextureImages(textures:widget.source.textureMaps,builder:(im)=>CustomPaint(painter:MeshPainter(widget.source.evaluated,wire,view:view,textures:im),foregroundPainter:_ArmatureOverlay(widget.source,rig,view,selected))));})),
    Row(children:[ Text(avsMessage822(context,'gui.3072c2b88154c8df')),Expanded(child:Slider(min:.5,max:5,value:view.zoom,onChanged:dragBase!=null?null:(v)=>setState(()=>view=view.edit(zoom:v))))]),
    Expanded(flex:2,child:ListView(children:[for(final k in rig.hierarchy)ListTile(dense:true,visualDensity:VisualDensity.compact,selected:k.id==selected,contentPadding:EdgeInsets.only(left:math.min(80,rig.depth(k.id)*12).toDouble(),right:4),leading:Icon(k.parent==null?Icons.account_tree_outlined:Icons.linear_scale),title:Text(k.name,overflow:TextOverflow.ellipsis),subtitle:Text('#${k.id} • ${rig.world[k.id]!.map((v)=>v.toStringAsFixed(2)).join(" / ")}'),onTap:dragBase!=null?null:()=>setState(()=>selected=k.id))])),
    if(j!=null)Wrap(spacing:6,crossAxisAlignment:WrapCrossAlignment.center,children:[ Text(avsMessage822(context,'gui.802ad7be19f52664')),SizedBox(width:180,child:DropdownButton<int>(isExpanded:true,value:j.parent??0,items:[ DropdownMenuItem(value:0,child:Text(avsMessage822(context,'gui.bedc69ee35839f3c'))),for(final k in rig.joints.where((k)=>!blocked.contains(k.id)))DropdownMenuItem(value:k.id,child:Text('#${k.id} ${k.name}',overflow:TextOverflow.ellipsis))],onChanged:(v){if(v!=null)change(()=>rig.reparent(j.id,v==0?null:v));})), Text(avsMessage822(context,'gui.6f4e84df4feca5a7')),DropdownButton<int>(value:mirrorAxis,items:[for(var i=0;i<3;i++)DropdownMenuItem(value:i,child:Text('XYZ'[i]))],onChanged:(v){if(v!=null)setState(()=>mirrorAxis=v);}),TextButton(onPressed:()=>change(()=>rig.mirror(j.id,mirrorAxis),selectNew:true),child: Text(avsMessage822(context,'gui.f5f7720ff7f31400')))]),
    Text(error.isEmpty?avsMessage822(context,'gui.c88718ea59166fd6'):error,maxLines:2,overflow:TextOverflow.ellipsis,style:TextStyle(color:error.isEmpty?null:Theme.of(context).colorScheme.error)),
    Row(mainAxisAlignment:MainAxisAlignment.end,children:[TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),FilledButton(onPressed:dragBase!=null||undo.isEmpty?null:()=>Navigator.pop(context,widget.source.withArmature(rig)),child: Text(avsMessage822(context,'gui.26f3161d96c7ddfc')))])
  ]))));}
}
