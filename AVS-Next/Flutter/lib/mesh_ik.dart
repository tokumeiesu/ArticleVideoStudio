part of 'mesh_editor.dart';

/// One-shot two-bone IK. Model-local targets; zero flexion is straight.
/// Only two FK rotations are changed, so the existing AVSM and native evaluator
/// remain the single persisted pose contract (not a live IK constraint).
class MeshIkResult {
  const MeshIkResult(this.document,this.residual,this.reached,this.flexion);
  final MeshDocument document;
  final double residual,flexion;
  final bool reached;
}
class MeshIk {
  static List<double> _add(List<double> a,List<double> b)=>MeshArmature._add(a,b);
  static List<double> _sub(List<double> a,List<double> b)=>MeshArmature._sub(a,b);
  static List<double> _mul(List<double> a,double s)=>a.map((x)=>x*s).toList();
  static double _dot(List<double> a,List<double> b)=>MeshDocument.dot(a,b);
  static double _length(List<double> a)=>math.sqrt(_dot(a,a));
  static List<double>? _unit(List<double> a){final n=_length(a);return n.isFinite&&n>1e-9?_mul(a,1/n):null;}
  static List<double> _perpendicular(List<double> a)=>_unit(MeshUv.cross(a,a[0].abs()<.8?<double>[1,0,0]:<double>[0,1,0]))!;
  static bool _valid(List<double> p)=>p.length==3&&p.every((x)=>x.isFinite&&x.abs()<=256);
  static bool eligible(MeshArmature rig,int id){final p=rig.byId[id]?.parent;return p!=null&&rig.joint(p).parent!=null;}
  static List<List<double>> _swing(List<List<double>> basis,List<double> from,List<double> to){
    final a=_unit(from),b=_unit(to);if(a==null||b==null)throw const FormatException('IKボーン長が不正です');
    final c=_dot(a,b).clamp(-1.0,1.0).toDouble(),cross=MeshUv.cross(a,b),s=_length(cross);
    if(s<=1e-9&&c>=0)return basis;
    final axis=s<=1e-9?_perpendicular(a):_mul(cross,1/s),angle=math.atan2(s,c),co=math.cos(angle),si=math.sin(angle);
    return basis.map((v)=>_add(_add(_mul(v,co),_mul(MeshUv.cross(axis,v),si)),_mul(axis,_dot(axis,v)*(1-co)))).toList();
  }
  static List<double> _localAngles(List<List<double>> world,List<List<double>>? parent){
    // Columns of R_parent^T R_world; inverse of MeshSkin._rotate (Ry Rx Rz).
    final m=parent==null?world:world.map((v)=>parent.map((p)=>_dot(p,v)).toList()).toList();
    final cp=math.sqrt(m[2][0]*m[2][0]+m[2][2]*m[2][2]),x=math.atan2(-m[2][1],cp);
    final y=cp>1e-7?math.atan2(m[2][0],m[2][2]):math.atan2(-m[0][2],m[0][0]);
    final z=cp>1e-7?math.atan2(m[0][1],m[1][1]):0.0;
    final angles=[x*180/math.pi,y*180/math.pi,z*180/math.pi];
    for(var k=0;k<3;k++){final rebuilt=MeshSkin._rotate(List.generate(3,(i)=>i==k?1.0:0.0),angles);if(_length(_sub(rebuilt,m[k]))>1e-6)throw const FormatException('IK局所回転の変換精度不足');}
    return angles;
  }
  static MeshIkResult solve(MeshDocument doc,int endId,List<double> target,{List<double>? pole,double minFlex=0,double maxFlex=180}){
    final rig=doc.armature,skin=doc.skin;
    if(rig==null||skin==null||!eligible(rig,endId))throw const FormatException('親と祖父を持つ関節を選択してください');
    if(!_valid(target)||(pole!=null&&!_valid(pole))||!minFlex.isFinite||!maxFlex.isFinite||minFlex<0||maxFlex>180||minFlex>maxFlex)throw const FormatException('IK目標・ポール・曲げ角度を確認してください');
    final midId=rig.joint(endId).parent!,rootId=rig.joint(midId).parent!,parentId=rig.joint(rootId).parent;
    final f=skin.frames(rig),root=f[rootId]!.$1,mid=f[midId]!.$1,end=f[endId]!.$1;
    final upper=_sub(mid,root),lower=_sub(end,mid),a=_length(upper),b=_length(lower),length=a+b;
    if(math.min(a,b)<1e-7)throw const FormatException('IKボーン長が短すぎます');
    final delta=_sub(target,root),wanted=_length(delta),direction=_unit(delta)??_unit(_sub(end,root))??_unit(upper)!;
    final flex=math.acos(((wanted*wanted-a*a-b*b)/(2*a*b)).clamp(-1.0,1.0).toDouble()).clamp(minFlex*math.pi/180,maxFlex*math.pi/180).toDouble();
    final along=a+b*math.cos(flex),height=b*math.sin(flex),distance=math.sqrt(along*along+height*height);
    final x=(distance>1e-9?a*along/distance:0.0).clamp(-a,a).toDouble(),y=math.sqrt(math.max(0.0,a*a-x*x));
    final guide=pole==null?upper:_sub(pole,root),perp=_sub(guide,_mul(direction,_dot(guide,direction)));
    var bend=_unit(perp);if(bend==null){if(pole!=null&&y>length*1e-6)throw const FormatException('ポールを目標方向の直線から離してください');bend=_perpendicular(direction);}
    final wantMid=_add(root,_add(_mul(direction,x),_mul(bend,y))),wantEnd=_add(root,_mul(direction,distance));
    final rootBasis=_swing(f[rootId]!.$2,upper,_sub(wantMid,root));
    final first=skin.rotate(rootId,_localAngles(rootBasis,parentId==null?null:f[parentId]!.$2));
    final moved=first.frames(rig),newMid=moved[midId]!.$1;
    final midBasis=_swing(moved[midId]!.$2,_sub(moved[endId]!.$1,newMid),_sub(wantEnd,newMid));
    final next=first.rotate(midId,_localAngles(midBasis,moved[rootId]!.$2)),actual=next.frames(rig);
    final ar=actual[rootId]!.$1,am=actual[midId]!.$1,ae=actual[endId]!.$1,tolerance=math.max(1e-5,length*5e-4);
    final actualFlex=math.acos(_dot(_unit(_sub(am,ar))!,_unit(_sub(ae,am))!).clamp(-1.0,1.0).toDouble())*180/math.pi;
    if(_length(_sub(ar,root))>tolerance||_length(_sub(am,wantMid))>tolerance||_length(_sub(ae,wantEnd))>tolerance||actualFlex<minFlex-.05||actualFlex>maxFlex+.05)throw const FormatException('IK姿勢の再評価が一致しません');
    final residual=_length(_sub(ae,target));if(!residual.isFinite)throw const FormatException('IK残差が不正です');
    return MeshIkResult(doc.withSkin(next),residual,residual<=tolerance,actualFlex);
  }
}

class _MeshIkDialog extends StatefulWidget {
  const _MeshIkDialog(this.source,this.initialView,this.selected);
  final MeshDocument source;final MeshView initialView;final int selected;
  @override State<_MeshIkDialog> createState()=>_MeshIkDialogState();
}
class _MeshIkDialogState extends State<_MeshIkDialog>{
  late final rig=widget.source.armature!;
  late final candidates=rig.hierarchy.where((j)=>MeshIk.eligible(rig,j.id)).toList();
  late int endId=candidates.any((j)=>j.id==widget.selected)?widget.selected:candidates.first.id;
  late MeshView view=widget.initialView;
  late List<String> target,pole;bool explicitPole=false;RangeValues limits=const RangeValues(0,180);MeshIkResult? result;String error='';int epoch=0;
  @override void initState(){super.initState();resetTargets();}
  void resetTargets(){final f=widget.source.skin!.frames(rig);target=f[endId]!.$1.map((x)=>x.toStringAsFixed(6)).toList();pole=f[rig.joint(endId).parent!]!.$1.map((x)=>x.toStringAsFixed(6)).toList();result=null;error='';epoch++;}
  List<double> read(List<String> a)=>a.map((s)=>double.tryParse(s)??double.nan).toList();
  void invalidate(){result=null;error='';}
  void solve(){try{final next=MeshIk.solve(widget.source,endId,read(target),pole:explicitPole?read(pole):null,minFlex:limits.start,maxFlex:limits.end);setState((){result=next;error='';});}on FormatException catch(e){setState((){result=null;error=e.message;});}}
  Widget coordinates(String label,List<String> values)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label),Row(children:[for(var k=0;k<3;k++)Expanded(child:Padding(padding:const EdgeInsets.all(3),child:TextFormField(key:ValueKey('$label-$epoch-$k'),initialValue:values[k],keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true),decoration:InputDecoration(labelText:'${'XYZ'[k]}',isDense:true),onChanged:(v)=>setState((){values[k]=v;invalidate();}))))])]);
  @override Widget build(BuildContext context){final doc=result?.document??widget.source,goal=read(target),guide=read(pole),mid=rig.joint(rig.joint(endId).parent!),root=rig.joint(mid.parent!);return AlertDialog(scrollable:true,title: Text(avsMessage822(context,'gui.72b20aa4534af3fd')),content:SizedBox(width:520,child:Column(mainAxisSize:MainAxisSize.min,children:[
    AspectRatio(aspectRatio:16/9,child:GestureDetector(onPanUpdate:(d)=>setState(()=>view=view.edit(pitch:(view.pitch+d.delta.dy)%360,yaw:(view.yaw+d.delta.dx)%360)),child:MeshTextureImages(textures:doc.textureMaps,builder:(im)=>CustomPaint(painter:MeshPainter(doc.evaluated,true,view:view,textures:im),foregroundPainter:_IkOverlay(doc,view,endId,MeshIk._valid(goal)?goal:null,explicitPole&&MeshIk._valid(guide)?guide:null))))),
    DropdownButton<int>(isExpanded:true,value:endId,items:[for(final j in candidates)DropdownMenuItem(value:j.id,child:Text('${j.name} #${j.id}'))],onChanged:(v)=>setState((){endId=v!;resetTargets();})),
    Text('${root.name} → ${mid.name} → ${rig.joint(endId).name}'),
    coordinates('IKターゲット（モデル座標）',target),
    CheckboxListTile(contentPadding:EdgeInsets.zero,value:explicitPole,onChanged:(v)=>setState((){explicitPole=v!;invalidate();}),title: Text(avsMessage822(context,'gui.073c18ec6c854eae'))),
    if(explicitPole)coordinates('ポール（モデル座標）',pole),
    Text(avsFormat822(context,'format.9591557718953429',{'v1': (limits.start.round()).toString(), 'v2': (limits.end.round()).toString()})),
    RangeSlider(min:0,max:180,divisions:180,values:limits,onChanged:(v)=>setState((){limits=v;invalidate();})),
    Wrap(spacing:8,children:[OutlinedButton(onPressed:()=>setState(resetTargets),child: Text(avsMessage822(context,'gui.23bc237454562cd1'))),FilledButton(onPressed:solve,child: Text(avsMessage822(context,'gui.fe2e97b757a4decc')))]),
    if(result!=null)Text(avsFormat822(context,'format.8492b0e57d3d60be',{'v1': (result!.reached?avsMessage822(context,'gui.ff63be46cc63c9a6'):avsMessage822(context,'gui.2fcaa1b377ba1fe0')).toString(), 'v2': (result!.residual.toStringAsFixed(5)).toString(), 'v3': (result!.flexion.toStringAsFixed(2)).toString()})),
    if(error.isNotEmpty)Text(error,style:TextStyle(color:Theme.of(context).colorScheme.error)),
     Text(avsMessage822(context,'gui.c69f2422b9528be0'))
  ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),FilledButton(onPressed:result==null?null:()=>Navigator.pop(context,result!.document),child: Text(avsMessage822(context,'gui.681dd228a5f46939')))]);}
}
class _IkOverlay extends CustomPainter {
  _IkOverlay(this.doc,this.view,this.endId,this.target,this.pole);
  final MeshDocument doc;final MeshView view;final int endId;final List<double>? target,pole;
  @override void paint(Canvas canvas,Size size){
    _PoseOverlay(doc,view,endId).paint(canvas,size);
    Offset point(List<double> p)=>view.project(view.transform(doc.transform(p)),size);
    final f=doc.skin!.frames(doc.armature!),tip=point(f[endId]!.$1),mid=point(f[doc.armature!.joint(endId).parent!]!.$1);
    void marker(List<double> v,Offset from,Color color){final p=point(v),paint=Paint()..color=color..strokeWidth=2..style=PaintingStyle.stroke;canvas.drawLine(from,p,paint);canvas.drawCircle(p,6,paint);canvas.drawLine(p-const Offset(9,0),p+const Offset(9,0),paint);canvas.drawLine(p-const Offset(0,9),p+const Offset(0,9),paint);}
    if(target!=null)marker(target!,tip,Colors.amber);if(pole!=null)marker(pole!,mid,Colors.pinkAccent);
  }
  @override bool shouldRepaint(covariant _IkOverlay old)=>true;
}
