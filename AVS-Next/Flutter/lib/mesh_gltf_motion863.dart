part of 'mesh_gltf.dart';

typedef _FloatAccessor863 = int Function(Uint8List,int,String,{List<double>? min,List<double>? max});

/// Bakes the AVS asset clock as one portable glTF animation. No scene timing
/// or model modification is performed.
class MeshMotionGltf863 {
  const MeshMotionGltf863(this.startUs,this.endUs,this.fps,{this.name='AVS Motion'});
  final int startUs,endUs,fps;
  final String name;
  static const rates=[24,30,60];
  static const maxSeconds=300,maxSamples=18001,maxJointSamples=300000;
  static bool available(MeshDocument doc)=>doc.skin?.layers860.isNotEmpty==true||
    doc.skin?.animation857.isNotEmpty==true||doc.shapeKeys852.any((k)=>!k.muted&&k.animation.isNotEmpty);
  static int documentEnd(MeshDocument doc){
    final skin=doc.skin;
    final bone=skin==null?0:sourceEnd(skin);
    final shape=doc.shapeKeys852.where((k)=>!k.muted&&k.animation.isNotEmpty)
      .fold(0,(n,k)=>math.max(n,k.animation.last.us));
    final end=math.max(bone,shape);
    return end>0?end:1000000;
  }
  static int sourceEnd(MeshSkin skin) {
    if(skin.layers860.isNotEmpty)return skin.layers860.map((l)=>l.strip.offsetUs+l.strip.durationUs).reduce(math.max);
    final s=skin.strip859;
    if(s!=null)return s.offsetUs+s.durationUs;
    return skin.animation857.values.expand((k)=>k).fold(0,(n,k)=>math.max(n,k.us));
  }
  List<int> _times(MeshDocument doc,[MeshNlaBake870? nla870]) {
    final skin=doc.skin;
    if(startUs<0||endUs<=startUs||endUs>86400000000||
      endUs-startUs>maxSeconds*1000000||!rates.contains(fps)||
      name.trim().isEmpty||name.runes.length>120)MeshGltf._fail('モーション範囲・名前・サンプリング設定が無効です');
    final span=endUs-startUs;
    final times=<int>{startUs,endUs};
    for(var f=1;f*1000000<span*fps;f++){times.add(startUs+(f*1000000/fps).round());}
    void at(int t,{bool edge=false}){
      if(t>=startUs&&t<=endUs)times.add(t);
      if(!edge)return;
      final epsilon=((t-startUs).abs()/4000000).ceil()+2;
      if(t-epsilon>=startUs&&t-epsilon<=endUs)times.add(t-epsilon);
      if(t+epsilon>=startUs&&t+epsilon<=endUs)times.add(t+epsilon);
    }
    void strip(BoneStrip859 s,Map<int,List<BoneFrame857>> tracks,{int fadeIn=0,int fadeOut=0}){
      at(s.offsetUs,edge:true);
      at(s.offsetUs+s.durationUs,edge:true);
      at(s.offsetUs+fadeIn);
      at(s.offsetUs+s.durationUs-fadeOut);
      // Add exact key and repeat knots in addition to uniform visual samples.
      final keys=<int>{};
      final steps=<int>{};
      for(final channel in tracks.values){
        for(var i=0;i<channel.length;i++){
          final k=channel[i];
          if(k.us<s.startUs||k.us>s.endUs)continue;
          keys.add(k.us);
          if(i>0&&channel[i-1].ease==ShapeEase853.constant)steps.add(k.us);
        }
      }
      for(var cycle=0;cycle<s.repeat;cycle++){
        if(cycle>0)at(s.offsetUs+(cycle*s.span*100+s.speed-1)~/s.speed,edge:true);
        for(final k in keys){
          final dt=cycle*s.span+(s.reverse?s.endUs-k:k-s.startUs);
          at(s.offsetUs+(dt*100+s.speed-1)~/s.speed,edge:steps.contains(k));
        }
        if(times.length>maxSamples)MeshGltf._fail('サンプル数上限です。範囲を短くしてください');
      }
    }
    for(final shape in doc.shapeKeys852.where((k)=>!k.muted)){
      for(var i=0;i<shape.animation.length;i++){
        at(shape.animation[i].us,edge:i>0&&shape.animation[i-1].ease==ShapeEase853.constant);
      }
    }
    if(skin==null){
      // Morph-only files share the same clock and sample policy.
    }else if(skin.layers860.isNotEmpty){
      for(final l in skin.layers860){if(!l.muted&&l.influence>0)strip(l.strip,l.tracks,fadeIn:l.fadeInUs,fadeOut:l.fadeOutUs);}
    }else if(skin.strip859!=null){
      strip(skin.strip859!,skin.animation857);
    }else{
      for(final track in skin.animation857.values){
        for(var i=0;i<track.length;i++){at(track[i].us,edge:i>0&&track[i-1].ease==ShapeEase853.constant);}
      }
    }
    if(times.length>maxSamples)MeshGltf._fail('サンプル数上限です。範囲またはレートを下げてください');
    nla870?.knots(at);
    if(times.length>maxSamples)MeshGltf._fail('NLAのサンプル上限を超えました');
    final sorted=times.toList()..sort();
    final distinct=<int>[];
    final tmp=ByteData(4);
    var prev=-1.0;
    for(final us in sorted){
      tmp.setFloat32(0,(us-startUs)/1000000,Endian.little);
      final t=tmp.getFloat32(0,Endian.little);
      if(t>prev){distinct.add(us);prev=t;}
      else if(us==endUs){distinct[distinct.length-1]=us;}
    }
    return distinct;
  }
  Map<String,dynamic> _build(MeshDocument doc,int Function(int) nodeId,_FloatAccessor863 add,{MeshNlaBake870? nla870,bool complete871=false}){
    final skin=doc.skin,rig=doc.armature;
    final shapes=doc.shapeKeys852,morph=(complete871&&shapes.isNotEmpty)||shapes.any((k)=>!k.muted&&(k.animation.isNotEmpty||nla870?.hasShape(k.name)==true));
    final times=_times(doc,nla870);
    final ids=skin==null?<int>{}:skin.layers860.isNotEmpty?skin.layers860.where((l)=>!l.muted&&l.influence>0).expand((l)=>l.tracks.keys).toSet():
      skin.animation857.keys.toSet();
    ids.addAll(nla870?.boneIds??const <int>[]);
    if(complete871&&skin!=null)ids.addAll(rig!.joints.map((j)=>j.id));
    if(times.length<2||ids.isEmpty&&!morph||times.length*(ids.length+(morph?shapes.length:0))>maxJointSamples)MeshGltf._fail('有効なアニメーションと時間範囲を確認してください。長い場合は範囲を分けてください');
    final time=ByteData(times.length*4);
    for(var i=0;i<times.length;i++){time.setFloat32(i*4,(times[i]-startUs)/1000000,Endian.little);}
    final timeIndex=add(time.buffer.asUint8List(),times.length,'SCALAR',
      min:[0.0],max:[time.getFloat32((times.length-1)*4,Endian.little)]);
    final evaluated=skin==null?null:times.map((us)=>nla870?.pose(us)??skin.samplePose863(us)).toList();
    final samplers=<Map<String,dynamic>>[],channels=<Map<String,dynamic>>[];
    for(final j in (rig?.joints??const <MeshJoint>[]).where((j)=>ids.contains(j.id))){
      final translation=ByteData(times.length*12),rotation=ByteData(times.length*16),scale=ByteData(times.length*12);
      List<double>? prior;
      for(var i=0;i<times.length;i++){
        final (pose,trs)=evaluated![i];final v=trs[j.id]??const BoneTrs858();
        var q=MeshGltf._quaternion(pose[j.id]??MeshSkin.zero,[1,0,2]);
        final p=prior;
        if(p!=null&&List.generate(4,(k)=>p[k]*q[k]).reduce((a,b)=>a+b)<0){q=q.map((x)=>-x).toList();}
        prior=q;
        for(var k=0;k<3;k++){
          translation.setFloat32(i*12+k*4,j.local[k]+v.location[k],Endian.little);
          scale.setFloat32(i*12+k*4,v.scale[k],Endian.little);
        }
        for(var k=0;k<4;k++){rotation.setFloat32(i*16+k*4,q[k],Endian.little);}
      }
      void output(String path,ByteData bytes,String type){
        final result=add(bytes.buffer.asUint8List(),times.length,type);
        channels.add({'sampler':samplers.length,'target':{'node':nodeId(j.id),'path':path}});
        samplers.add({'input':timeIndex,'output':result,'interpolation':'LINEAR'});
      }
      output('translation',translation,'VEC3');
      output('rotation',rotation,'VEC4');
      output('scale',scale,'VEC3');
    }
    if(morph){
      final count=times.length*shapes.length,weights=ByteData(count*4);
      for(var i=0;i<times.length;i++){
        for(var j=0;j<shapes.length;j++){
          final k=shapes[j];
          weights.setFloat32((i*shapes.length+j)*4,k.muted?0.0:nla870?.shape(k,times[i])??k.valueAt853(times[i]),Endian.little);
        }
      }
      final result=add(weights.buffer.asUint8List(),count,'SCALAR');
      channels.add({'sampler':samplers.length,'target':{'node':0,'path':'weights'}});
      samplers.add({'input':timeIndex,'output':result,'interpolation':'LINEAR'});
    }
    return {'name':name.trim(),'samplers':samplers,'channels':channels};
  }
}
