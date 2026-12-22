part of 'mesh_gltf.dart';

typedef _SkinVertex864=(int,int);
typedef _Mat864=List<List<double>>;
typedef _Curve864=(List<int>,List<List<double>>,bool);

/// A bounded single-skinned-mesh glTF importer. Bind orientations are moved
/// into rest-space alignment, not discarded when creating AVS pivot bones.
class _GltfSkinImport864 {
  _GltfSkinImport864(this.root,this.bin,Map scene,this.morphNode){
    nodes=MeshGltf._list(root['nodes']).map(MeshGltf._map).toList();
    if(nodes.isEmpty||nodes.length>160)bad('骨格またはノード数の上限を超えています');
    final seen=<int>{};
    void visit(int i,int? p,int depth){
      if(depth>32||!seen.add(i))bad('骨格シーンの循環・複数の親・深さを確認してください');
      parents[i]=p;
      for(final x in _list(nodes[i]['children'])){visit(MeshGltf._int(x,nodes.length-1),i,depth+1);}
    }
    for(final x in _list(scene['nodes'])){visit(MeshGltf._int(x,nodes.length-1),null,0);}
    final meshIds=seen.where((i)=>nodes[i].containsKey('mesh')).toList();
    if(meshIds.length!=1||nodes[meshIds.single]['skin']!=0)bad('骨格付き単一メッシュのみ対応しています');
    meshIndex=MeshGltf._int(nodes[meshIds.single]['mesh'],MeshGltf._list(root['meshes']).length-1);
    final skin=MeshGltf._one(root['skins']);
    if(skin['extensions']!=null)bad('スキンの拡張は未対応です');
    joints=_list(skin['joints']).map((x)=>MeshGltf._int(x,nodes.length-1)).toList(growable:false);
    if(joints.isEmpty||joints.length>128||joints.toSet().length!=joints.length||!joints.every(seen.contains))bad('ボーン階層が不正です');
    ids={for(var i=0;i<joints.length;i++)joints[i]:i+1};
    final matrices=read(skin['inverseBindMatrices'],'MAT4',16,128,(c,n)=>c==5126&&!n);
    if(matrices.length!=joints.length)bad('逆バインド行列の数が不正です');
    for(var i=0;i<joints.length;i++){
      final row=matrices[i];
      if(row[3].abs()>1e-6||row[7].abs()>1e-6||row[11].abs()>1e-6||(row[15]-1).abs()>1e-6)bad('逆バインド行列がアフィン変換ではありません');
      final ib=List.generate(4,(x)=>row.sublist(x*4,x*4+3));
      final basis=_inverse(ib);
      _decomp(basis);
      bind[joints[i]]=basis;
      for(int? n=joints[i];n!=null;n=parents[n]){ancestors.add(n);}
      int? p=parents[joints[i]];
      while(p!=null&&!ids.containsKey(p)){p=parents[p];}
      boneParent[joints[i]]=p;
    }
    for(final node in ancestors){staticTrs[node]=_nodeTrs(nodes[node]);}
    final animations=_list(root['animations']);
    if(animations.length>1)bad('複数のアクションはBlender側で1本ずつ書き出してください');
    if(animations.isNotEmpty)_animation(MeshGltf._map(animations.single));
  }
  final Map root;
  final int? morphNode;
  final ByteData bin;
  late final List<Map> nodes;
  late final int meshIndex;
  late final List<int> joints;
  late final Map<int,int> ids;
  final parents=<int,int?>{},boneParent=<int,int?>{};
  final ancestors=<int>{};
  final bind=<int,_Mat864>{};
  final staticTrs=<int,Map<String,List<double>>>{};
  final tracks=<(int,String),_Curve864>{};
  final rows=<List<List<num>>>[];
  String name='Imported Action';

  Never bad(String msg)=>MeshGltf._fail('骨格読み込み: $msg');
  static List _list(Object? v)=>v==null?const []:MeshGltf._list(v);
  static List<double> _add(List<double>a,List<double>b)=>List.generate(3,(k)=>a[k]+b[k]);
  static List<double> _sub(List<double>a,List<double>b)=>List.generate(3,(k)=>a[k]-b[k]);
  static List<double> _mul(List<double>a,double n)=>a.map((x)=>x*n).toList();
  static double _dot(List<double>a,List<double>b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2];
  static List<double> _cross(List<double>a,List<double>b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]];
  static List<double> _lin(_Mat864 m,List<double> p)=>List.generate(3,(k)=>m[0][k]*p[0]+m[1][k]*p[1]+m[2][k]*p[2]);
  static _Mat864 _compose(_Mat864 a,_Mat864 b)=>[for(final c in b.take(3))_lin(a,c),_add(_lin(a,b[3]),a[3])];
  _Mat864 _inverse(_Mat864 m){
    final rows=[_cross(m[1],m[2]),_cross(m[2],m[0]),_cross(m[0],m[1])],d=_dot(m[0],rows[0]);
    if(!d.isFinite||d.abs()<1e-12)bad('ボーン変換が特異です');
    final out=List<List<double>>.generate(3,(i)=>List.generate(3,(j)=>rows[j][i]/d));
    return [...out,_mul(_lin(out,m[3]),-1)];
  }
  (List<double>,List<double>) _decomp(_Mat864 m,[List<double>? prev]){
    final s=m.take(3).map((v)=>math.sqrt(_dot(v,v))).toList();
    if(s.any((v)=>!v.isFinite||v<.25-1e-6||v>2+1e-6))bad('ボーンの拡縮がAVSの対応範囲0.25～2を超えています');
    final c=List.generate(3,(i)=>_mul(m[i],1/s[i]));
    if(_dot(c[0],_cross(c[1],c[2]))<.99999||_dot(c[0],c[1]).abs()>1e-5||
      _dot(c[0],c[2]).abs()>1e-5||_dot(c[1],c[2]).abs()>1e-5)bad('鏡映やせん断を含むボーン変換は未対応です');
    final x=math.asin((-c[2][1]).clamp(-1.0,1.0));
    final g=math.cos(x).abs()<1e-7;
    final y=math.atan2(g?-c[0][2]:c[2][0],g?c[0][0]:c[2][2]);
    final z=g?0.0:math.atan2(c[0][1],c[1][1]);
    List<double> deg(List<double> a)=>a.map((v)=>v*180/math.pi).toList();
    var a=deg([x,y,z]);
    if(prev!=null){
      List<double> fit(List<double> v)=>List.generate(3,(i){
        final n=v[i]+((prev[i]-v[i])/360).round()*360;
        return n>360?n-360:n< -360?n+360:n;
      });
      final alt=fit(deg([math.pi-x,y+math.pi,z+math.pi]));a=fit(a);
      double dist(List<double> e)=>List.generate(3,(i)=>(e[i]-prev[i])*(e[i]-prev[i])).reduce((a,b)=>a+b);
      if(dist(alt)<dist(a))a=alt;
    }
    return (a,s.map((v)=>(v-1).abs()<1e-7?1.0:v.clamp(.25,2).toDouble()).toList());
  }
  List<double> _unitQuat(List<double> q){
    final l=math.sqrt(q.fold<double>(0,(s,x)=>s+x*x));
    if(!l.isFinite||(l-1).abs()>.001)bad('回転クォータニオンが正規化されていません');
    return _mul(q,1/l);
  }
  Map<String,List<double>> _nodeTrs(Map n){
    if(n.containsKey('matrix')||n.containsKey('weights')||n.containsKey('extensions'))bad('骨格の行列ノード・モーフ・拡張は未対応です');
    return {'translation':MeshGltf._vec(n['translation'],[0,0,0]),
      'rotation':_unitQuat(MeshGltf._vec(n['rotation'],[0,0,0,1])),
      'scale':MeshGltf._vec(n['scale'],[1,1,1])};
  }
  _Mat864 _matrix(List<double> t,List<double> q,List<double>s){
    final u=q.take(3).toList();
    return [...List.generate(3,(i){final v=List.generate(3,(k)=>k==i?s[i]:0.0),a=_cross(u,v);
      return _add(v,_mul(_add(_mul(a,q[3]),_cross(u,a)),2));}),t];
  }
  /// Read typed glTF data within both the declared view and the buffer.
  List<List<double>> read(Object? id,String type,int width,int max,bool Function(int,bool) allowed){
    final a=MeshGltf._at(root['accessors'],id),v=MeshGltf._at(root['bufferViews'],a['bufferView']);
    if(a['type']!=type||a.containsKey('sparse')||a.containsKey('extensions')||v.containsKey('extensions')||v['buffer']!=0)bad('非対応のボーンアクセサーです');
    final c=MeshGltf._int(a['componentType'],65535),n=a['normalized']==true;
    if(!allowed(c,n))bad('ボーンアクセサーの要素型が不正です');
    final size=c==5121?1:c==5123?2:4,len=bin.lengthInBytes;
    final off=MeshGltf._int(v['byteOffset']??0,len),view=MeshGltf._int(v['byteLength'],len),rel=MeshGltf._int(a['byteOffset']??0,view);
    final count=MeshGltf._int(a['count'],max),stride=MeshGltf._int(v['byteStride']??size*width,252);
    if(count==0||off+view>len||(off+rel)%size!=0||stride%size!=0||stride<size*width||rel+stride*(count-1)+size*width>view)bad('ボーンデータがバッファー範囲外です');
    double value(int k)=>switch(c){5121=>bin.getUint8(k)/(n?255:1),5123=>bin.getUint16(k,Endian.little)/(n?65535:1),_=>bin.getFloat32(k,Endian.little)};
    final out=List.generate(count,(i)=>List.generate(width,(j)=>value(off+rel+i*stride+j*size)));
    if(out.any((v)=>v.any((k)=>!k.isFinite||k.abs()>1e12)))bad('ボーンデータの数値範囲が不正です');
    return out;
  }
  List<List<List<num>>> weights(Map attrs,int count){
    final j=read(attrs['JOINTS_0'],'VEC4',4,MeshDocument.maxVertices,(c,n)=>!n&&(c==5121||c==5123));
    final w=read(attrs['WEIGHTS_0'],'VEC4',4,MeshDocument.maxVertices,(c,n)=>c==5126&&!n||(c==5121||c==5123)&&n);
    if(w.length!=count||j.length!=count)bad('メッシュとウェイトの頂点数が一致しません');
    return List.generate(count,(i){
      final sums=<int,double>{};
      for(var k=0;k<4;k++){
        final v=w[i][k],bone=j[i][k].toInt();
        if(v<0||v>1||bone<0||bone>=joints.length)bad('頂点のウェイトまたはボーン番号が不正です');
        if(v>0)sums[bone+1]=(sums[bone+1]??0)+v;
      }
      if(sums.isEmpty)bad('ウェイトが割り当てられていない頂点があります');
      final sum=sums.values.reduce((a,b)=>a+b);
      if((sum-1).abs()>.025)bad('ウェイトの合計が1ではありません');
      return [for(final e in sums.entries)[e.key,e.value/sum]];
    });
  }
  void _animation(Map animation){
    final raw=animation['name'];
    if(raw is String&&raw.trim().isNotEmpty)name=String.fromCharCodes(raw.trim().runes.take(80));
    final list=_list(animation['channels']);
    if(list.isEmpty||list.length>384)bad('アニメーションのチャンネル数が範囲外です');
    for(final entry in list){
      final c=MeshGltf._map(entry),t=MeshGltf._map(c['target']);
      final id=MeshGltf._int(t['node'],nodes.length-1),field=t['path'];
      if(id==morphNode&&field=='weights')continue;
      if(!ancestors.contains(id)||field is! String||!const ['translation','rotation','scale'].contains(field)||tracks.containsKey((id,field)))bad('モーフ・重複・骨格外のチャンネルは未対応です');
      final s=MeshGltf._at(animation['samplers'],c['sampler']);
      final mode=s['interpolation']??'LINEAR';
      if(mode!='LINEAR'&&mode!='STEP')bad('補間はLINEARまたはSTEPのみ対応しています。Blenderでサンプリング書き出ししてください');
      final times=read(s['input'],'SCALAR',1,256,(c,n)=>c==5126&&!n).map((t)=>(t.single*1000000).round()).toList();
      final widths=field=='rotation'?4:3;
      var v=read(s['output'],'VEC$widths',widths,256,(c,n)=>c==5126&&!n);
      if(times.length!=v.length||times.first<0||times.last>86400000000)bad('アニメーション時間が不正です');
      for(var i=1;i<times.length;i++){if(times[i]<=times[i-1])bad('キー時刻は昇順・重複なしが必要です');}
      if(field=='rotation')v=v.map(_unitQuat).toList();
      tracks[(id,field)]=(times,v,mode=='STEP');
    }
  }
  List<double> _sample(_Curve864 c,int us,String field){
    final (times,values,step)=c;
    if(us<=times.first)return values.first;
    if(us>=times.last)return values.last;
    var lo=0,hi=times.length-1;
    while(hi-lo>1){final m=(hi+lo)~/2;if(times[m]<=us){lo=m;}else{hi=m;}}
    final a=values[lo],b=values[hi],f=(us-times[lo])/(times[hi]-times[lo]);
    if(step)return a;
    if(field!='rotation')return List.generate(a.length,(i)=>a[i]+(b[i]-a[i])*f);
    var dot=List.generate(4,(i)=>a[i]*b[i]).reduce((x,y)=>x+y);
    final sign=dot<0?-1.0:1.0;dot=dot.abs().clamp(0.0,1.0).toDouble();
    final angle=math.acos(dot);
    if(angle<.0001){
      final q=List.generate(4,(i)=>a[i]*(1-f)+b[i]*f*sign);
      return _mul(q,1/math.sqrt(q.fold<double>(0,(x,y)=>x+y*y)));
    }
    return List.generate(4,(i)=>(a[i]*math.sin((1-f)*angle)+b[i]*math.sin(f*angle)*sign)/math.sin(angle));
  }
  Map<String,dynamic> document(List<double> center,double radius,[void Function(Map<String,int>)? onBoneChannels868]){
    if(onBoneChannels868!=null){
      final masks=<String,int>{};
      for(final j in joints){
        var mask=0;
        // Non-joint intermediates can move a local pivot as well as its axes.
        for(int? node=j;node!=null&&node!=boneParent[j];node=parents[node]){
          for(final field in const ['rotation','translation','scale']){
            if(tracks.containsKey((node,field)))mask|=node!=j?7:switch(field){'rotation'=>1,'translation'=>2,_=>4};
          }
        }
        if(mask!=0)masks[ids[j].toString()]=mask;
      }
      onBoneChannels868(masks);
    }
    final bones=<Map<String,dynamic>>[],rest=<int,List<double>>{};
    for(final j in joints){
      final p=boneParent[j];
      final v=_mul(_sub(bind[j]![3],p==null?center:bind[p]![3]),1/radius);
      rest[j]=v;
      final raw=nodes[j]['name'],bone=raw is String?raw.trim():'';
      bones.add({'id':ids[j],'parent':ids[p],
        'name':bone.isEmpty?'Bone ${ids[j]}':String.fromCharCodes(bone.runes.take(80)),'local':v});
    }
    final times=<int>{0};
    if(tracks.isNotEmpty){
      for(final (keys,_,step) in tracks.values){
        times.addAll(keys);
        if(step){for(final t in keys.skip(1)){if(t>0)times.add(t-1);}}
      }
      final last=times.reduce(math.max);
      if(last>86400000000||last<=0)bad('有効なアニメーション区間がありません');
      final regular=math.min(240,(last*30/1000000).ceil());
      for(var i=1;i<regular;i++){times.add((i*last/regular).round());}
      // If dense authored samples already cover the range, keep them rather
      // than duplicating almost the same timestamps with a uniform lattice.
      if(times.length>256){
        times.clear();times.add(0);
        for(final (keys,_,step) in tracks.values){
          times.addAll(keys);
          if(step){for(final t in keys.skip(1)){if(t>0)times.add(t-1);}}
        }
      }
      if(times.length>256||times.length*joints.length>8192)bad('キー数上限です。アクションを短い区間に分けてください');
    }
    final sorted=times.toList()..sort(),history=<int,List<double>>{};
    final frames=<int,List<Map<String,dynamic>>>{for(final j in joints)j:[]};
    for(final time in sorted){
      final world=<int,_Mat864>{};
      _Mat864 eval(int i){
        if(world.containsKey(i))return world[i]!;
        List<double> v(String path){final c=tracks[(i,path)];return c==null?staticTrs[i]![path]!:_sample(c,time,path);}
        final local=_matrix(v('translation'),v('rotation'),v('scale')),p=parents[i];
        return world[i]=p==null?local:_compose(eval(p),local);
      }
      final converted=<int,_Mat864>{};
      for(final j in joints){
        final w=eval(j),inv=_inverse(bind[j]!);
        // Use only the inverse bind linear part: AVS already stores
        // the inverse bind translation through its own rest pivots.
        converted[j]=_compose(w,[...inv.take(3),const [0.0,0.0,0.0]]);
      }
      for(final j in joints){
        final p=boneParent[j],m=p==null?converted[j]!:_compose(_inverse(converted[p]!),converted[j]!);
        final (rotation,scale)=_decomp(m,history[j]);history[j]=rotation;
        final t=_sub(_mul(p==null?_sub(m[3],center):m[3],1/radius),rest[j]!);
        if(t.any((x)=>!x.isFinite||x.abs()>2))bad('ボーン移動量がAVSの範囲を超えています');
        frames[j]!.add({'us':time,'rotation':rotation,'ease':'linear','trs858':{'location':t,'scale':scale}});
      }
    }
    return {'armature':bones,'skin':{'weights':rows,
      'pose':[for(final j in joints)[ids[j],...frames[j]!.first['rotation'] as List]],
      'trs858':[for(final j in joints)[ids[j],frames[j]!.first['trs858']]],
      if(tracks.isNotEmpty)...{'animation857':[for(final j in joints){'joint':ids[j],'keys':frames[j]}],
        'strip859':{'name':name,'start_us':0,'end_us':sorted.last,'offset_us':0,'repeat':1,'speed':100,'reverse':false}}}};
  }
}
