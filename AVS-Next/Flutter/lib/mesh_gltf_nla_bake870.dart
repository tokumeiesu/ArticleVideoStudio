part of 'mesh_gltf.dart';

/// Read-only view of the imported NLA evaluation contract used by the native
/// preview. Retain the base pose and apply only the channels authored in each
/// strip, in the same order and on the same asset clock.
class MeshNlaBake870 {
  MeshNlaBake870(this.doc,Object? source):strips=List.unmodifiable(
    (source is Map?[source]:source is List?source:const []).map((s)=>_BakeStrip870.parse(s,doc.armature))
  ){
    if(strips.length>8)MeshGltf._fail('NLA ストリップ数が範囲外です');
  }
  final MeshDocument doc;
  final List<_BakeStrip870> strips;
  bool get available=>strips.any((s)=>s.weight>0&&(s.bones.isNotEmpty||s.shapes.isNotEmpty));
  int get endUs=>strips.fold(0,(n,s)=>math.max(n,s.end));
  Iterable<int> get boneIds=>strips.where((s)=>s.weight>0).expand((s)=>s.bones.keys);
  bool hasShape(String name)=>strips.any((s)=>s.weight>0&&s.shapes.containsKey(name));
  (Map<int,List<double>>,Map<int,BoneTrs858>) pose(int us){
    final (angles,values)=doc.skin!.samplePose863(us);
    List<double> mix(List<double> a,List<double> b,double f)=>List.generate(3,(i)=>a[i]+(b[i]-a[i])*f);
    for(final s in strips){
      final weight=s.influence(us);
      if(weight<=0)continue;
      for(final row in s.bones.entries){
        final id=row.key,mask=s.masks[id]!,keys=row.value;
        final (a,b,f)=_slice870(keys,us-s.offset+s.from,(k)=>k.us,(k)=>k.ease);
        if(mask&1!=0)angles[id]=mix(angles[id]??MeshSkin.zero,mix(a.rotation,b.rotation,f),weight);
        if(mask&6!=0){
          final base=values[id]??const BoneTrs858(),sample=base.mix(a.trs.mix(b.trs,f),weight);
          values[id]=BoneTrs858(mask&2!=0?sample.location:base.location,mask&4!=0?sample.scale:base.scale);
        }
      }
    }
    return (angles,values);
  }
  double shape(MeshShapeKey852 key,int us){
    var value=key.valueAt853(us);
    for(final s in strips){
      final weight=s.influence(us),keys=s.shapes[key.name];
      if(weight<=0||keys==null)continue;
      final (a,b,f)=_slice870(keys,us-s.offset+s.from,(k)=>k.us,(k)=>k.ease);
      value+=(a.value+(b.value-a.value)*f-value)*weight;
    }
    return value;
  }
  void knots(void Function(int,{bool edge}) at){
    for(final s in strips.where((s)=>s.weight>0)){
      at(s.offset,edge:true);at(s.end,edge:true);
      at(s.offset+s.fadeIn);at(s.end-s.fadeOut);
      // If short fades overlap, preserve the exact intersection of the ramps.
      if(s.fadeIn+s.fadeOut>s.end-s.offset){
        at(s.offset+((s.end-s.offset)*s.fadeIn/(s.fadeIn+s.fadeOut)).round());
      }
      void track<T>(List<T> keys,int Function(T) time,ShapeEase853 Function(T) ease){
        for(var i=0;i<keys.length;i++){
          final us=time(keys[i]);
          if(us>=s.from&&us<=s.to)at(s.offset+us-s.from,edge:i>0&&ease(keys[i-1])==ShapeEase853.constant);
        }
      }
      for(final x in s.bones.values){track(x,(k)=>k.us,(k)=>k.ease);}
      for(final x in s.shapes.values){track(x,(k)=>k.us,(k)=>k.ease);}
    }
  }
}
(T,T,double) _slice870<T>(List<T> keys,int time,int Function(T) us,ShapeEase853 Function(T) ease){
  if(time<=us(keys.first))return (keys.first,keys.first,0.0);
  if(time>=us(keys.last))return (keys.last,keys.last,0.0);
  var a=0,b=keys.length-1;
  while(b-a>1){final c=(a+b)~/2;if(us(keys[c])<=time){a=c;}else{b=c;}}
  final left=keys[a],right=keys[b],x=(time-us(left))/(us(right)-us(left));
  return (left,right,switch(ease(left)){ShapeEase853.constant=>0.0,ShapeEase853.linear=>x,ShapeEase853.smooth=>x*x*(3-2*x)});
}
class _BakeStrip870{
  const _BakeStrip870(this.from,this.to,this.offset,this.weight,this.fadeIn,this.fadeOut,this.bones,this.masks,this.shapes);
  final int from,to,offset,weight,fadeIn,fadeOut;
  final Map<int,List<BoneFrame857>> bones;
  final Map<int,int> masks;
  final Map<String,List<ShapeFrame853>> shapes;
  int get end=>offset+to-from;
  double influence(int us){
    if(weight<=0||us<offset||us>=end)return 0;
    final a=fadeIn==0?1.0:math.min(1.0,(us-offset)/fadeIn);
    final b=fadeOut==0?1.0:math.min(1.0,(end-us)/fadeOut);
    return math.min(a,b)*weight/100;
  }
  static _BakeStrip870 parse(Object? input,MeshArmature? rig){
    final m=MeshGltf._map(input);
    final a=MeshGltf._int(m['start_us'],86400000000),b=MeshGltf._int(m['end_us'],86400000000),
      o=MeshGltf._int(m['offset_us'],86400000000),w=MeshGltf._int(m['weight'],100);
    if(b<=a||o+b-a>86400000000)MeshGltf._fail('NLA 範囲が無効です');
    final tracks=MeshGltf._list(m['bones']),masks=<int,int>{},shapes=<String,List<ShapeFrame853>>{};
    for(final raw in tracks){
      final t=MeshGltf._map(raw),id=MeshGltf._int(t['joint'],2147483647),mask=MeshGltf._int(t['mask'],7);
      if(rig==null||mask==0||masks.containsKey(id))MeshGltf._fail('NLA ボーン設定が無効です');
      masks[id]=mask;
    }
    for(final raw in MeshGltf._list(m['shapes'])){
      final t=MeshGltf._map(raw),name=t['name'];
      if(name is! String||shapes.containsKey(name))MeshGltf._fail('NLA 表情設定が無効です');
      final keys=ShapeFrame853.parseAll(t['keys']);
      if(keys.isEmpty)MeshGltf._fail('NLA 表情キーがありません');
      shapes[name]=keys;
    }
    return _BakeStrip870(a,b,o,w,MeshGltf._int(m['fade_in_us']??0,b-a),MeshGltf._int(m['fade_out_us']??0,b-a),
      rig==null?const {}:parseBoneTracks857([for(final t in tracks){'joint':t['joint'],'keys':t['keys']}],rig),masks,shapes);
  }
}
