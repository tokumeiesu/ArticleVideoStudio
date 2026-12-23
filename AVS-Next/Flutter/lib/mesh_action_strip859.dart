part of 'mesh_editor.dart';

/// Action keys stay intact. An ordinary model clip supplies the source clock.
class BoneStrip859 {
  const BoneStrip859(this.name,this.startUs,this.endUs,this.offsetUs,this.repeat,this.speed,this.reverse);
  final String name;
  final int startUs,endUs,offsetUs,repeat,speed;
  final bool reverse;
  int get span=>endUs-startUs;
  int get durationUs=>(span*repeat*100+speed-1)~/speed;
  bool get valid=>name.trim()==name&&name.isNotEmpty&&name.runes.length<=80&&
    startUs>=0&&startUs<endUs&&endUs<=86400000000&&offsetUs>=0&&offsetUs<=86400000000&&
    repeat>=1&&repeat<=16&&speed>=25&&speed<=400;
  int actionUs(int us){
    if(us<=offsetUs)return reverse?endUs:startUs;
    final local=us-offsetUs;
    if(local>=durationUs)return reverse?startUs:endUs;
    final advance=(local*speed~/100)%span;
    return reverse?endUs-advance:startUs+advance;
  }
  Json toJson()=>{'name':name,'start_us':startUs,'end_us':endUs,'offset_us':offsetUs,'repeat':repeat,'speed':speed,'reverse':reverse};
  static BoneStrip859 parse(Object? raw,Map<int,List<BoneFrame857>> tracks){
    const bad=FormatException('アクション・ストリップの設定が不正です');
    if(raw is! Map||raw.length!=7)throw bad;
    final name=raw['name'],start=raw['start_us'],end=raw['end_us'],offset=raw['offset_us'],
      repeat=raw['repeat'],speed=raw['speed'],reverse=raw['reverse'];
    if(name is! String||start is! int||end is! int||offset is! int||repeat is! int||speed is! int||reverse is! bool)throw bad;
    final s=BoneStrip859(name,start,end,offset,repeat,speed,reverse);
    final keys=tracks.values.expand((k)=>k).map((x)=>x.us).toList()..sort();
    if(!s.valid||keys.length<2||start<keys.first||end>keys.last)throw bad;
    return s;
  }
}
extension SkinAction859 on MeshSkin{
  MeshSkin withAction859(BoneStrip859? strip)=>MeshSkin._(rows,pose,animation857,trs858,strip,layers860);
  BoneStrip859? defaultAction859(int offset){
    final keys=animation857.values.expand((k)=>k).map((x)=>x.us).toList()..sort();
    if(keys.length<2||keys.first==keys.last)return null;
    return BoneStrip859('Action',keys.first,keys.last,math.max(offset,keys.first),1,100,false);
  }
}
class _ActionDialog859 extends StatefulWidget{
  const _ActionDialog859(this.skin,this.initial,this.clock,{this.tracks860});
  final MeshSkin skin;
  final BoneStrip859 initial;
  final ShapeClock853? clock;
  final Map<int,List<BoneFrame857>>? tracks860;
  @override State<_ActionDialog859> createState()=>_ActionDialogState859();
}
class _ActionDialogState859 extends State<_ActionDialog859>{
  String? error;
  late bool reverse=widget.initial.reverse;
  String seconds(int us)=>(us/1000000).toStringAsFixed(6);
  late final name=TextEditingController(text:widget.initial.name),
    start=TextEditingController(text:seconds(widget.initial.startUs)),
    end=TextEditingController(text:seconds(widget.initial.endUs)),
    offset=TextEditingController(text:seconds(widget.initial.offsetUs)),
    repeat=TextEditingController(text:widget.initial.repeat.toString()),
    speed=TextEditingController(text:widget.initial.speed.toString());
  @override void dispose(){for(final c in [name,start,end,offset,repeat,speed]){c.dispose();}super.dispose();}
  int? us(String text){final n=double.tryParse(text.trim());return n!=null&&n.isFinite&&n>=0&&n<=86400?(n*1000000).round():null;}
  void accept(){
    final a=us(start.text),b=us(end.text),o=us(offset.text),r=int.tryParse(repeat.text.trim()),s=int.tryParse(speed.text.trim());
    try{
      if(a==null||b==null||o==null||r==null||s==null)throw const FormatException('数値を確認してください');
      final next=BoneStrip859.parse(BoneStrip859(name.text.trim(),a,b,o,r,s,reverse).toJson(),widget.tracks860??widget.skin.animation857);
      Navigator.pop(context,next);
    }on FormatException catch(e){setState(()=>error=e.message);}
  }
  @override Widget build(BuildContext context){
    Widget field(TextEditingController c,String label,String id,{bool numeric=true})=>TextField(key:ValueKey(id),controller:c,maxLength:numeric?null:80,
      keyboardType:numeric?const TextInputType.numberWithOptions(decimal:true):TextInputType.text,decoration:InputDecoration(labelText:label));
    return AlertDialog(scrollable:true,title:Text(widget.skin.strip859==null?avsMessage822(context,'gui.1e0077f0bcc1a048'):avsMessage822(context,'gui.de05cfa6affe0326')),
      content:SizedBox(width:430,child:Column(mainAxisSize:MainAxisSize.min,children:[
        field(name,'アクション名','action-name859',numeric:false),
        field(start,'アクション開始（秒）','action-start859'),
        field(end,'アクション終了（秒）','action-end859'),
        field(offset,'クリップ素材上の開始位置（秒）','action-offset859'),
        field(repeat,'反復（1〜16）','action-repeat859'),
        field(speed,'再生速度（25〜400%）','action-speed859'),
        SwitchListTile(title: Text(avsMessage822(context,'gui.7ac1c401294d9bf1')),value:reverse,onChanged:(v)=>setState(()=>reverse=v)),
        Text(avsFormat822(context,'format.e19cc2e8fe2c4249',{'v1': (seconds(widget.initial.durationUs)).toString()})),
        if(error!=null)Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error)),
      ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),
        FilledButton(key:const ValueKey('action-accept859'),onPressed:accept,child:Text(widget.skin.strip859==null?'Push Down':avsMessage822(context,'gui.26f3161d96c7ddfc')))]);
  }
}
