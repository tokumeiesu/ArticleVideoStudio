part of 'mesh_editor.dart';

/// Snapshot of key tracks; immutable and independent of later edits to the active keys.
class BoneLayer860 {
  BoneLayer860(this.strip,this.tracks,this.fadeInUs,this.fadeOutUs,this.influence,{this.muted=false});
  final BoneStrip859 strip;
  final Map<int,List<BoneFrame857>> tracks;
  final int fadeInUs,fadeOutUs,influence;
  final bool muted;
  Json toJson()=>{'strip':strip.toJson(),'tracks':[for(final e in tracks.entries){'joint':e.key,'keys':e.value.map((k)=>k.toJson()).toList()}],
    'fade_in_us':fadeInUs,'fade_out_us':fadeOutUs,'influence':influence,'muted':muted};
  BoneLayer860 edit({BoneStrip859? strip,int? fadeInUs,int? fadeOutUs,int? influence,bool? muted})=>
    BoneLayer860(strip??this.strip,tracks,fadeInUs??this.fadeInUs,fadeOutUs??this.fadeOutUs,influence??this.influence,muted:muted??this.muted);
  double strength(int time){
    final t=time-strip.offsetUs,d=strip.durationUs;
    if(muted||t<0||t>d)return 0;
    final i=fadeInUs==0?1.0:(t/fadeInUs).clamp(0.0,1.0),o=fadeOutUs==0?1.0:((d-t)/fadeOutUs).clamp(0.0,1.0);
    return math.min(i,o)*influence/100;
  }
  static List<BoneLayer860> parse(Object? data,MeshArmature rig){
    const bad=FormatException('アクションの重ね合わせ設定が不正です');
    if(data is! List||data.length>8)throw bad;
    final out=<BoneLayer860>[];var count=0;
    for(final row in data){
      if(row is! Map||row.length!=6)throw bad;
      final tracks=parseBoneTracks857(row['tracks'],rig),strip=BoneStrip859.parse(row['strip'],tracks);
      final i=row['fade_in_us'],o=row['fade_out_us'],n=row['influence'],m=row['muted'];
      if(i is! int||o is! int||n is! int||m is! bool||i<0||o<0||i>strip.durationUs||o>strip.durationUs||n<0||n>100)throw bad;
      count+=tracks.values.fold(0,(n,k)=>n+k.length);
      if(count>8192)throw bad;
      out.add(BoneLayer860(strip,tracks,i,o,n,muted:m));
    }
    return List.unmodifiable(out);
  }
}
extension SkinActionStack860 on MeshSkin{
  MeshSkin withLayers860(List<BoneLayer860> layers)=>MeshSkin._(rows,pose,animation857,trs858,strip859,layers);
  MeshSkin sourceOnly860()=>withLayers860(const []).withAction859(null);
}
class BoneStackEditor860 extends StatefulWidget{
  const BoneStackEditor860(this.skin,this.clock,this.model,{super.key});
  final MeshSkin skin;
  final ShapeClock853? clock;
  final MeshDocument model;
  MeshArmature get rig=>model.armature!;
  @override State<BoneStackEditor860> createState()=>_BoneStackEditorState860();
}
class _BoneStackEditorState860 extends State<BoneStackEditor860>{
  late final layers=widget.skin.layers860.toList();
  String? error, notice861;
  bool exchangeBusy861=false;
  Future<void> exchange861(Future<void> Function() operation) async {
    if(exchangeBusy861)return;
    setState((){exchangeBusy861=true;error=null;notice861=null;});
    try{await operation();}catch(e){if(mounted)setState(()=>error='$e');}
    finally{if(mounted)setState(()=>exchangeBusy861=false);}
  }
  Future<void> import861(Future<String?> Function() source) => exchange861(()async{
    final text=await source();
    if(text==null||!mounted)return;
    final (origin,action)=BoneActionExchange861.read(text);
    final entry=BoneActionExchange861.sameRig(origin,widget.rig)?action:
      await showDialog<BoneLayer860>(context:context,builder:(_)=>BoneRetargetDialog862(
        origin,widget.model,action,availableKeyCount));
    if(entry==null||!mounted)return;
    final keys=entry.tracks.values.fold(0,(n,k)=>n+k.length);
    if(layers.length>=8||keys>availableKeyCount)throw const FormatException('アクションの数またはキー数の上限を超えます');
    final placement=entry.edit(strip:entry.strip.atOffset861(start),muted:false);
    await open(placement);
  });
  int get start{
    final c=widget.clock;
    return c==null?0:(c.sourceIn*1000000+c.rate~/2)~/c.rate;
  }
  int get availableKeyCount=>8192-layers.fold(0,(n,l)=>n+l.tracks.values.fold(0,(m,k)=>m+k.length));
  Future<void> open(BoneLayer860 layer,[int? index])async{
    final draft=await showDialog<BoneLayer860>(context:context,builder:(_)=>_LayerDialog860(widget.skin,layer));
    if(!mounted||draft==null)return;
    setState((){if(index==null){layers.add(draft);}else{layers[index]=draft;}error=null;});
  }
  void snapshot(){
    final strip=widget.skin.strip859??widget.skin.defaultAction859(start);
    if(strip==null)return;
    final named=BoneStrip859(strip.name=='Action'?'Action ${layers.length+1}':strip.name,strip.startUs,strip.endUs,strip.offsetUs,strip.repeat,strip.speed,strip.reverse);
    open(BoneLayer860(named,widget.skin.animation857,0,0,100));
  }
  void move(int from,int to){setState((){final v=layers.removeAt(from);layers.insert(to,v);});}
  @override Widget build(BuildContext context){
    final activeCount=widget.skin.animation857.values.fold(0,(n,k)=>n+k.length);
    final canAdd=layers.length<8&&activeCount<=availableKeyCount&&widget.skin.defaultAction859(start)!=null;
    return AlertDialog(scrollable:true,title: Text(avsMessage822(context,'gui.f61e79120bbf91a9')),content:SizedBox(width:560,child:Column(mainAxisSize:MainAxisSize.min,children:[
       Text(avsMessage822(context,'gui.42fe5e1542fbe56b')),
      OutlinedButton(key:const ValueKey('layer-capture860'),onPressed:canAdd?snapshot:null,child: Text(avsMessage822(context,'gui.f91b3fc332e3f3a0'))),
      Wrap(spacing:8,children:[
        OutlinedButton.icon(key:const ValueKey('action-import861'),onPressed:exchangeBusy861||layers.length>=8?null:()=>import861(BoneActionExchange861.choose),icon:const Icon(Icons.file_open),label: Text(avsMessage822(context,'gui.4c83dd4803aa54b3'))),
        TextButton(key:const ValueKey('action-paste861'),onPressed:exchangeBusy861||layers.length>=8?null:()=>import861(()async{
          final content=await Clipboard.getData(Clipboard.kTextPlain);
          if(content?.text==null)throw const FormatException('クリップボードにアクションがありません');
          return content!.text;
        }),child: Text(avsMessage822(context,'gui.f2a160f4765723ae'))),
      ]),
      if(notice861!=null)Text(notice861!),
      for(var i=0;i<layers.length;i++)Card(child:ListTile(
        leading:IconButton(tooltip:avsMessage822(context,'gui.e085115834f99e7e'),icon:Icon(layers[i].muted?Icons.volume_off:Icons.volume_up),onPressed:()=>setState(()=>layers[i]=layers[i].edit(muted:!layers[i].muted))),
        title:Text(layers[i].strip.name),
        subtitle:Text(avsFormat822(context,'format.d41dd327810ca8cf',{'v1': ((layers[i].strip.offsetUs / 1000000).toStringAsFixed(3)).toString(), 'v2': (layers[i].influence).toString()})),
        onTap:()=>open(layers[i],i),
        trailing:PopupMenuButton<String>(
            key:ValueKey('action-share861-$i'),tooltip:avsMessage822(context,'gui.5571d7fbda499873'),
            enabled:!exchangeBusy861,
            itemBuilder:(_)=>[
               PopupMenuItem(value:'save',child:Text(avsMessage822(context,'gui.5bbf21fea509d4b0'))),
               PopupMenuItem(value:'copy',child:Text(avsMessage822(context,'gui.274713b3c8b6cf7a'))),
              PopupMenuItem(value:'up',enabled:i>0,child: Text(avsMessage822(context,'gui.5fbcf081f9f49a51'))),
              PopupMenuItem(value:'down',enabled:i+1<layers.length,child: Text(avsMessage822(context,'gui.a0dfbaae598722b4'))),
               PopupMenuItem(value:'remove',child:Text(avsMessage822(context,'gui.36dc5ec368db8fb9'))),
            ],
            onSelected:(choice){
              if(choice=='up'){move(i,i-1);return;}
              if(choice=='down'){move(i,i+1);return;}
              if(choice=='remove'){setState(()=>layers.removeAt(i));return;}
              final entry=layers[i];
              exchange861(()async{
                final text=BoneActionExchange861.encode(entry,widget.rig);
                if(choice=='save'){
                  if(await BoneActionExchange861.save(text,entry.strip.name)&&mounted)setState(()=>notice861='アクションを書き出しました');
                }else{
                  await Clipboard.setData(ClipboardData(text:text));
                  if(mounted)setState(()=>notice861='アクションをコピーしました');
                }
              });
            }),
      )),
      if(error!=null)Text(error!),
    ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),
      FilledButton(key:const ValueKey('layer-apply860'),onPressed:exchangeBusy861?null:()=>Navigator.pop(context,List<BoneLayer860>.of(layers)),child: Text(avsMessage822(context,'gui.26f3161d96c7ddfc')))]);
  }
}
class _LayerDialog860 extends StatefulWidget{
  const _LayerDialog860(this.skin,this.layer);
  final MeshSkin skin;
  final BoneLayer860 layer;
  @override State<_LayerDialog860> createState()=>_LayerDialogState860();
}
class _LayerDialogState860 extends State<_LayerDialog860>{
  late BoneStrip859 strip=widget.layer.strip;
  late final i=TextEditingController(text:sec(widget.layer.fadeInUs)),o=TextEditingController(text:sec(widget.layer.fadeOutUs)),
    n=TextEditingController(text:widget.layer.influence.toString());
  String? error;
  String sec(int us)=>(us/1000000).toStringAsFixed(6);
  int? time(String s){final v=double.tryParse(s);return v!=null&&v.isFinite&&v>=0&&v<=86400?(v*1000000).round():null;}
  @override void dispose(){i.dispose();o.dispose();n.dispose();super.dispose();}
  @override Widget build(BuildContext context){
    Widget field(String label,String id,TextEditingController c)=>TextField(key:ValueKey(id),controller:c,
      keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:InputDecoration(labelText:label));
    return AlertDialog(scrollable:true,title:Text(strip.name),content:SizedBox(width:430,child:Column(mainAxisSize:MainAxisSize.min,children:[
      OutlinedButton(onPressed:()async{
        final saved=await showDialog<BoneStrip859>(context:context,builder:(_)=>_ActionDialog859(widget.skin.withAction859(strip),strip,null,tracks860:widget.layer.tracks));
        if(mounted&&saved!=null)setState(()=>strip=saved);
      },child: Text(avsMessage822(context,'gui.f7c35f01761bac34'))),
      field('フェードイン（秒）','layer-in860',i),field('フェードアウト（秒）','layer-out860',o),field('影響度（%）','layer-influence860',n),
      if(error!=null)Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error)),
    ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),FilledButton(key:const ValueKey('layer-save860'),onPressed:(){
      final a=time(i.text),b=time(o.text),p=int.tryParse(n.text);
      if(a==null||b==null||p==null||a>strip.durationUs||b>strip.durationUs||p<0||p>100){setState(()=>error='フェードはストリップの長さ以内、影響度は0〜100%です');return;}
      Navigator.pop(context,widget.layer.edit(strip:strip,fadeInUs:a,fadeOutUs:b,influence:p));
    },child: Text(avsMessage822(context,'gui.b1faa3be954e667c')))]);
  }
}
