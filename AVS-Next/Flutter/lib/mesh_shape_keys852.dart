part of 'mesh_editor.dart';

/// Relative to the stable Basis; target data never overwrites the source mesh.
class MeshShapeKey852 {
  MeshShapeKey852(this.name,this.value,this.muted,Iterable<List<double>> deltas,{Iterable<ShapeFrame853> animation=const []})
    :animation=List.unmodifiable(animation),deltas=List.unmodifiable(deltas.map((d)=>List<double>.unmodifiable(d)));
  final String name;
  final double value;
  final bool muted;
  final List<List<double>> deltas;
  final List<ShapeFrame853> animation;
  Json toJson()=>{'name':name,'value':value,'muted':muted,'deltas':deltas,if(animation.isNotEmpty)'animation853':animation.map((k)=>k.toJson()).toList()};
  MeshShapeKey852 edit({String? name,double? value,bool? muted,List<List<double>>? deltas,List<ShapeFrame853>? animation})=>
    MeshShapeKey852(name??this.name,value??this.value,muted??this.muted,deltas??this.deltas,animation:animation??this.animation);
  static List<MeshShapeKey852> parseAll(Object? data,int count){
    const error=FormatException('シェイプキーの名前、値、頂点対応が不正です');
    if(data is! List||data.isEmpty||data.length>16)throw error;
    final names={'Basis'};
    return List.unmodifiable(data.map((j){
      if(j is! Map||j.length!=(j.containsKey('animation853')?5:4))throw error;
      final name=j['name'],value=j['value'],mute=j['muted'],raw=j['deltas'];
      if(name is! String||name.isEmpty||name.trim()!=name||name.runes.length>80||!names.add(name)||
         value is! num||!value.isFinite||value<0||value>1||mute is! bool||raw is! List||raw.length!=count)throw error;
      return MeshShapeKey852(name,value.toDouble(),mute,raw.map((v){
        if(v is! List||v.length!=3||v.any((x)=>x is! num||!x.isFinite||x< -8||x>8))throw error;
        return v.map((x)=>(x as num).toDouble()).toList();
      }),animation:j.containsKey('animation853')?ShapeFrame853.parseAll(j['animation853']):const []);
    }));
  }
}
extension MeshShapeEditing852 on MeshDocument {
  MeshDocument withoutShapes852()=>MeshDocument.parse(toJson()..remove('shape_keys852'));
  MeshDocument withShapes852(List<MeshShapeKey852> values){
    final json=toJson()..remove('shape_keys852');
    if(values.isNotEmpty)json['shape_keys852']=values.map((v)=>v.toJson()).toList();
    return MeshDocument.parse(json);
  }
  List<List<double>> mixShapes852([int? time]){
    final result=vertices.map((v)=>v.toList()).toList();
    for(final target in shapeKeys852){
      final value=time==null?target.value:target.valueAt853(time);
      if(target.muted||value==0)continue;
      for(var j=0;j<result.length;j++){
        for(var k=0;k<3;k++){result[j][k]+=value*target.deltas[j][k];}
      }
    }
    return result;
  }
  MeshDocument targetShape852(int index){
    final basis=vertices,deltas=shapeKeys852[index].deltas;
    return shapeBasis855().geometry([for(var i=0;i<basis.length;i++)[for(var j=0;j<3;j++)basis[i][j]+deltas[i][j]]],faces);
  }
  MeshDocument captureShape852(int index,MeshDocument edited){
    final basis=vertices,oldFaces=faces,nextFaces=edited.faces,newVertices=edited.vertices;
    if(basis.length!=newVertices.length||oldFaces.length!=nextFaces.length||
       List.generate(oldFaces.length,(i)=>i).any((i)=>oldFaces[i].join(',')!=nextFaces[i].join(','))){
      throw const FormatException('シェイプキーの編集中は頂点や面の接続を変更できません');
    }
    return withShapes852([for(var i=0;i<shapeKeys852.length;i++)if(i!=index)shapeKeys852[i]else shapeKeys852[i].edit(deltas:[for(var n=0;n<basis.length;n++)[for(var j=0;j<3;j++)newVertices[n][j]-basis[n][j]]])]);
  }
}

Widget shapeTargetDialog852(_MeshEditorState s)=>Dialog(
  child:SizedBox(width:620,height:math.min(500,MediaQuery.sizeOf(s.context).height*.84),
  child:Column(children:[
    ListTile(title:Text(avsText822(s.context,'シェイプキーを編集','Edit Shape Key')),subtitle:Text(avsText822(s.context,'頂点を選択して G / X Y Z、または軸移動でドラッグ','Select vertices, then press G and X, Y, or Z, or drag along an axis.'))),
    Expanded(child:s.meshViewport()),
    Wrap(children:[
      TextButton(onPressed:()=>s.setMeshMode(MeshMode.vertex),child:Text(avsText822(s.context,'頂点選択','Vertex Selection'))),
      TextButton(onPressed:()=>s.refreshShapeEditor852((){s.mode=MeshMode.vertex;s.picked={for(var i=0;i<s.doc.vertices.length;i++)i};}),child:Text(avsText822(s.context,'全頂点','All Vertices'))),
      for(var i=0;i<3;i++)ChoiceChip(label:Text(_shapeAxisLabelL10n(s.context,i)),selected:s.tool.index==i+2,
        onSelected:s.picked.isEmpty?null:(_)=>s.refreshShapeEditor852(()=>s.tool=MeshDragTool.values[i+2])),
      TextButton(onPressed:()=>s.restoreGeometry(s.history,s.redo),child:const Text('Undo'))
    ]),
    if(s.editError.isNotEmpty)Text(s.editError),
    s.editorActions()
  ])));

Widget _shapeKeysPanel852(_MeshEditorState s){
  final doc=s.doc,keys=doc.shapeKeys852;
  final active=s.activeShape852<keys.length?s.activeShape852:-1;
  final key=active<0?null:keys[active];
  final ready=s.dragBase==null&&!s.savingInline;
  final clock=s.widget.shapeClock853,us=clock?.us;
  final shown=key==null?0.0:(us==null?key.value:key.valueAt853(us));
  void replace(MeshShapeKey852 value)=>s.geometryEdit(()=>doc.withShapes852([...keys.take(active),value,...keys.skip(active+1)]));
  void add(bool mix){
    final used=keys.map((k)=>k.name).toSet();
    var i=1;while(used.contains('Key $i')){i++;}
    final basis=doc.vertices,points=mix?doc.mixShapes852(s.widget.shapeClock853?.us):basis;
    s.geometryEdit(()=>doc.withShapes852([...keys,MeshShapeKey852('Key $i',0,false,[
      for(var n=0;n<basis.length;n++)[for(var a=0;a<3;a++)points[n][a]-basis[n][a]]
    ])]));
    if(s.doc.shapeKeys852.length>keys.length)s.refreshShapeEditor852(()=>s.activeShape852=keys.length);
  }
  void changeValue(double v){if(key==null)return;
    if(us!=null&&key.animation.isNotEmpty){replace(key.putFrame853(us,v));}else{replace(key.edit(value:v));}
  }
  Future<void> editTarget()async{
    try {
      final target=doc.targetShape852(active);
      final next=await showDialog<MeshDocument>(context:s.context,builder:(_)=>MeshEditor(initial:target,shapeTarget852:true));
      if(next!=null&&s.mounted&&identical(s.doc,doc))s.geometryEdit(()=>doc.captureShape852(active,next));
    }on FormatException catch(e){if(s.mounted)s.refreshShapeEditor852(()=>s.editError=e.message);}
  }
  return ExpansionTile(title:Text(avsText822(s.context,'シェイプキー','Shape Keys')),initiallyExpanded:true,children:[
    if(!doc.canUseShapeKeys852)Text(avsText822(s.context,'手続きカーブと画像ディスプレイスメントを使用していないメッシュで追加できます。','Available on meshes without procedural curves or image displacement.')),
    if(doc.skin!=null&&keys.isNotEmpty)Text(avsText822(s.context,'頂点形状はポーズ前のBasisで編集します。結果はアーマチュアに追従します。','Edit vertex positions in the pre-pose Basis. The result follows the armature.')),
    if(keys.isNotEmpty)SizedBox(height:math.min(126.0,36.0*(keys.length+1)),child:ListView(children:[
      ListTile(dense:true,visualDensity:VisualDensity.compact,title:const Text('Basis'),selected:active<0,onTap:()=>s.refreshShapeEditor852(()=>s.activeShape852=-1)),
      for(var i=0;i<keys.length;i++)ListTile(dense:true,visualDensity:VisualDensity.compact,
        selected:i==active,title:Text(keys[i].name),trailing:keys[i].muted?const Icon(Icons.visibility_off,size:15):null,
        onTap:()=>s.refreshShapeEditor852(()=>s.activeShape852=i))
    ])),
    Wrap(children:[
      IconButton(tooltip:avsText822(s.context,'シェイプキーを追加','Add Shape Key'),icon:const Icon(Icons.add),onPressed:ready&&doc.canUseShapeKeys852&&keys.length<16?()=>add(false):null),
      IconButton(tooltip:avsText822(s.context,'選択キーを削除','Delete Selected Key'),icon:const Icon(Icons.remove),onPressed:ready&&key!=null?(){s.geometryEdit(()=>doc.withShapes852([...keys.take(active),...keys.skip(active+1)]));s.refreshShapeEditor852(()=>s.activeShape852=-1);}:null),
      IconButton(tooltip:avsText822(s.context,'現在のミックスから新規','New from Current Mix'),icon:const Icon(Icons.layers_outlined),onPressed:ready&&keys.isNotEmpty&&keys.length<16?()=>add(true):null)
    ]),
    if(key!=null)...[
      TextFormField(key:ValueKey(('shape-name',active,key.name)),initialValue:key.name,
        decoration:InputDecoration(isDense:true,labelText:avsText822(s.context,'名前','Name')),onFieldSubmitted:ready?(v)=>replace(key.edit(name:v.trim())):null),
      TextFormField(key:ValueKey(('shape-value',active,shown)),initialValue:shown.toStringAsFixed(3),keyboardType:const TextInputType.numberWithOptions(decimal:true),
        decoration:InputDecoration(isDense:true,labelText:avsText822(s.context,'値 (0–1)','Value (0–1)')),onFieldSubmitted:ready?(v)=>changeValue(double.tryParse(v)??double.nan):null),
      _ShapeValue852(key:ValueKey(('shape-slider',active,shown)),value:shown,onCommit:ready?changeValue:null),
      if(clock!=null) ShapeControls853(keyData:key,value:shown,clock:clock,enabled:ready,onChange:replace),
      Wrap(children:[FilterChip(label:Text(avsText822(s.context,'ミュート','Mute')),selected:key.muted,onSelected:ready?(v)=>replace(key.edit(muted:v)):null),
        TextButton(onPressed:ready?editTarget:null,child:Text(avsText822(s.context,'キー形状を編集','Edit Key Geometry')))])
    ]
  ]);
}
class _ShapeValue852 extends StatefulWidget{
  const _ShapeValue852({super.key,required this.value,required this.onCommit});
  final double value;
  final ValueChanged<double>? onCommit;
  @override State<_ShapeValue852> createState()=>_ShapeValueState852();
}
class _ShapeValueState852 extends State<_ShapeValue852>{
  late double v=widget.value;
  @override Widget build(BuildContext context)=>Slider(value:v,onChanged:widget.onCommit==null?null:(x)=>setState(()=>v=x),
    onChangeEnd:widget.onCommit==null?null:(x){widget.onCommit!(x);if(mounted)setState(()=>v=widget.value);});
}

String _shapeAxisLabelL10n(BuildContext context,int i)=>[avsText822(context,'移動 X','Move X'),avsText822(context,'移動 Y','Move Y'),avsText822(context,'移動 Z','Move Z')][i];
