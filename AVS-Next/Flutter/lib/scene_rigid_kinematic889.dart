import 'dart:math' as math;
import 'core.dart';
import 'scene_curve_editor851.dart';
import 'scene_key_track846.dart';
import 'scene_rigid_world881.dart';
import 'rigid_rotation884.dart';

bool isKinematicRigid889(Json node) {
  final legacy=node['legacy'];
  final settings=legacy is Map?legacy['rigid_body_settings881']:null;
  return settings is Map && settings['body_type']=='passive' && settings['kinematic']==true
      && (settings['shape']=='box'||settings['shape']=='sphere'||settings['shape']=='hull'||settings['shape']=='mesh');
}

/// Sample authored transform curves, not the temporary simulation overlay or last
/// rendered frame. Time is the original clip source time including its trim.
/// Only triangle mesh callers can sample animated scale; all samples use the same Blender->AVSM axes.
List<RigidKinematicPose889> sampleRigidKinematic889(
    SceneKeyTrack846 track,int start,int end,int rate) =>
    sampleRigidKinematicTransform890(track,start,end,rate).poses;

({List<RigidKinematicPose889> poses,List<double> scale}) sampleRigidKinematicTransform890(
    SceneKeyTrack846 track,int start,int end,int rate,{bool sampleMeshScale=false}) {
  final node=track.node;
  final legacy=node['legacy'];
  final label=node['name']??node['id'];
  Never fail(String message)=>throw FormatException('$label: $message');
  if (rate<1||start>=end||end-start>rate*RigidWorld881.maxSeconds||
      track.repeat||!track.contains(start)||!track.contains(end)){
    fail('アニメーション剛体のクリップは計算範囲全体を覆う必要があります');
  }
  if (legacy is! Map || legacy['scene_parent_v1']!=null||
      legacy['scene_parent_animation_v1']==true||legacy['scene_relative_bind_v1']!=null||
      ((node['transform_keys'] as List?)?.isNotEmpty??false)){
    fail('アニメーション剛体の親子変形、相対キー、2D変換は未対応です');
  }
  final a=track.sourceAt(start)!,b=track.sourceAt(end)!;
  final sourceBase=legacy['scene_pose_v1'];
  double base(int i){
    final key=curveGroups851[i~/3],axis=i%3;
    final vec=sourceBase is Map?sourceBase[key]:null;
    if(vec==null)return i>=6?1.0:0.0;
    if(vec is! List||vec.length!=3||vec[axis] is! num||!(vec[axis] as num).isFinite){
      fail('アニメーション剛体の開始姿勢が無効です');
    }
    return (vec[axis] as num).toDouble();
  }
  final explicit=sceneCurves851(node);
  final tracks=List.generate(9,(i){
    final curve=explicit[allSceneCurves851[i]];
    return curve!=null&&curve.isNotEmpty?curve:defaultSceneCurve851(node,i);
  });
  for(var i=0;i<9;i++){
    final keys=tracks[i];
    if(i>=6&&sampleMeshScale&&keys.any((k)=>k.tick>a&&k.tick<b&&
        (!k.value.isFinite||k.value<.001||k.value>100))) {
      fail('メッシュの拡縮キーは各軸0.001～100倍の正の値にしてください');
    }
    if(i>=6&&!sampleMeshScale){
      final lo=sampleSceneCurve851(keys,a.toDouble(),base(i)),hi=sampleSceneCurve851(keys,b.toDouble(),base(i));
      if((lo-hi).abs()>1e-8||keys.any((k)=>k.tick>a&&k.tick<b&&(k.value-lo).abs()>1e-8)){
        fail('アニメーション剛体の拡縮は未対応です。衝突寸法を固定してください');
      }
    }else{
      for(var j=1;j<keys.length;j++){
        final left=keys[j-1],right=keys[j];
        if(left.ease=='step'&&left.bezier==null&&right.tick>a&&right.tick<=b&&
            (right.value-left.value).abs()>1e-8){
          fail('アニメーション剛体の瞬間移動・瞬間拡縮を起こす階段補間は未対応です');
        }
      }
    }
  }
  final span=(end-start)/rate,steps=math.max(1,(span*60-1e-9).ceil());
  final times=<double>{for(var i=0;i<=steps;i++) i==steps?span:i*span/steps};
  // Keep authored speed-change boundaries as well where there is capacity.
  final authored=<double>{for(final curve in tracks.take(sampleMeshScale?9:6))
    for(final k in curve)if(k.tick>a&&k.tick<b)(k.tick-a)/rate}.toList()..sort();
  for(final t in authored) {
    if(times.length>=1441)break;
    if(times.any((v)=>(t-v).abs()<1e-8))continue;
    times.add(t);
  }
  final sorted=times.toList()..sort();
  final initialScale=List<double>.generate(3,(axis)=>sampleSceneCurve851(tracks[6+axis],a.toDouble(),base(6+axis)));
  return (scale:initialScale,poses:[
    for(final t in sorted) () {
      double sample(int i)=>sampleSceneCurve851(tracks[i],a+t*rate,base(i));
      final scale=sampleMeshScale?[sample(6),sample(8),sample(7)]:null;
      if(scale?.any((v)=>!v.isFinite||v<.001||v>100)==true){
        fail('メッシュの拡縮は各軸0.001～100倍の正の値にしてください');
      }
      return RigidKinematicPose889(timeSeconds:t,position:[sample(0),sample(2),-sample(1)],
        orientation:rigidSolverOrientation884([sample(3),sample(4),sample(5)]),scale:scale);
    }(),
  ]);
}
