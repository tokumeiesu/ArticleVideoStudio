part of 'mesh_editor.dart';

class BoneFrame857 {
  BoneFrame857(this.us,List<double> rotation,this.ease,{this.trs=const BoneTrs858()}):rotation=List.unmodifiable(rotation);
  final int us;
  final List<double> rotation;
  final ShapeEase853 ease;
  final BoneTrs858 trs;
  Json toJson()=>{'us':us,'rotation':rotation,'ease':ease.name,if(!trs.identity)'trs858':trs.toJson()};
}
class BoneTrs858 {
  const BoneTrs858([this.location=MeshSkin.zero,this.scale=unit]);
  static const unit=<double>[1,1,1];
  final List<double> location,scale;
  bool get identity=>location.every((x)=>x==0)&&scale.every((x)=>x==1);
  Json toJson()=>{'location':location,'scale':scale};
  static BoneTrs858 parse(Object? raw){
    const bad=FormatException('ボーンの位置・拡縮が不正です');
    if(raw is! Map||raw.length!=2)throw bad;
    List<double> vector(Object? v,double min,double max){
      if(v is! List||v.length!=3||v.any((x)=>x is! num||!x.isFinite||x<min||x>max))throw bad;
      return List<double>.unmodifiable(v.cast<num>().map((x)=>x.toDouble()));
    }
    return BoneTrs858(vector(raw['location'],-2,2),vector(raw['scale'],.25,2));
  }
  BoneTrs858 mix(BoneTrs858 b,double f){
    List<double> v(List<double> a,List<double> b)=>List.generate(3,(i)=>a[i]+(b[i]-a[i])*f);
    return BoneTrs858(v(location,b.location),v(scale,b.scale));
  }
}
Map<int,BoneTrs858> parseStaticTrs858(Object? raw,MeshArmature rig){
  if(raw is! List||raw.length>rig.joints.length)throw const FormatException('ボーン姿勢が不正です');
  final out=<int,BoneTrs858>{};
  for(final item in raw){
    if(item is! List||item.length!=2||item[0] is! int||!rig.byId.containsKey(item[0])||out.containsKey(item[0]))throw const FormatException('ボーン姿勢IDが不正です');
    out[item[0] as int]=BoneTrs858.parse(item[1]);
  }
  return out;
}
Map<int,List<BoneFrame857>> parseBoneTracks857(Object? raw,MeshArmature rig){
  const bad=FormatException('骨格回転キーの形式が不正です');
  if(raw is! List||raw.length>rig.joints.length)throw bad;
  final out=<int,List<BoneFrame857>>{};
  for(final row in raw){
    if(row is! Map||row.length!=2)throw bad;
    final id=row['joint'],keys=row['keys'];
    if(id is! int||!rig.byId.containsKey(id)||out.containsKey(id)||keys is! List||keys.isEmpty||keys.length>256)throw bad;
    final frames=<BoneFrame857>[];
    for(final key in keys){
      if(key is! Map||(key.length!=3&&(key.length!=4||!key.containsKey('trs858'))))throw bad;
      final us=key['us'],r=key['rotation'],e=key['ease'];
      if(us is! int||us<0||us>86400000000||(frames.isNotEmpty&&us<=frames.last.us)||
        r is! List||r.length!=3||r.any((v)=>v is! num||!v.isFinite||v.abs()>360)||
        !ShapeEase853.values.any((v)=>v.name==e))throw bad;
      frames.add(BoneFrame857(us,r.cast<num>().map((x)=>x.toDouble()).toList(),ShapeEase853.values.byName(e as String),trs:key.containsKey('trs858')?BoneTrs858.parse(key['trs858']):const BoneTrs858()));
    }
    out[id]=frames;
  }
  return out;
}
extension BoneAnimation857 on MeshSkin {
  MeshSkin at857(int? us){
    if(us==null||(animation857.isEmpty&&layers860.isEmpty))return this;
    final (p,extra)=samplePose863(us);
    return MeshSkin._(rows,p,const {},extra);
  }
  /// Same evaluation as preview; exporting a pose does not copy vertex weights.
  (Map<int,List<double>>,Map<int,BoneTrs858>) samplePose863(int us){
    final p={...pose},extra={...trs858};
    List<double> mix(List<double> a,List<double> b,double f)=>List.generate(3,(n)=>a[n]+(b[n]-a[n])*f);
    void apply(Map<int,List<BoneFrame857>> tracks,int time,double weight){
      if(weight<=0)return;
      for(final e in tracks.entries){
        final k=e.value,i=k.indexWhere((f)=>f.us>time);
        late List<double> rotation;late BoneTrs858 trs;
        if(i==0){rotation=k.first.rotation;trs=k.first.trs;}
        else if(i<0){rotation=k.last.rotation;trs=k.last.trs;}
        else{
          final a=k[i-1],b=k[i],t=(time-a.us)/(b.us-a.us);
          final f=switch(a.ease){ShapeEase853.constant=>0.0,ShapeEase853.linear=>t,ShapeEase853.smooth=>t*t*(3-2*t)};
          rotation=mix(a.rotation,b.rotation,f);trs=a.trs.mix(b.trs,f);
        }
        p[e.key]=weight==1?rotation:mix(p[e.key]??MeshSkin.zero,rotation,weight);
        extra[e.key]=weight==1?trs:(extra[e.key]??const BoneTrs858()).mix(trs,weight);
      }
    }
    if(layers860.isEmpty){apply(animation857,strip859?.actionUs(us)??us,1);}
    else{for(final layer in layers860){apply(layer.tracks,layer.strip.actionUs(us),layer.strength(us));}}
    return (p,extra);
  }
  MeshSkin putBoneKey857(int id,int us,List<double> rotation,{ShapeEase853? ease,BoneTrs858? trs}){
    final old=animation857[id]??const <BoneFrame857>[];
    final previous=old.where((k)=>k.us==us).firstOrNull;
    final next=[...old.where((k)=>k.us!=us),BoneFrame857(us,rotation,ease??previous?.ease??ShapeEase853.smooth,trs:trs??previous?.trs??trs858[id]??const BoneTrs858())]
      ..sort((a,b)=>a.us.compareTo(b.us));
    return MeshSkin._(rows,pose,{...animation857,id:next},trs858,strip859,layers860);
  }
  MeshSkin removeBoneKey857(int id,int us){
    final next={...animation857};
    final kept=next[id]?.where((k)=>k.us!=us).toList()??[];
    if(kept.isEmpty){next.remove(id);}else{next[id]=kept;}
    return MeshSkin._(rows,pose,next,trs858,strip859,layers860);
  }
}
