part of 'mesh_gltf.dart';

List<double> _morphAdd865(List<double>a,List<double>b)=>List.generate(3,(i)=>a[i]+b[i]);
List<double> _morphSub865(List<double>a,List<double>b)=>List.generate(3,(i)=>a[i]-b[i]);

/// POSITION targets and the one weights channel belong to the same mesh node.
class _GltfMorph865 {
  _GltfMorph865(this.root,this.bin,this.node,Map mesh,Map instance,int count){
    if(count<1||count>16)bad('シェイプキーは最大16個です');
    final extras=mesh['extras'],names=extras is Map?extras['targetNames']:null;
    if(names!=null&&(names is! List||names.length!=count||names.any((v)=>v is! String)))bad('ターゲット名の数が一致しません');
    final used={'Basis'};
    for(var i=0;i<count;i++){
      final raw=names==null?'Key ${i+1}':(names as List)[i] as String;
      final a=raw.trim().isEmpty?'Key ${i+1}':String.fromCharCodes(raw.trim().runes.take(72));
      var name=a,n=2;
      while(!used.add(name)){name='$a $n';n++;}
      labels.add(name);
    }
    weights=_weights(instance['weights']??mesh['weights'],count);
    final animations=root['animations']==null?const []:MeshGltf._list(root['animations']);
    if(animations.length>1)bad('複数のアクションは1本ずつ書き出してください');
    if(animations.isEmpty)return;
    final animation=MeshGltf._map(animations.single);
    for(final raw in MeshGltf._list(animation['channels'])){
      final c=MeshGltf._map(raw),target=MeshGltf._map(c['target']);
      if(target['path']!='weights'){
        if(root['skins']==null||MeshGltf._list(root['skins']).isEmpty)bad('シェイプキー以外のチャンネルは骨格付き素材のみ対応します');
        continue;
      }
      if(target['node']!=node||frames.isNotEmpty)bad('モーフアニメーションは対象メッシュ1本のみです');
      final s=MeshGltf._at(animation['samplers'],c['sampler']),mode=s['interpolation']??'LINEAR';
      if(mode!='LINEAR'&&mode!='STEP')bad('モーフの補間はLINEARまたはSTEPのみです。Blenderでサンプリング書き出ししてください');
      final t=_floats(s['input'],'SCALAR',1,256);
      final values=_floats(s['output'],'SCALAR',1,256*count);
      if(values.length!=t.length*count)bad('アニメーションの時刻とウェイト数が一致しません');
      var previous=-1;
      for(var i=0;i<t.length;i++){
        final seconds=t[i].single;
        if(seconds<0||seconds>86400)bad('シェイプキーの時刻が不正です');
        final us=(seconds*1000000).round();
        if(us<=previous)bad('シェイプキーの時刻が重複しています');
        previous=us;
        frames.add((us,_weights(List.generate(count,(k)=>values[i*count+k].single),count),mode=='STEP'));
      }
    }
  }

  static _GltfMorph865? forScene(Map root,ByteData bin,Map scene){
    final nodes=MeshGltf._list(root['nodes']),meshes=MeshGltf._list(root['meshes']);
    final candidates=<int>[];
    for(var i=0;i<meshes.length;i++){
      final mesh=MeshGltf._map(meshes[i]);
      if(MeshGltf._list(mesh['primitives']).any((p)=>MeshGltf._map(p).containsKey('targets')))candidates.add(i);
    }
    if(candidates.isEmpty)return null;
    final seen=<int>{},meshNodes=<int>[];
    void visit(int id,int depth){
      if(depth>32||!seen.add(id))bad('階層の循環または複数の親があります');
      final n=MeshGltf._map(nodes[id]);
      if(n.containsKey('mesh'))meshNodes.add(id);
      if(n['children']!=null){for(final c in MeshGltf._list(n['children'])){visit(MeshGltf._int(c,nodes.length-1),depth+1);}}
    }
    for(final id in MeshGltf._list(scene['nodes'])){visit(MeshGltf._int(id,nodes.length-1),0);}
    if(meshNodes.length!=1||candidates.length!=1)bad('シェイプキーは単一メッシュのみ読み込めます');
    final n=MeshGltf._map(nodes[meshNodes.single]),index=MeshGltf._int(n['mesh'],meshes.length-1);
    if(index!=candidates.single)bad('シェイプキーのメッシュが選ばれていません');
    final m=MeshGltf._map(meshes[index]),p=MeshGltf._map(MeshGltf._list(m['primitives']).first);
    return _GltfMorph865(root,bin,meshNodes.single,m,n,MeshGltf._list(p['targets']).length);
  }

  final Map root;
  final ByteData bin;
  final int node;
  late final List<double> weights;
  final labels=<String>[];
  final frames=<(int,List<double>,bool)>[];
  final rows=<List<List<double>>>[];
  static Never bad(String msg)=>MeshGltf._fail('シェイプキー: $msg');
  static List<double> _weights(Object? raw,int count){
    if(raw==null)return List.filled(count,0.0);
    if(raw is! List||raw.length!=count||raw.any((v)=>v is! num||!v.isFinite||v<0||v>1))bad('ウェイトは0〜1の範囲で指定してください');
    return raw.cast<num>().map((x)=>x.toDouble()).toList();
  }
  bool _sameRow(List<List<double>> a,List<List<double>> b){
    for(var i=0;i<a.length;i++){for(var k=0;k<3;k++){if((a[i][k]-b[i][k]).abs()>1e-8)return false;}}
    return true;
  }
  (int,int) _view(Object? id,Object? relative,int count,int element,int alignment,{bool strideAllowed=false}){
    final v=MeshGltf._at(root['bufferViews'],id), length=bin.lengthInBytes;
    final off=MeshGltf._int(v['byteOffset']??0,length),size=MeshGltf._int(v['byteLength'],length),
      rel=MeshGltf._int(relative??0,size),stride=MeshGltf._int(v['byteStride']??element,252);
    if(v['buffer']!=0||v.containsKey('extensions')||(!strideAllowed&&v.containsKey('byteStride'))||
      (off+rel)%alignment!=0||stride%alignment!=0||stride<element||off+size>length||rel+(count-1)*stride+element>size){
      bad('データが宣言バッファーの範囲外です');
    }
    return (off+rel,stride);
  }
  List<List<double>> _floats(Object? id,String type,int width,int max,{bool sparseAllowed=false}){
    final a=MeshGltf._at(root['accessors'],id),count=MeshGltf._int(a['count'],max);
    if(count==0||a['componentType']!=5126||a['type']!=type||a['normalized']==true||a.containsKey('extensions')||
      (!sparseAllowed&&a.containsKey('sparse')))bad('アクセサー形式が不正です');
    final result=List.generate(count,(_)=>List.filled(width,0.0));
    void read(int at,List<double> v){
      for(var j=0;j<width;j++){
        final x=bin.getFloat32(at+4*j,Endian.little);
        if(!x.isFinite||x.abs()>1e12)bad('データの数値が不正です');
        v[j]=x;
      }
    }
    if(a.containsKey('bufferView')){
      final (start,stride)=_view(a['bufferView'],a['byteOffset'],count,width*4,4,strideAllowed:sparseAllowed);
      for(var i=0;i<count;i++){read(start+i*stride,result[i]);}
    }else if(!a.containsKey('sparse')||a.containsKey('byteOffset')){bad('アクセサーのデータ参照がありません');}
    if(a.containsKey('sparse')){
      final s=MeshGltf._map(a['sparse']),n=MeshGltf._int(s['count'],count),x=MeshGltf._map(s['indices']),v=MeshGltf._map(s['values']);
      final kind=x['componentType'],size=kind==5121?1:kind==5123?2:kind==5125?4:0;
      if(n==0||size==0||s.containsKey('extensions')||x.containsKey('extensions')||v.containsKey('extensions'))bad('疎データの形式が不正です');
      final (ix,step)=_view(x['bufferView'],x['byteOffset'],n,size,size);
      final (value,vstep)=_view(v['bufferView'],v['byteOffset'],n,width*4,4);
      var previous=-1;
      for(var i=0;i<n;i++){
        final at=ix+i*step,j=kind==5121?bin.getUint8(at):kind==5123?bin.getUint16(at,Endian.little):bin.getUint32(at,Endian.little);
        if(j<=previous||j>=count)bad('疎データの頂点番号が不正です');
        previous=j;read(value+i*vstep,result[j]);
      }
    }
    return result;
  }
  List<List<List<double>>> deltas(Map primitive,int count){
    final entries=MeshGltf._list(primitive['targets']);
    if(entries.length!=labels.length)bad('面グループ間でターゲット数が一致しません');
    return entries.map((item){
      final target=MeshGltf._map(item);
      if(!target.containsKey('POSITION')||target.keys.any((k)=>!const ['POSITION','NORMAL','TANGENT'].contains(k)))bad('位置変位を含むターゲットのみ対応します');
      final d=_floats(target['POSITION'],'VEC3',3,MeshDocument.maxVertices,sparseAllowed:true);
      if(d.length!=count)bad('ターゲットとBasisの頂点数が一致しません');
      // AVS derives its surface normals after shape and skin evaluation.
      return d;
    }).toList();
  }
  List<Map<String,dynamic>> document(double radius)=>[
    for(var i=0;i<labels.length;i++){
      'name':labels[i], 'value':weights[i], 'muted':false,
      'deltas':[for(final row in rows)row[i].map((x)=>x/radius).toList()],
      if(frames.isNotEmpty)'animation853':[for(final f in frames){'us':f.$1,'value':f.$2[i],'ease':f.$3?'constant':'linear'}]
    }
  ];
}
