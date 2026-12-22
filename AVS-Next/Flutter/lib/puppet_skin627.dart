import 'dart:math' as math;
import 'dart:ui';
import 'puppet_bone625.dart';
import 'puppet_bone626.dart';
import 'puppet_document.dart';
import 'puppet_depth_view620.dart';
import 'puppet_depth619.dart';
import 'puppet_depth_tools621.dart';
import 'puppet_grid_deformer612.dart';
import 'puppet_keys609.dart';

/// Restricted planar FK + linear blend skinning. Based on the documented
/// distance/top-K rule in nijigenerate doc/bone.md. Not the native GPU solver:
/// uses authored rest endpoints, planar roll only, no source-plane rotation.
class PuppetSkin627 {
  static Offset rotate(Offset p,double angle)=>Offset(p.dx*math.cos(angle)-p.dy*math.sin(angle),p.dx*math.sin(angle)+p.dy*math.cos(angle));
  static double distanceSquared(Offset p,Offset a,Offset b){final v=b-a,w=p-a;final t=v.distanceSquared<1e-12?0.0:((w.dx*v.dx+w.dy*v.dy)/v.distanceSquared).clamp(0.0,1.0).toDouble();return (p-a-v*t).distanceSquared;}
  static double score(double d2,double radius,double multiplier,bool linear){if(radius<=0||multiplier<=0)return 0;return multiplier*(linear?math.max(0.0,1-math.sqrt(d2)/radius):math.exp(-d2/(radius*radius)));}
  static List<(int,double)> weights(List<(int,double)> scores,int count){final ranked=scores.where((s)=>s.$2>0&&s.$2.isFinite).toList()..sort((a,b){final c=b.$2.compareTo(a.$2);return c==0?a.$1.compareTo(b.$1):c;});final top=ranked.take(count).toList();final sum=top.fold<double>(0,(a,b)=>a+b.$2);return sum<=0?[]:[for(final s in top)(s.$1,s.$2/sum)];}
  static Offset point(List<double> m,Offset p)=>Offset(m[0]*p.dx+m[2]*p.dy+m[4],m[1]*p.dx+m[3]*p.dy+m[5]);
  static Offset inverse(List<double> m,Offset p){final (x,y)=PuppetGridDeformer612.inverse(m,p.dx,p.dy);return Offset(x,y);}
  static void planar(PuppetDocument d,int index){int? i=index;while(i!=null){final p=d.parts[i],tr=p.raw['transform'];if(p.raw['lockToRoot']==true||p.raw['pinToMesh']==true)throw const FormatException('特殊座標拘束は未対応');if(tr is Map){final r=PuppetBone625.vec(tr['rot']??[0,0,0]),t=PuppetBone625.vec(tr['trans']??[0,0,0]);if(r[0]!=0||r[1]!=0||t[2]!=0)throw const FormatException('非平面の対象座標は未対応');}i=p.parent;}}
  static List<double> offsets(PuppetDocument d,int rig,int target,Map<int,double> rolls){
    PuppetBone625.check(d);final binding=PuppetBone626.binding(d,rig,target),ids=PuppetBone625.sources(binding),rule=PuppetBone626.rule(binding);
    if(ids.isEmpty)throw const FormatException('Bone Sources がありません');
    final node=d.parts[target];if(!PuppetDepth619.editable(d,target)||node.raw.keys.any((k)=>k.toLowerCase().contains('weld')))throw const FormatException('拡張深度・Weldingは未対応');planar(d,rig);planar(d,target);
    if(node.raw['type']=='GridDeformer'&&!PuppetGridDeformer612.directScope617(d,target))throw const FormatException('Gridの直接Partのみ対応');
    if(node.raw['type']=='PathDeformer'){
      int? parent=node.parent;while(parent!=null){if(d.parts[parent].raw['type']!='Node')throw const FormatException('多重Path未対応');parent=d.parts[parent].parent;}
      final children=d.parts.where((p)=>p.parent==target).toList();if(children.isEmpty||children.any((p)=>p.raw['type']!='Part'||p.mesh==null||p.raw['lockToRoot']==true||d.parts.any((q)=>q.parent==p.index)||p.raw.keys.any((k)=>k.toLowerCase().contains('weld')||k.toLowerCase().contains('depth')))||children.fold<int>(0,(a,b)=>a+b.vertices.length~/2)>2000)throw const FormatException('Pathの直接Partのみ対応');
    }
    final bones=PuppetBone625.bones(d,rig),byId={for(final b in bones)b.raw['uuid'] as int:b};
    if(ids.any((id)=>!byId.containsKey(id))||rolls.keys.any((id)=>!byId.containsKey(id))||bones.length>128)throw const FormatException('骨格参照または規模が未対応');
    final head=<int,Offset>{},tail=<int,Offset>{},posed=<int,Offset>{},angles=<int,double>{};
    for(final b in bones){final id=b.raw['uuid'] as int,h=PuppetBone625.head(b),t=PuppetBone625.tail(b);if(h[2]!=0||t[2]!=0||PuppetBone626.number(b.raw['restRoll'],0)!=0)throw const FormatException('非平面Rest/Rest Rollは未対応');
      final a=Offset(h[0],h[1]),z=Offset(t[0],t[1]);if((z-a).distance<1e-6)throw const FormatException('ゼロ長ボーン');head[id]=a;tail[id]=z;
      final parent=b.parent==null?null:d.parts[b.parent!],pid=parent?.raw['uuid'];final inherit=parent?.raw['type']=='DepthBone'&&b.raw['allowParentToTargets']!=false&&b.raw['lockToRoot']!=true;
      if(parent?.raw['type']!='DepthBone'&&parent?.index!=rig)throw const FormatException('骨格の中間ノード未対応');
      final local=b.raw['lockRotation']==true?0.0:PuppetBone626.number(rolls[id],0);if(local.abs()>math.pi*2)throw const FormatException('回転範囲');
      if(inherit){if(!posed.containsKey(pid))throw const FormatException('骨格順序不正');posed[id]=posed[pid]!+rotate(a-head[pid]!,angles[pid]!);angles[id]=angles[pid]!+local;}else{posed[id]=a;angles[id]=local;}
    }
    final max=PuppetBone626.number(rule['maxInfluences'],4);final radius=PuppetBone626.number(rule['radiusScale'],1),minimum=PuppetBone626.number(rule['minimumRadius'],1),falloff=rule['falloff']??'gaussian';if(max<1||max>64||max!=max.roundToDouble()||radius<0||minimum<0||!const {'gaussian','linear'}.contains(falloff))throw const FormatException('Influence Rule不正');
    final multipliers=rule['multipliersByBoneUuid'];if(multipliers!=null&&multipliers is! Map)throw const FormatException('Bone multipliers');
    final cage=PuppetDepthCage620.read(node),rm=d.parts[rig].matrix,tm=node.matrix;
    // Target-local depth scale, for distance scoring only. The roll transform
    // leaves Z unchanged; rotated source planes need the upstream 3D solver.
    final points=[for(final p in cage.points)inverse(rm,point(tm,p))],unit=PuppetDepthTools621.displayScale(points);
    final settings=<int,(double,double,double,double)>{};
    for(final id in ids){if(PuppetBone626.sourceValue(binding,id,'rotation')!=0)throw const FormatException('Source Rotationは3Dソルバーが必要です');final w=PuppetBone626.sourceValue(binding,id,'weight'),ds=PuppetBone626.sourceValue(binding,id,'depthScale'),off=PuppetBone626.sourceValue(binding,id,'depthOffset'),mul=PuppetBone626.number(multipliers is Map?multipliers['$id']??multipliers[id]:null,1);if(w<0||ds<=0||mul<0)throw const FormatException('Bone weight/depth設定不正');settings[id]=(w*mul,ds,off,math.max(1e-6,math.max((tail[id]!-head[id]!).distance*radius,minimum)));}
    final out=<double>[];
    for(var i=0;i<points.length;i++){final p=points[i],scores=<(int,double)>[];
      for(final id in ids){final s=settings[id]!,z=(cage.depths[i]*s.$2+s.$3)*unit;scores.add((id,score(distanceSquared(p,head[id]!,tail[id]!)+z*z,s.$4,s.$1,falloff=='linear')));}
      final ws=weights(scores,max.toInt());var q=p;if(ws.isNotEmpty){q=Offset.zero;for(final w in ws){q+=(posed[w.$1]!+rotate(p-head[w.$1]!,angles[w.$1]!))*w.$2;}}
      final local=q==p?Offset.zero:inverse(tm,point(rm,q))-cage.points[i];out.addAll([local.dx,local.dy]);
    }
    if(out.any((v)=>!v.isFinite||v.abs()>1e9))throw const FormatException('Skinning overflow');return out;
  }
  static PuppetDocument write(PuppetDocument d,PuppetKey609 key,int rig,int target,Map<int,double> rolls,{bool replace=false}){
    final existing=key.binding(d,target);if(existing!=null){key.validateGrid(d,existing);if(existing['isSet'][key.x][key.y]==true&&!replace)throw const FormatException('既存キーの置換を許可してください');}
    return key.write(d,target,offsets(d,rig,target,rolls));
  }
}
