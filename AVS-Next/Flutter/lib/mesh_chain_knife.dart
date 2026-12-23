part of 'mesh_editor.dart';

/// A simple, edge-adjacent chain of complete logical faces. Fractions are
/// canonical (lower vertex ID to higher), including on reversed face winding.
class MeshChainKnife {
  MeshChainKnife(this.source,Set<int> selected){
    final groups=source.logicalTopology.groups.where((g)=>g.triangles.any(selected.contains)).toList();
    if(groups.length<2||groups.length>16||groups.any((g)=>!g.triangles.every(selected.contains))||groups.expand((g)=>g.triangles).toSet().length!=selected.length)throw const FormatException('連続する2～16論理面を全体選択してください');
    final knives=groups.map((g)=>MeshKnife(source,g.triangles.toSet())).toList(),owners=<(int,int),List<int>>{};
    for(var i=0;i<knives.length;i++){for(final e in keys(knives[i])){owners.putIfAbsent(e,()=>[]).add(i);}}
    final adj=List.generate(knives.length,(_)=><(int,(int,int))>[]);
    for(final e in owners.entries){final h=e.value;if(h.length>2)throw const FormatException('分岐する共有辺');if(h.length==2){adj[h[0]].add((h[1],e.key));adj[h[1]].add((h[0],e.key));}}
    final ends=List.generate(knives.length,(i)=>i).where((i)=>adj[i].length==1).toList();
    if(ends.length!=2||adj.any((a)=>a.isEmpty||a.length>2))throw const FormatException('分岐や閉ループのない面列を選択してください');
    final order=<int>[],links=<(int,int)>[];var at=ends.first,prev=-1;
    while(true){if(order.contains(at))throw const FormatException('面列が循環しています');order.add(at);final next=adj[at].where((p)=>p.$1!=prev).toList();if(next.isEmpty)break;if(next.length!=1)throw const FormatException('面列が分岐しています');links.add(next.single.$2);prev=at;at=next.single.$1;}
    if(order.length!=knives.length)throw const FormatException('面列が連続していません');
    chain=List.unmodifiable(order.map((i)=>knives[i]));shared=List.unmodifiable(links);
    starts=List.unmodifiable(keys(chain.first).where((e)=>owners[e]!.length==1));endsAt=List.unmodifiable(keys(chain.last).where((e)=>owners[e]!.length==1));
  }
  final MeshDocument source;
  late final List<MeshKnife> chain;
  late final List<(int,int)> shared,starts,endsAt;
  static List<(int,int)> keys(MeshKnife k)=>List.generate(k.loop.length,(i)=>MeshWeights.key(k.loop[i],k.loop[(i+1)%k.loop.length]));
  int edge(MeshKnife k,(int,int) key)=>keys(k).indexOf(key);
  double local(MeshKnife k,int i,double t)=>k.loop[i]<k.loop[(i+1)%k.loop.length]?t:1-t;
  MeshDocument cut((int,int) start,(int,int) end,List<double> fractions){
    if(!starts.contains(start)||!endsAt.contains(end)||start==end||fractions.length!=chain.length+1||fractions.any((t)=>!t.isFinite||t<=.001||t>=.999))throw const FormatException('始点・終点と各共有辺の位置を指定してください');
    final crossings=[start,...shared,end],plans=<(MeshKnife,int,double,int,double,List<Offset>)>[];
    for(var i=0;i<chain.length;i++){final k=chain[i],a=edge(k,crossings[i]),b=edge(k,crossings[i+1]);if(a<0||b<0||a==b)throw const FormatException('共有辺が不正です');plans.add((k,a,local(k,a,fractions[i]),b,local(k,b,fractions[i+1]),<Offset>[]));}
    return MeshKnife._cutMany(source,plans);
  }
}

class _ChainKnifeDialog extends StatefulWidget {
  const _ChainKnifeDialog(this.chain);final MeshChainKnife chain;
  @override State<_ChainKnifeDialog> createState()=>_ChainKnifeDialogState();
}
class _ChainKnifeDialogState extends State<_ChainKnifeDialog>{
  late (int,int) start=widget.chain.starts.first,end=widget.chain.endsAt.first;
  late final fractions=List<double>.filled(widget.chain.chain.length+1,.5);
  @override Widget build(BuildContext context){final c=widget.chain,colors=Theme.of(context).colorScheme;MeshDocument? candidate;String error='';
    try{candidate=c.cut(start,end,fractions);}on FormatException catch(e){error=e.message;}final result=candidate,crossings=[start,...c.shared,end];
    Widget endpoint(bool first)=>Row(children:[Text(first?avsMessage822(context,'gui.b8e20d38a324ffbf'):avsMessage822(context,'gui.7f5f0f77aa822cd3')),const SizedBox(width:8),Expanded(child:DropdownButton<(int,int)>(isExpanded:true,value:first?start:end,items:[for(final e in first?c.starts:c.endsAt)DropdownMenuItem(value:e,child:Text('${e.$1} → ${e.$2}'))],onChanged:(e){if(e!=null)setState((){if(first){start=e;}else{end=e;}});} ))]);
    return AlertDialog(scrollable:true,title: Text(avsMessage822(context,'gui.152bb365c8e4e011')),content:SizedBox(width:420,child:Column(mainAxisSize:MainAxisSize.min,children:[
      Text(avsFormat822(context,'format.d05e88e008deb147',{'v1': (c.chain.length).toString()})),endpoint(true),endpoint(false),
      for(var i=0;i<fractions.length;i++)...[
        Text('${i==0?avsMessage822(context,'gui.87e903f5b52cb48a'):i==fractions.length-1?avsMessage822(context,'gui.ce02ad947c68e527'):avsFormat822(context,'format.4c97f0c30c23b9b7',{'v1': (i).toString()})}  ${crossings[i].$1} → ${crossings[i].$2}  ${(fractions[i]*100).round()}%'),Slider(min:.01,max:.99,value:fractions[i],onChanged:(v)=>setState(()=>fractions[i]=v)),
        if(i<c.chain.length) SizedBox(height:140,width:double.infinity,child:LayoutBuilder(builder:(_,constraints){final k=c.chain[i],a=c.edge(k,crossings[i]),b=c.edge(k,crossings[i+1]);return CustomPaint(painter:_KnifePainter(k,_KnifeMap(k.boundary,Size(constraints.maxWidth,constraints.maxHeight)),[k.edgePoint(a,c.local(k,a,fractions[i])),k.edgePoint(b,c.local(k,b,fractions[i+1]))],colors));})),
      ],if(error.isNotEmpty)Text(error,style:TextStyle(color:colors.error)),if(result!=null)Text(avsFormat822(context,'format.c7972767bc9a9e02',{'v1': (result.vertices.length).toString(), 'v2': (result.faces.length).toString()})),
    ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.68f563da140e772e'))),FilledButton(onPressed:result==null?null:()=>Navigator.pop(context,result),child: Text(avsMessage822(context,'gui.8badd3533a1a2808')))]);
  }
}
