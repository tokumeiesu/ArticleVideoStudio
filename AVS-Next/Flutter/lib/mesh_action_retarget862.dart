part of 'mesh_editor.dart';

/// Explicit AVS rest-delta transfer. No guessed correspondences or IK.
abstract final class BoneRetarget862 {
  static double _dot(List<double> a,List<double> b)=>MeshDocument.dot(a,b);
  static double _len(List<double> v)=>math.sqrt(_dot(v,v));
  static List<double> _cross(List<double>a,List<double>b)=>
    [a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]];
  static List<double> _mul(List<double> a,double s)=>a.map((x)=>x*s).toList();
  static List<double> _add(List<double>a,List<double>b)=>List.generate(3,(i)=>a[i]+b[i]);
  static List<double> _unit(List<double>a)=>_mul(a,1/_len(a));
  static List<double> _turn(List<double> v,List<double> u,double s,double c)=>
    _add(_add(_mul(v,c),_mul(_cross(u,v),s)),_mul(u,_dot(u,v)*(1-c)));
  static List<double> _angles(List<List<double>> cols,List<double>? near) {
    final x=math.asin((-cols[2][1]).clamp(-1.0,1.0));
    final regular=math.cos(x).abs()>1e-7;
    final y=regular?math.atan2(cols[2][0],cols[2][2]):math.atan2(-cols[0][2],cols[0][0]);
    final z=regular?math.atan2(cols[0][1],cols[1][1]):0.0;
    List<double> deg(List<double> a)=>a.map((v)=>v*180/math.pi).toList();
    if(near==null)return deg([x,y,z]);
    List<double> fit(List<double> a)=>List.generate(3,(i){
      final v=a[i]+((near[i]-a[i])/360).round()*360;
      return v>360?v-360:v< -360?v+360:v;
    });
    final a=fit(deg([x,y,z])),b=fit(deg([math.pi-x,y+math.pi,z+math.pi]));
    double dist(List<double> p)=>List.generate(3,(i)=>math.pow(p[i]-near[i],2).toDouble()).reduce((a,b)=>a+b);
    return dist(a)<=dist(b)?a:b;
  }
  static BoneLayer860 bake(MeshArmature source,MeshArmature target,BoneLayer860 original,Map<int,int> map,
      {required bool scaleMotion,required int budget}) {
    if(map.values.toSet().length!=map.length)throw const FormatException('一つの転送先ボーンに複数指定できません');
    final ratios=<double>[];
    for(final e in map.entries){
      final a=source.joint(e.key),b=target.joint(e.value);
      if((a.parent==null)!=(b.parent==null)||a.parent!=null&&map[a.parent]!=b.parent){
        throw FormatException('親の対応が一致しません: ${a.name} → ${b.name}');
      }
      if(a.parent!=null)ratios.add(_len(b.local)/_len(a.local));
    }
    ratios.sort();
    final global=ratios.isEmpty?1.0:ratios[ratios.length~/2];
    final tracks=<int,List<BoneFrame857>>{};
    var count=0;
    for(final e in original.tracks.entries){
      final id=map[e.key];if(id==null)continue;
      count+=e.value.length;
      if(count>budget)throw const FormatException('追加できるキー数を超えています');
      final a=source.joint(e.key),b=target.joint(id);
      final root=a.parent==null,l=root?global:_len(b.local)/_len(a.local);
      final f=scaleMotion?l:1.0;
      final u=root?const [1.0,0.0,0.0]:_unit(a.local),v=root?u:_unit(b.local);
      final dot=_dot(u,v).clamp(-1.0,1.0).toDouble();
      final c=_cross(u,v),n=_len(c);
      if(n<1e-7&&dot<0)throw FormatException('${a.name}: 正反対のレスト方向は回転軸を一意に決められません');
      final axis=n<1e-7?const [1.0,0.0,0.0]:_mul(c,1/n);
      final frames=<BoneFrame857>[];
      for(final key in e.value){
        late final List<double> angles;
        final s=key.trs.scale,location=key.trs.location;
        if(n<1e-7){angles=key.rotation;}
        else {
          if(s.any((x)=>(x-s.first).abs()>1e-7))throw FormatException('${a.name}: レスト方向が異なる非均等スケールは転送できません');
          final columns=List.generate(3,(i){
            final basis=List.generate(3,(j)=>i==j?1.0:0.0);
            return _turn(MeshSkin._rotate(_turn(basis,axis,-n,dot),key.rotation),axis,n,dot);
          });
          angles=_angles(columns,frames.isEmpty?null:frames.last.rotation);
        }
        final loc=_mul(n<1e-7?location:_turn(location,axis,n,dot),f);
        if(loc.any((v)=>!v.isFinite||v.abs()>2))throw FormatException('${a.name}: 位置補正がAVSの座標上限を超えています');
        frames.add(BoneFrame857(key.us,angles,key.ease,trs:BoneTrs858(loc,s)));
      }
      tracks[id]=frames;
    }
    if(tracks.isEmpty)throw const FormatException('キーのあるボーンを一つ以上対応付けてください');
    final keys=tracks.values.expand((v)=>v).map((v)=>v.us).toList();
    final lo=keys.reduce(math.min),hi=math.max(lo+1,keys.reduce(math.max));
    final from=math.max(original.strip.startUs,lo);
    final to=math.min(original.strip.endUs,hi);
    if(to<=from)throw const FormatException('選択したボーンに元アクション範囲内のキーがありません');
    final s=original.strip,strip=BoneStrip859(s.name,from,to,0,s.repeat,s.speed,s.reverse);
    final layer=BoneLayer860(strip,tracks,math.min(original.fadeInUs,strip.durationUs),
      math.min(original.fadeOutUs,strip.durationUs),original.influence);
    return BoneLayer860.parse([layer.toJson()],target).single;
  }
}

class BoneRetargetDialog862 extends StatefulWidget {
  const BoneRetargetDialog862(this.source,this.model,this.action,this.budget,{super.key});
  final MeshArmature source;
  final MeshDocument model;
  final BoneLayer860 action;
  final int budget;
  @override State<BoneRetargetDialog862> createState()=>_BoneRetargetDialog862();
}
class _BoneRetargetDialog862 extends State<BoneRetargetDialog862>{
  final map=<int,int>{};
  bool motion=true;
  int stage=1;
  String? error;
  BoneLayer860? result;
  List<MeshJoint> get inputs{
    final needed=<int>{};
    for(var id in widget.action.tracks.keys){
      while(needed.add(id)){
        final parent=widget.source.joint(id).parent;if(parent==null)break;id=parent;
      }
    }
    return widget.source.hierarchy.where((j)=>needed.contains(j.id)).toList();
  }
  MeshArmature get target=>widget.model.armature!;
  void update(VoidCallback f)=>setState((){f();result=null;error=null;});
  void preview(){
    try{
      final output=BoneRetarget862.bake(widget.source,target,widget.action,map,
        scaleMotion:motion,budget:widget.budget);
      scene(output,stage);
      setState((){result=output;error=null;});
    }on FormatException catch(e){setState((){result=null;error=e.message;});}
  }
  MeshDocument scene(BoneLayer860 layer,int part){
    final s=layer.strip;
    final t=s.startUs+((s.endUs-s.startUs)*part/2).round();
    final single=layer.edit(strip:BoneStrip859(s.name,s.startUs,s.endUs,0,1,100,false),fadeInUs:0,fadeOutUs:0,muted:false);
    return widget.model.withSkin(widget.model.skin!.withLayers860([single])).evaluate855(t-s.startUs);
  }
  @override Widget build(BuildContext context){
    final keys=widget.action.tracks.keys;
    MeshDocument? frame;
    if(result!=null){try{frame=scene(result!,stage);}on FormatException catch(_){frame=null;}}
    return AlertDialog(scrollable:true,title: Text(avsMessage822(context,'gui.aeb13f02221195cd')),content:SizedBox(width:540,
      child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(avsFormat822(context,'format.4d7a6eb6b15f2b56',{'v1': (widget.action.strip.name).toString()})),
         Text(avsMessage822(context,'gui.e4138af37e378eb2')),
        TextButton(key:const ValueKey('retarget-suggest862'),onPressed:()=>update((){
          map.clear();
          final ids=<int>{};
          for(final j in inputs){
            final matches=target.joints.where((b)=>j.name==b.name&&
              (j.parent==null?b.parent==null:map[j.parent]!=null&&b.parent==map[j.parent])&&!ids.contains(b.id)).toList();
            if(matches.length==1){map[j.id]=matches.single.id;ids.add(matches.single.id);}
          }
        }),child: Text(avsMessage822(context,'gui.0b8d1545ddd70851'))),
        for(final j in inputs)
          DropdownButtonFormField<int>(key:ValueKey('retarget-map862-${j.id}-${map[j.id]??0}'),
            isExpanded:true,initialValue:map[j.id]??0,decoration:InputDecoration(labelText:'${j.name} #${j.id}${keys.contains(j.id)?'':avsMessage822(context,'gui.e1bb54dc60093f05')}'),
            items:[ DropdownMenuItem(value:0,child:Text(avsMessage822(context,'gui.7faf544c34c29211'))),
              for(final b in target.hierarchy)DropdownMenuItem(value:b.id,child:Text('${b.name} #${b.id}',overflow:TextOverflow.ellipsis))],
            onChanged:(v)=>update((){if(v==null||v==0){map.remove(j.id);}else{map[j.id]=v;}})),
        SwitchListTile(value:motion,title: Text(avsMessage822(context,'gui.21406e6f0a1ded93')),onChanged:(v)=>update(()=>motion=v)),
        if(error!=null)Text(error!,key:const ValueKey('retarget-error862')),
        if(frame!=null)...[
          SizedBox(height:160,child:CustomPaint(painter:MeshPainter(frame,false,
            mode:MeshMode.object,picked:const {},view:const MeshView()),child:const SizedBox.expand())),
          SegmentedButton<int>(segments: [ButtonSegment(value:0,label:Text(avsMessage822(context,'gui.f5c3bdbb2a5e3c5a'))),ButtonSegment(value:1,label:Text(avsMessage822(context,'gui.acf67d0bbf5342f9'))),ButtonSegment(value:2,label:Text(avsMessage822(context,'gui.7c88e72106365f00')))],
            selected:{stage},onSelectionChanged:(s)=>setState(()=>stage=s.first)),
           Text(avsMessage822(context,'gui.8114cbc5c0e2ab4d')),
        ],
      ])),actions:[
        TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),
        OutlinedButton(key:const ValueKey('retarget-preview862'),onPressed:preview,child: Text(avsMessage822(context,'gui.2cc36bc30991f297'))),
        FilledButton(key:const ValueKey('retarget-apply862'),onPressed:frame==null?null:()=>Navigator.pop(context,result),child: Text(avsMessage822(context,'gui.ad5caf17ec27c4c8'))),
      ]);
  }
}
