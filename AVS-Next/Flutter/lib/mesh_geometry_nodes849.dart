part of 'mesh_editor.dart';

/// Blender-style Geometry sockets evaluated without changing the original AVSM.
enum GeometryKind849{
  group_input('グループ入力',0),cube('立方体',0),grid('グリッド',0),
  transform('ジオメトリを変換',1),join_geometry('ジオメトリを結合',1),group_output('グループ出力',1),
  mesh_to_points('メッシュの頂点をポイントに変換',1),distribute_points_on_faces('面にポイント配置',1),
  instance_on_points('ポイントにインスタンス作成',2),realize_instances('インスタンスを実体化',1),uv_sphere('UV球',0),cylinder('円柱',0),cone('円錐',0),merge_by_distance('距離でマージ',1),ico_sphere('ICO球',0),subdivide_mesh('メッシュ細分化',1),set_position('位置設定',1),flip_faces('面を反転',1),translate_instances('インスタンスを移動',1),scale_instances('インスタンスを拡大縮小',1);
  const GeometryKind849(this.label,this.sockets);
  final String label;
  final int sockets;
  bool acceptsSockets877(int count)=>this==GeometryKind849.join_geometry?count>=1&&count<=8:count==sockets;
  String input850(int i)=>switch(this){
    GeometryKind849.distribute_points_on_faces||GeometryKind849.mesh_to_points||GeometryKind849.flip_faces||GeometryKind849.subdivide_mesh=>'メッシュ',
    GeometryKind849.instance_on_points=>i==0?'ポイント':'インスタンス用メッシュ',
    GeometryKind849.translate_instances||GeometryKind849.scale_instances=>'インスタンス',
    GeometryKind849.join_geometry=>'ジオメトリ '+(i+1).toString(),
    _=>'ジオメトリ',
  };
  String get output850=>switch(this){
    GeometryKind849.flip_faces||GeometryKind849.subdivide_mesh||GeometryKind849.ico_sphere||GeometryKind849.uv_sphere||GeometryKind849.cylinder||GeometryKind849.cone=>'メッシュ',
    GeometryKind849.distribute_points_on_faces||GeometryKind849.mesh_to_points=>'ポイント',
    GeometryKind849.instance_on_points||GeometryKind849.translate_instances||GeometryKind849.scale_instances=>'インスタンス',_=>'ジオメトリ',
  };
  bool get adjustable850=>const [GeometryKind849.translate_instances,GeometryKind849.scale_instances,GeometryKind849.set_position,GeometryKind849.subdivide_mesh,GeometryKind849.ico_sphere,GeometryKind849.merge_by_distance,GeometryKind849.cube,GeometryKind849.grid,GeometryKind849.uv_sphere,GeometryKind849.cylinder,GeometryKind849.cone,GeometryKind849.transform,
    GeometryKind849.instance_on_points,GeometryKind849.distribute_points_on_faces].contains(this);
}

class GeometryNode849{
  GeometryNode849(this.id,this.kind,this.inputs,this.a,this.b,this.c,this.position);
  factory GeometryNode849.make(int id,GeometryKind849 kind,Offset at,{int input=0})=>GeometryNode849(id,kind,List.filled(kind.sockets,input),
    kind==GeometryKind849.scale_instances?[1,1,1]:kind==GeometryKind849.subdivide_mesh?[1,0,0]:kind==GeometryKind849.ico_sphere?[1,1,0]:kind==GeometryKind849.merge_by_distance?[.001,0,0]:kind==GeometryKind849.cylinder||kind==GeometryKind849.cone?[32,1,1]:kind==GeometryKind849.cube||kind==GeometryKind849.grid?[2,2,2]:kind==GeometryKind849.distribute_points_on_faces?[10,0,0]:[0,0,0],
    kind==GeometryKind849.cone?[0,1,2]:kind==GeometryKind849.cylinder?[1,2,0]:kind==GeometryKind849.uv_sphere?[32,16,1]:kind==GeometryKind849.grid?[3,3,0]:[0,0,0],kind==GeometryKind849.cone?[0,1,1]:[1,1,1],at);
  final int id;
  final GeometryKind849 kind;
  final List<int> inputs;
  final List<double> a,b,c;
  final Offset position;
  GeometryNode849 copy({List<int>? inputs,List<double>? a,List<double>? b,List<double>? c,Offset? position})=>GeometryNode849(id,kind,inputs??this.inputs,a??this.a,b??this.b,c??this.c,position??this.position);
  Json toJson()=>{'id':id,'kind':kind.name,'inputs':inputs,'a':a,'b':b,'c':c,'x':position.dx,'y':position.dy};
  factory GeometryNode849.parse(Object? object){
    if(object is! Map||object.length!=8||
        !const ['id','kind','inputs','a','b','c','x','y'].every(object.containsKey))throw const FormatException('Geometry Nodes: ノード形式');
    final kind=GeometryKind849.values.where((k)=>k.name==object['kind']).firstOrNull;
    final rawId=object['id'],input=object['inputs'],x=object['x'],y=object['y'];
    if(kind==null||rawId is! int||input is! List||!kind.acceptsSockets877(input.length)||input.any((i)=>i is! int)||x is! num||y is! num)throw const FormatException('Geometry Nodes: 型が不正');
    List<double> v(String k){final a=object[k];if(a is! List||a.length!=3||a.any((n)=>n is! num||!n.isFinite))throw const FormatException('Geometry Nodes: ベクトル形式');return [for(final n in a)(n as num).toDouble()];}
    return GeometryNode849(rawId,kind,input.cast<int>().toList(),v('a'),v('b'),v('c'),Offset(x.toDouble(),y.toDouble()));
  }
}

class _Geometry849{
  _Geometry849(this.v,this.f,this.slots,this.uv);
  final List<List<double>> v;
  final List<List<int>> f;
  final List<int> slots;
  final List<Offset>? uv;
}

class GeometryGraph849{
  GeometryGraph849(List<GeometryNode849> nodes,this.output):nodes=List.unmodifiable(nodes){validate();}
  factory GeometryGraph849.initial()=>GeometryGraph849([GeometryNode849.make(0,GeometryKind849.group_input,const Offset(36,60)),GeometryNode849.make(1,GeometryKind849.group_output,const Offset(420,60))],1);
  final List<GeometryNode849> nodes;
  final int output;
  GeometryNode849 node(int id)=>nodes.firstWhere((n)=>n.id==id);
  Json toJson()=>{'nodes':nodes.map((n)=>n.toJson()).toList(),'output':output};
  factory GeometryGraph849.parse(Object? raw){
    if(raw is! Map||raw.length!=2||raw['nodes'] is! List||raw['output'] is! int)throw const FormatException('Geometry Nodes: グラフ形式');
    final list=raw['nodes'] as List;
    if(list.length>16)throw const FormatException('Geometry Nodes: ノードは16個まで');
    return GeometryGraph849(list.map(GeometryNode849.parse).toList(),raw['output'] as int);
  }
  void validate(){
    bool bounded(List<double> a,double l,double h)=>a.length==3&&a.every((v)=>v>=l&&v<=h);
    if(nodes.length<2||nodes.length>16||nodes.map((n)=>n.id).toSet().length!=nodes.length||
       nodes.where((n)=>n.kind==GeometryKind849.group_input).length!=1||
       nodes.where((n)=>n.kind==GeometryKind849.group_output&&n.id==output).length!=1||
       nodes.where((n)=>n.kind==GeometryKind849.group_output).length!=1)throw const FormatException('Geometry Nodes: グループ入出力または個数が不正');
    final source=nodes.where((n)=>n.kind!=GeometryKind849.group_output).map((n)=>n.id).toSet();
    for(final n in nodes){
      final valid=switch(n.kind){
        GeometryKind849.transform=>bounded(n.a,-8,8)&&bounded(n.b,-360,360)&&bounded(n.c,.01,8),
        GeometryKind849.instance_on_points=>bounded(n.b,-360,360)&&bounded(n.c,.01,4),
        GeometryKind849.distribute_points_on_faces=>n.a[0]>=0&&n.a[0]<=128&&n.b[0]>=0&&n.b[0]<=65535&&n.b[0]==n.b[0].roundToDouble(),
        GeometryKind849.translate_instances=>bounded(n.a,-8,8)&&(n.c[0]==0||n.c[0]==1),
        GeometryKind849.scale_instances=>bounded(n.a,.01,8)&&bounded(n.b,-8,8)&&(n.c[0]==0||n.c[0]==1),
        GeometryKind849.set_position=>bounded(n.a,-8,8),
        GeometryKind849.subdivide_mesh=>n.a[0]>=0&&n.a[0]<=6&&n.a[0]==n.a[0].roundToDouble(),
        GeometryKind849.ico_sphere=>n.a[0]>=.01&&n.a[0]<=4&&n.a[1]>=1&&n.a[1]<=5&&n.a[1]==n.a[1].roundToDouble(),
        GeometryKind849.merge_by_distance=>n.a[0]>=0&&n.a[0]<=8&&(n.a[1]==0||n.a[1]==1),
        GeometryKind849.cone=>_validCone874(n.a,n.b,n.c[0]),
        GeometryKind849.cylinder=>_validCylinder873(n.a,n.b),
        GeometryKind849.uv_sphere=>n.b[0]>=3&&n.b[1]>=2&&n.b[0]<=1024&&n.b[1]<=1024&&
          n.b.take(2).every((v)=>v==v.roundToDouble())&&n.b[2].isFinite&&n.b[2]>0&&n.b[2]<=4&&
          n.b[0]*(n.b[1]-1)+2<=MeshDocument.maxVertices&&2*n.b[0]*(n.b[1]-1)<=MeshDocument.maxFaces,
        GeometryKind849.cube=>bounded(n.a,.01,8),
        GeometryKind849.grid=>bounded(n.a,.01,8)&&n.b.take(2).every((v)=>v>=2&&v<=16&&v==v.roundToDouble()),
        _=>true};
      if(!valid||n.id<0||n.id>65535||!n.position.isFinite||n.position.dx.abs()>4096||n.position.dy.abs()>4096||!n.kind.acceptsSockets877(n.inputs.length)||!n.inputs.every(source.contains))throw const FormatException('Geometry Nodes: 接続または値が範囲外');
    }
    final states=<int,bool>{};
    void visit(int id){final s=states[id];if(s==true)return;if(s==false)throw const FormatException('Geometry Nodes: 循環接続はできません');states[id]=false;node(id).inputs.forEach(visit);states[id]=true;}
    for(final n in nodes){visit(n.id);}
  }
  GeometryGraph849 set(GeometryNode849 changed)=>GeometryGraph849([for(final n in nodes)n.id==changed.id?changed:n],output);
  GeometryGraph849 link(int from,int to,int socket){
    final n=node(to);final next=[...n.inputs];
    if(socket==next.length&&n.kind==GeometryKind849.join_geometry&&next.length<8){next.add(from);}
    else if(socket>=0&&socket<next.length){next[socket]=from;}
    else{throw const FormatException('Geometry Nodes: 接続の範囲外です');}
    return set(n.copy(inputs:next));
  }
  GeometryGraph849 removeJoinInput877(int to,int socket){
    final n=node(to);
    if(n.kind!=GeometryKind849.join_geometry||n.inputs.length<2||socket<0||socket>=n.inputs.length)return this;
    return set(n.copy(inputs:[...n.inputs]..removeAt(socket)));
  }
  GeometryGraph849 moveJoinInputUp877(int to,int socket){
    final n=node(to);
    if(n.kind!=GeometryKind849.join_geometry||socket<=0||socket>=n.inputs.length)return this;
    final input=[...n.inputs],moved=input.removeAt(socket);input.insert(socket-1,moved);
    return set(n.copy(inputs:input));
  }
  GeometryGraph849 add(GeometryKind849 kind,Offset at){
    if(nodes.length>=16)throw const FormatException('Geometry Nodes: ノードは16個まで');
    final id=nodes.map((n)=>n.id).reduce(math.max)+1,input=nodes.firstWhere((n)=>n.kind==GeometryKind849.group_input).id;
    return GeometryGraph849([...nodes,GeometryNode849.make(id,kind,at,input:input)],output);
  }
  GeometryGraph849 remove(int id){
    final n=node(id);if(n.kind==GeometryKind849.group_input||n.kind==GeometryKind849.group_output)return this;
    final bypass=n.inputs.firstOrNull??nodes.firstWhere((e)=>e.kind==GeometryKind849.group_input).id;
    return GeometryGraph849([for(final e in nodes)if(e.id!=id)e.copy(inputs:[for(final v in e.inputs)v==id?bypass:v])],output);
  }
  MeshDocument evaluate(MeshDocument doc){
    if(!doc.weights.isEmpty||doc.uvSeams.isNotEmpty)throw const FormatException('Geometry Nodes: クリース／エッジウェイト／UVシームには未対応です');
    final src=_Geometry849(doc.vertices,doc.faces,List.generate(doc.faces.length,doc.slotAt),doc.uv);
    final cache=<int,_Component850>{};
    _Component850 run(int id)=>cache.putIfAbsent(id,(){
      final n=node(id);
      _Component850 read(int i)=>run(n.inputs[i]);
      final _Geometry849 next;
      switch(n.kind){
        case GeometryKind849.group_input:next=src;
        case GeometryKind849.group_output:
        case GeometryKind849.realize_instances:next=read(0).realize();
        case GeometryKind849.mesh_to_points:return _Points850(_Mesh850(read(0).asMesh()).asPoints());
        case GeometryKind849.distribute_points_on_faces:return _distribute850(read(0).asMesh(),n.a[0],n.b[0].toInt());
        case GeometryKind849.instance_on_points:return _Instances850(read(0).asPoints(),read(1).asMesh(),_transformPoints850(_identity880,n.b,n.c,const [0,0,0]));
        case GeometryKind849.transform:
          final source=read(0);
          if(source is _Points850){return _Points850(_transformPoints850(source.points,n.b,n.c,n.a));}
          final old=source.asMesh();final v=_transformPoints850(old.v,n.b,n.c,n.a);
          next=_Geometry849(v,old.f,old.slots,old.uv);
        case GeometryKind849.join_geometry:
          final joined=_joinGeometry877([for(var i=0;i<n.inputs.length;i++)read(i)]);
          if(joined is _Points850)return joined;
          next=joined.asMesh();
        case GeometryKind849.cube:
          final base=MeshDocument.initial().edit(primitive:'cube');
          next=_Geometry849([for(final p in base.vertices)List.generate(3,(i)=>p[i]*n.a[i]*.5)],base.faces,List.filled(base.faces.length,0),null);
        case GeometryKind849.translate_instances:
          final source=read(0);
          return source is _Instances850?_translateInstances880(source,_blenderPoint880(n.a),n.c[0]==1):source;
        case GeometryKind849.scale_instances:
          final source=read(0);
          return source is _Instances850?_scaleInstances880(source,[n.a[0],n.a[2],n.a[1]],_blenderPoint880(n.b),n.c[0]==1):source;
        case GeometryKind849.set_position:
          final source=read(0),offset=[n.a[0],n.a[2],-n.a[1]];
          if(source is _Points850)return _Points850(_offset879(source.points,offset));
          if(source is _Instances850)return _Instances850(_offset879(source.points,offset),source.prototype,source.basis);
          final m=source.asMesh();
          next=_Geometry849(_offset879(m.v,offset,checkBounds:false),m.f,m.slots,m.uv);
        case GeometryKind849.flip_faces:
          final source=read(0);
          if(source is! _Mesh850)return source;
          final m=source.asMesh(),uv=m.uv;
          next=_Geometry849(m.v,[for(final f in m.f)[f[0],f[2],f[1]]],m.slots,
            uv==null?null:[for(var i=0;i<uv.length;i+=3)...[uv[i],uv[i+2],uv[i+1]]]);
        case GeometryKind849.subdivide_mesh:
          next=_subdivideMesh878(read(0).asMesh(),n.a[0].toInt());
        case GeometryKind849.ico_sphere:
          next=_icoSphere876(n.a[0],n.a[1].toInt());
        case GeometryKind849.merge_by_distance:
          final component=read(0);
          final connected=n.a[1]==1;
          if(component is _Points850){
            return connected?component:_Points850(_mergeMap875(component.points,n.a[0],null).$1);
          }
          next=_mergeMesh875(component.asMesh(),n.a[0],connected);
        case GeometryKind849.cone:
          next=_frustum874(n.a[0].toInt(),n.a[1].toInt(),n.a[2].toInt(),n.b[0],n.b[1],n.b[2],n.c[0].toInt(),baseOrigin:true);
        case GeometryKind849.cylinder:
          next=_cylinder873(n.a[0].toInt(),n.a[1].toInt(),n.a[2].toInt(),n.b[0],n.b[1],n.b[2].toInt());
        case GeometryKind849.uv_sphere:
          next=_uvSphere872(n.b[0].toInt(),n.b[1].toInt(),n.b[2]);
        case GeometryKind849.grid:
          final nx=n.b[0].toInt(),ny=n.b[1].toInt(),v=<List<double>>[],f=<List<int>>[],uv=<Offset>[];
          for(var y=0;y<ny;y++){for(var x=0;x<nx;x++){v.add([(x/(nx-1)-.5)*n.a[0],(y/(ny-1)-.5)*n.a[1],0]);}}
          for(var y=0;y<ny-1;y++){for(var x=0;x<nx-1;x++){final a=y*nx+x;for(final t in [[a,a+1,a+nx+1],[a,a+nx+1,a+nx]]){f.add(t);for(final i in t){uv.add(Offset((i%nx)/(nx-1),(i~/nx)/(ny-1)));}}}}
          next=_Geometry849(v,f,List.filled(f.length,0),uv);
      }
      if(next.v.expand((p)=>p).any((x)=>!x.isFinite||x.abs()>4)||next.f.any((f)=>MeshDocument.dot(MeshDocument.normal(next.v,f),MeshDocument.normal(next.v,f))<=1e-12))throw const FormatException('Geometry Nodes: 出力形状が範囲外、または面が潰れています');
      return _Mesh850(next.uv==null&&src.uv!=null?_Geometry849(next.v,next.f,next.slots,List.filled(3*next.f.length,Offset.zero)):next);
    });
    final out=run(output).asMesh();final j=doc.toJson()..remove('logical_faces')..remove('curve_recipe')..remove('uv');
    return MeshDocument.parse({...j,'schema':2,'vertices':out.v,'faces':out.f,if(out.uv!=null)'uv':MeshUv.json(out.uv!),
     if(doc.slots.isNotEmpty)'palette':{'slots':doc.slots.map((m)=>m.toJson()).toList(),'faces':out.slots}});
  }
}

// The same polar mesh and UV seams as the Blender UV Sphere node's coordinate contract.
// AVSM stores triangles, so each middle quad is consistently split along its diagonal.
_Geometry849 _uvSphere872(int segments,int rings,double radius){
  final v=<List<double>>[[0,radius,0]],f=<List<int>>[],uv=<Offset>[];
  int idx(int row,int col)=>1+(row-1)*segments+col%segments;
  Offset coord(double col,int row)=>Offset(col/segments,1-row/rings);
  for(var row=1;row<rings;row++){
    final theta=row*math.pi/rings,xy=radius*math.sin(theta),z=radius*math.cos(theta);
    for(var col=0;col<segments;col++){
      final phi=col*2*math.pi/segments;
      v.add([xy*math.cos(phi),z,-xy*math.sin(phi)]);
    }
  }
  final south=v.length;v.add([0,-radius,0]);
  void tri(List<int> corners,List<Offset> tex){f.add(corners);uv.addAll(tex);}
  for(var col=0;col<segments;col++){
    tri([0,idx(1,col),idx(1,col+1)],[coord(col+.5,0),coord(col.toDouble(),1),coord(col+1.0,1)]);
  }
  for(var row=1;row<rings-1;row++){
    for(var col=0;col<segments;col++){
      final a=idx(row,col),b=idx(row+1,col),c=idx(row+1,col+1),d=idx(row,col+1);
      final ta=coord(col.toDouble(),row),tb=coord(col.toDouble(),row+1),tc=coord(col+1.0,row+1),td=coord(col+1.0,row);
      tri([a,b,c],[ta,tb,tc]);tri([a,c,d],[ta,tc,td]);
    }
  }
  for(var col=0;col<segments;col++){
    tri([south,idx(rings-1,col+1),idx(rings-1,col)],
      [coord(col+.5,rings),coord(col+1.0,rings-1),coord(col.toDouble(),rings-1)]);
  }
  return _Geometry849(v,f,List.filled(f.length,0),uv);
}

bool _validCylinder873(List<double> a,List<double> b){
  bool whole(double v,int lo,int hi)=>v.isFinite&&v>=lo&&v<=hi&&v==v.roundToDouble();
  if(a.length!=3||b.length!=3||!whole(a[0],3,512)||!whole(a[1],1,512)||
    !whole(a[2],1,512)||!whole(b[2],0,2)||!(b[0]>0&&b[0]<=4&&b[1]>0&&b[1]<=8))return false;
  final sides=a[1],n=a[0],rings=a[2],mode=b[2];
  final capVertices=mode==2?0:n*(rings-1)+(mode==1?1:0);
  final capFaces=mode==2?0:2*n*(rings-1)+(mode==1?n:n-2);
  return n*(sides+1)+2*capVertices<=MeshDocument.maxVertices&&2*n*sides+2*capFaces<=MeshDocument.maxFaces;
}

// Blender's local Z axis maps to AVS Y. The cap modes preserve boundaries and
// center topology; AVSM stores the side quads and N-gon interiors as triangles.
_Geometry849 _cylinder873(int n,int sides,int rings,double radius,double depth,int mode)=>
    _frustum874(n,sides,rings,radius,radius,depth,mode);
_Geometry849 _frustum874(int n,int sides,int rings,double rt,double rb,double depth,int mode,{bool baseOrigin=false}){
  final v=<List<double>>[],f=<List<int>>[],uv=<Offset>[];
  final circle=[for(var k=0;k<n;k++)(math.cos(k*2*math.pi/n),math.sin(k*2*math.pi/n))];
  void tri(List<int> a,List<Offset> t){f.add(a);uv.addAll(t);}
  void quad(List<int> a,List<Offset> t){
    tri([a[0],a[1],a[2]],[t[0],t[1],t[2]]);
    tri([a[0],a[2],a[3]],[t[0],t[2],t[3]]);
  }
  void ring(double r,double z){for(final (x,y) in circle){v.add([r*x,z,-r*y]);}}
  final wallStart=<int>[];
  final top=baseOrigin?depth:depth/2,bottom=top-depth;
  bool pointed(int i)=>(i==0&&rt==0)||(i==sides&&rb==0);
  for(var i=0;i<=sides;i++){
    final t=i/sides,z=top-depth*t;
    wallStart.add(v.length);
    if(pointed(i)){v.add([0,z,0]);}
    else{ring(rt==rb?rt:rt*(1-t)+rb*t,z);}
  }
  int wall(int i,int k)=>wallStart[i]+(pointed(i)?0:k%n);
  Offset coneSideUv(int i,int k){
    final (x,y)=circle[k%n];final r=(rt==0?i:sides-i)*.225/sides;
    return Offset((rt==0 ? .25 : .75)+x*r,.75-y*r);
  }
  Offset sideUv(int i,int k)=>Offset(k/n,(1-i/sides)*(mode==2?1:.5));
  for(var i=0;i<sides;i++){
    for(var k=0;k<n;k++){
      final tex=rt==0||rb==0?coneSideUv:sideUv;
      if(pointed(i)){
        tri([wall(i,k),wall(i+1,k),wall(i+1,k+1)],[tex(i,k),tex(i+1,k),tex(i+1,k+1)]);
      }else if(pointed(i+1)){
        tri([wall(i,k),wall(i+1,k),wall(i,k+1)],[tex(i,k),tex(i+1,k),tex(i,k+1)]);
      }else{
        quad([wall(i,k),wall(i+1,k),wall(i+1,k+1),wall(i,k+1)],
          [tex(i,k),tex(i+1,k),tex(i+1,k+1),tex(i,k+1)]);
      }
    }
  }
  if(mode!=2){
    for(final isTop in [true,false]){
      final radius=isTop?rt:rb;
      if(radius==0)continue;
      final starts=<int>[],axis=isTop?top:bottom,x=isTop ? .25 : .75;
      for(var j=1;j<rings;j++){starts.add(v.length);ring(radius*j/rings,axis);}
      starts.add(wallStart[isTop?0:sides]);
      int cap(int j,int k)=>starts[j-1]+k%n;
      Offset tex(int j,int k){
        final (a,b)=circle[k%n];return Offset(x+.225*a*j/rings,.75-.225*b*j/rings);
      }
      void face(List<int> a,List<Offset> u){
        if(!isTop){a=a.reversed.toList();u=u.reversed.toList();}
        if(a.length==3){tri(a,u);}else{quad(a,u);}
      }
      for(var j=1;j<rings;j++){
        for(var k=0;k<n;k++){
          face([cap(j,k),cap(j+1,k),cap(j+1,k+1),cap(j,k+1)],
            [tex(j,k),tex(j+1,k),tex(j+1,k+1),tex(j,k+1)]);
        }
      }
      if(mode==1){
        final center=v.length;v.add([0,axis,0]);
        for(var k=0;k<n;k++){
          face([cap(1,k),cap(1,k+1),center],[tex(1,k),tex(1,k+1),Offset(x,.75)]);
        }
      }else{
        for(var k=1;k<n-1;k++){
          face([cap(1,0),cap(1,k),cap(1,k+1)],[tex(1,0),tex(1,k),tex(1,k+1)]);
        }
      }
    }
  }
  return _Geometry849(v,f,List.filled(f.length,0),uv);
}

bool _validCone874(List<double> a,List<double> b,double mode){
  bool whole(double v,int lo,int hi)=>v.isFinite&&v>=lo&&v<=hi&&v==v.roundToDouble();
  if(a.length!=3||b.length!=3||!whole(a[0],3,512)||!whole(a[1],1,512)||
    !whole(a[2],1,512)||!whole(mode,0,2)||
    !(b[0]>=0&&b[0]<=4&&b[1]>=0&&b[1]<=4&&(b[0]>0||b[1]>0)&&b[2]>0&&b[2]<=4))return false;
  final [n,sides,rings]=a;
  final tips=(b[0]==0||b[1]==0)?1:0;
  final caps=mode==2?0:2-tips;
  return n*(sides+1)-tips*(n-1)+caps*(n*(rings-1)+(mode==1?1:0))<=MeshDocument.maxVertices&&
    n*(2*sides-tips)+caps*(2*n*(rings-1)+(mode==1?n:n-2))<=MeshDocument.maxFaces;
}

(List<List<double>>,List<int>) _mergeMap875(List<List<double>> points,double distance,List<(int,int)>? edges){
  final links=List.generate(points.length,(i)=>i),count=List.filled(points.length,1);
  final centers=[for(final v in points)[...v]];
  int root(int i){
    while(i!=links[i]){links[i]=links[links[i]];i=links[i];}
    return i;
  }
  final squared=distance*distance;
  bool close(List<double> a,List<double> b){
    final x=a[0]-b[0],y=a[1]-b[1],z=a[2]-b[2];
    return x*x+y*y+z*z<=squared;
  }
  void merge(int a,int b){
    if(a>b){final old=a;a=b;b=old;}
    links[b]=a;
    final total=count[a]+count[b],w=count[b]/total;
    for(var k=0;k<3;k++){centers[a][k]+=(centers[b][k]-centers[a][k])*w;}
    count[a]=total;
  }
  if(edges==null){
    // In All mode, each original representative claims only points within
    // its distance, rather than chaining across arbitrarily long spans.
    for(var i=0;i<points.length;i++){
      if(links[i]!=i)continue;
      for(var j=i+1;j<points.length;j++){
        if(links[j]==j&&close(points[i],points[j]))merge(i,j);
      }
    }
  }else{
    // In Connected mode, a short mesh edge collapses its current centers.
    for(final (i,j) in edges){
      final a=root(i),b=root(j);
      if(a!=b&&close(centers[a],centers[b]))merge(a,b);
    }
  }
  final v=<List<double>>[],index=List.filled(points.length,0);
  for(var i=0;i<points.length;i++){
    if(links[i]==i){index[i]=v.length;v.add(centers[i]);}
    else{index[i]=index[root(i)];}
  }
  return (v,index);
}
_Geometry849 _mergeMesh875(_Geometry849 src,double distance,bool connected){
  final List<(int,int)>? edges;
  if(connected){
    final set=<(int,int)>{};
    for(final face in src.f){for(var j=0;j<3;j++){
      final a=face[j],b=face[(j+1)%3];set.add(a<b?(a,b):(b,a));
    }}
    edges=set.toList()..sort((a,b)=>a.$1!=b.$1?a.$1.compareTo(b.$1):a.$2.compareTo(b.$2));
  }else{edges=null;}
  final (v,map)=_mergeMap875(src.v,distance,edges);
  if(v.length==src.v.length)return src;
  final faces=<List<int>>[],slots=<int>[],uv=src.uv==null?null:<Offset>[],seen=<(int,int,int)>{};
  for(var i=0;i<src.f.length;i++){
    final f=[for(final j in src.f[i])map[j]],s=[...f]..sort();
    if(s[0]==s[1]||s[1]==s[2])continue;
    final n=MeshDocument.normal(v,f);
    if(MeshDocument.dot(n,n)<=1e-12||!seen.add((s[0],s[1],s[2])))continue;
    faces.add(f);slots.add(src.slots[i]);
    uv?.addAll(src.uv!.getRange(i*3,i*3+3));
  }
  if(faces.isEmpty)throw const FormatException('Geometry Nodes: 距離でマージすると面がすべてなくなります。距離を小さくしてください。');
  return _Geometry849(v,faces,slots,uv);
}

// Base face/corner lattice follows Blender BMesh's icosphere atlas ordering
// (bmo_primitive.cc, Blender Authors; GPL-2.0-or-later). AVS evaluates with
// shared radial edge midpoints and preserves independent per-face UV corners.
const _icoFaces876=<List<int>>[
  [0, 1, 2],
  [1, 0, 5],
  [0, 2, 3],
  [0, 3, 4],
  [0, 4, 5],
  [1, 5, 10],
  [2, 1, 6],
  [3, 2, 7],
  [4, 3, 8],
  [5, 4, 9],
  [1, 10, 6],
  [2, 6, 7],
  [3, 7, 8],
  [4, 8, 9],
  [5, 9, 10],
  [6, 10, 11],
  [7, 6, 11],
  [8, 7, 11],
  [9, 8, 11],
  [10, 9, 11],
];
const _icoAtlas876=<List<int>>[
  [2, 0],
  [3, 1],
  [1, 1],
  [3, 1],
  [4, 0],
  [5, 1],
  [10, 0],
  [11, 1],
  [9, 1],
  [8, 0],
  [9, 1],
  [7, 1],
  [6, 0],
  [7, 1],
  [5, 1],
  [3, 1],
  [5, 1],
  [4, 2],
  [1, 1],
  [3, 1],
  [2, 2],
  [9, 1],
  [11, 1],
  [10, 2],
  [7, 1],
  [9, 1],
  [8, 2],
  [5, 1],
  [7, 1],
  [6, 2],
  [3, 1],
  [4, 2],
  [2, 2],
  [1, 1],
  [2, 2],
  [0, 2],
  [9, 1],
  [10, 2],
  [8, 2],
  [7, 1],
  [8, 2],
  [6, 2],
  [5, 1],
  [6, 2],
  [4, 2],
  [2, 2],
  [4, 2],
  [3, 3],
  [0, 2],
  [2, 2],
  [1, 3],
  [8, 2],
  [10, 2],
  [9, 3],
  [6, 2],
  [8, 2],
  [7, 3],
  [4, 2],
  [6, 2],
  [5, 3],
];
_Geometry849 _icoSphere876(double radius,int level){
  final q=1/math.sqrt(5),ring=2*q;
  final v=<List<double>>[[0,-radius,0]];
  for(var layer=0;layer<2;layer++){
    for(var i=0;i<5;i++){
      final theta=(layer==0?-36-72*i:-72*(i+1))*math.pi/180;
      v.add([radius*ring*math.cos(theta),(layer==0?-q:q)*radius,-radius*ring*math.sin(theta)]);
    }
  }
  v.add([0,radius,0]);
  var f=_icoFaces876;
  final uScale=1/11,vScale=math.sqrt(3)/11;
  var uv=[for(final c in _icoAtlas876)Offset(c[0]*uScale,1-c[1]*vScale)];
  for(var i=1;i<level;i++){
    final edges=<(int,int),int>{},next=<List<int>>[],nextUv=<Offset>[];
    int mid(int a,int b)=>edges.putIfAbsent(a<b?(a,b):(b,a),(){
      final p=[for(var k=0;k<3;k++)v[a][k]+v[b][k]];
      final norm=radius/math.sqrt(MeshDocument.dot(p,p));
      v.add(p.map((x)=>norm*x).toList());
      return v.length-1;
    });
    for(var k=0;k<f.length;k++){
      final [a,b,c]=f[k];final ab=mid(a,b),bc=mid(b,c),ca=mid(c,a);
      final x=uv[k*3],y=uv[k*3+1],z=uv[k*3+2],xy=(x+y)*.5,yz=(y+z)*.5,zx=(z+x)*.5;
      next.addAll([[a,ab,ca],[ab,b,bc],[ca,bc,c],[ab,bc,ca]]);
      nextUv.addAll([x,xy,zx,xy,y,yz,zx,yz,z,xy,yz,zx]);
    }
    f=next;uv=nextUv;
  }
  return _Geometry849(v,f,List.filled(f.length,0),uv);
}

// Blender's Join Geometry is a multi-input socket: inputs are appended in their
// displayed order. AVSM carries one component type at a time.
_Component850 _joinGeometry877(List<_Component850> components){
  if(components.every((c)=>c is _Points850)){
    final points=<List<double>>[];
    for(final p in components){
      final v=(p as _Points850).points;
      if(points.length+v.length>512){throw const FormatException('Geometry Nodes: 結合後のポイントは512個までです');}
      points.addAll(v);
    }
    return _Points850(points);
  }
  if(components.any((c)=>c is! _Mesh850)){
    throw const FormatException('Geometry Nodes: 同じ種類のメッシュまたはポイントを結合してください。インスタンスは先に実体化します。');
  }
  final v=<List<double>>[],f=<List<int>>[],slots=<int>[];
  final mesh=components.cast<_Mesh850>();
  final uv=mesh.any((m)=>m.mesh.uv!=null)?<Offset>[]:null;
  for(final part in mesh){
    final b=part.mesh,offset=v.length;
    if(offset+b.v.length>MeshDocument.maxVertices||f.length+b.f.length>MeshDocument.maxFaces){
      throw const FormatException('Geometry Nodes: 結合後のメッシュ上限を超えます');
    }
    v.addAll(b.v);f.addAll(b.f.map((side)=>side.map((i)=>i+offset).toList()));slots.addAll(b.slots);
    uv?.addAll(b.uv??List.filled(3*b.f.length,Offset.zero));
  }
  return _Mesh850(_Geometry849(v,f,slots,uv));
}

// Linear refinement matching Blender's Subdivide Mesh on AVSM triangles.
// Keep intermediate quads intact across levels; triangulate only the result.
_Geometry849 _subdivideMesh878(_Geometry849 src,int level){
  if(level==0)return src;
  if(src.f.length*6*(1<<(2*(level-1)))>MeshDocument.maxFaces){
    throw const FormatException('メッシュ細分化: 面数の上限');
  }
  final v=[...src.v];
  var faces=src.f, slots=src.slots;
  List<List<Offset>>? uv=src.uv==null?null:[for(var i=0;i<src.f.length;i++)src.uv!.sublist(i*3,i*3+3)];
  int add(List<double> p){
    if(v.length>=MeshDocument.maxVertices)throw const FormatException('メッシュ細分化: 頂点数の上限');
    v.add(p);return v.length-1;
  }
  for(var step=0;step<level;step++){
    final edge=<(int,int),int>{}, next=<List<int>>[], nextSlots=<int>[];
    final nextUv=uv==null?null:<List<Offset>>[];
    for(var i=0;i<faces.length;i++){
      final f=faces[i], tex=uv?[i], mids=<int>[];
      final center=add(List.generate(3,(d)=>f.fold<double>(0,(s,j)=>s+v[j][d])/f.length));
      final centerUv=tex==null?null:tex.fold(Offset.zero,(s,p)=>s+p)/f.length.toDouble();
      for(var j=0;j<f.length;j++){
        final a=f[j],b=f[(j+1)%f.length];
        mids.add(edge.putIfAbsent(a<b?(a,b):(b,a),()=>add(List.generate(3,(d)=>(v[a][d]+v[b][d])*.5))));
      }
      for(var j=0;j<f.length;j++){
        final prev=(j+f.length-1)%f.length,following=(j+1)%f.length;
        next.add([f[j],mids[j],center,mids[prev]]);nextSlots.add(slots[i]);
        if(tex!=null)nextUv!.add([tex[j],(tex[j]+tex[following])*.5,centerUv!,(tex[prev]+tex[j])*.5]);
      }
    }
    faces=next;slots=nextSlots;uv=nextUv;
  }
  final triangles=<List<int>>[], material=<int>[], corners=uv==null?null:<Offset>[];
  for(var i=0;i<faces.length;i++){
    final q=faces[i];
    triangles.addAll([[q[0],q[1],q[2]],[q[0],q[2],q[3]]]);
    material.addAll([slots[i],slots[i]]);
    final t=uv?[i];
    if(t!=null)corners!.addAll([t[0],t[1],t[2],t[0],t[2],t[3]]);
  }
  return _Geometry849(v,triangles,material,corners);
}

List<List<double>> _offset879(List<List<double>> source,List<double> offset,{bool checkBounds=true}){
  if(offset.every((v)=>v==0))return source;
  final result=[for(final p in source)List.generate(3,(i)=>p[i]+offset[i])];
  if(checkBounds&&result.expand((p)=>p).any((n)=>!n.isFinite||n.abs()>12)){
    throw const FormatException('位置設定: ポイントの位置が範囲外です');
  }
  return result;
}
