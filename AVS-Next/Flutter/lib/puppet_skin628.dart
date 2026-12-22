import 'dart:isolate';
import 'puppet_skin_gpu672.dart';
import 'dart:math' as math;
import 'dart:ui';
import 'puppet_bone625.dart';
import 'puppet_bone626.dart';
import 'puppet_document.dart';
import 'puppet_depth_view620.dart';
import 'puppet_depth619.dart';
import 'puppet_depth_tools621.dart';
import 'puppet_grid_deformer612.dart';
import 'puppet_path614.dart';
import 'puppet_keys609.dart';
import 'puppet_skin627.dart';

// Authored-rest CPU spatial FK, followed by orthographic XY bake. The native
// editor derives effective rest from node translations and has special yaw
// pivot/source-plane rules; this solver intentionally does not claim parity.
class SkinVec628 {
  const SkinVec628(this.x,this.y,this.z);
  factory SkinVec628.list(List<double> p)=>SkinVec628(p[0],p[1],p[2]);
  final double x,y,z;
  static const zero=SkinVec628(0,0,0);
  SkinVec628 operator +(SkinVec628 b)=>SkinVec628(x+b.x,y+b.y,z+b.z);
  SkinVec628 operator -(SkinVec628 b)=>SkinVec628(x-b.x,y-b.y,z-b.z);
  SkinVec628 operator *(double n)=>SkinVec628(x*n,y*n,z*n);
  double dot(SkinVec628 b)=>x*b.x+y*b.y+z*b.z;
  SkinVec628 cross(SkinVec628 b)=>SkinVec628(y*b.z-z*b.y,z*b.x-x*b.z,x*b.y-y*b.x);
  double get length=>math.sqrt(dot(this));
  bool get finite=>x.isFinite&&y.isFinite&&z.isFinite;
  SkinVec628 unit(){final l=length;if(!l.isFinite||l<1e-12)throw const FormatException('ゼロ長ベクトル');return this*(1/l);}
}
class SkinQuat628 {
  const SkinQuat628(this.w,this.x,this.y,this.z);
  final double w,x,y,z;
  static const identity=SkinQuat628(1,0,0,0);
  SkinQuat628 get inverse=>SkinQuat628(w,-x,-y,-z);
  SkinQuat628 operator *(SkinQuat628 b)=>SkinQuat628(w*b.w-x*b.x-y*b.y-z*b.z,w*b.x+x*b.w+y*b.z-z*b.y,w*b.y-x*b.z+y*b.w+z*b.x,w*b.z+x*b.y-y*b.x+z*b.w);
  SkinQuat628 unit(){final l=math.sqrt(w*w+x*x+y*y+z*z);if(l<1e-12||!l.isFinite)throw const FormatException('回転不正');return SkinQuat628(w/l,x/l,y/l,z/l);}
  SkinVec628 apply(SkinVec628 v){final q=SkinVec628(x,y,z),t=q.cross(v)*2.0;return v+t*w+q.cross(t);}
  static SkinQuat628 axis(SkinVec628 axis,double angle){final v=axis.unit(),s=math.sin(angle/2);return SkinQuat628(math.cos(angle/2),v.x*s,v.y*s,v.z*s);}
  static SkinQuat628 rest(SkinVec628 direction,double roll){const up=SkinVec628(0,1,0);final d=direction.unit(),c=up.dot(d).clamp(-1.0,1.0).toDouble(),v=up.cross(d);final q=c< -1+1e-12?axis(const SkinVec628(1,0,0),math.pi):SkinQuat628(1+c,v.x,v.y,v.z).unit();return (q*axis(up,roll)).unit();}
  // Explicit local XYZ angles, Rz*Ry*Rx, with editor pitch/yaw sign.
  static SkinQuat628 euler(SkinVec628 r)=>(axis(const SkinVec628(0,0,1),r.z)*axis(const SkinVec628(0,1,0),-r.y)*axis(const SkinVec628(1,0,0),-r.x)).unit();
}
class SkinPose628 {
  const SkinPose628({this.rotation=SkinVec628.zero,this.translation=SkinVec628.zero});
  final SkinVec628 rotation,translation;
}

/// Immutable GPU input for one direct GridDeformer cage or PathDeformer
/// control polygon. Points are in rig-local coordinates; sources use the
/// canonical 20-float DepthSkinner layout. rigToTarget maps XY displacement
/// into target-local space; Path packets are normalized by the curve builder.
class PuppetSkinGpuPacket737 {
  const PuppetSkinGpuPacket737({required this.points,required this.sources,required this.influences,required this.linear,required this.rigToTarget, this.clipFromRig,this.pathControls=false});
  final List<double> points,sources,rigToTarget;
  final int influences;
  final bool linear,pathControls;
  final List<double>? clipFromRig;
  PuppetSkinGpuPacket737 withClipFromRig(List<double> matrix)=>PuppetSkinGpuPacket737(points:points,sources:sources,influences:influences,linear:linear,rigToTarget:rigToTarget,clipFromRig:List<double>.unmodifiable(matrix),pathControls:pathControls);
  bool get valid {
    final pointCount=points.length~/4;
    final pointShape=points.length%4==0&&(pathControls?(pointCount>=2&&pointCount<=8):(pointCount>=4&&pointCount<=289));
    final values=<double>[...points,...sources,...rigToTarget];
    final clip=clipFromRig;if(clip!=null)values.addAll(clip);
    return pointShape&&sources.isNotEmpty&&sources.length%20==0&&sources.length<=128*20&&influences>=1&&influences<=16&&rigToTarget.length==4&&(clip==null||clip.length==4)&&values.every((v)=>v.isFinite&&v.abs()<=1e6);
  }
}
class SkinBone628 {
  const SkinBone628(this.head,this.tail,this.rest,this.posed,this.world);
  final SkinVec628 head,tail,posed;
  final SkinQuat628 rest,world;
  SkinVec628 transform(SkinVec628 p)=>posed+world.apply(rest.inverse.apply(p-head));
}
class PuppetSkin628 {
  static double distanceSquared(SkinVec628 p,SkinVec628 a,SkinVec628 b){final v=b-a,w=p-a,l=v.dot(v);final t=l<1e-12?0.0:(w.dot(v)/l).clamp(0.0,1.0).toDouble();final q=w-v*t;return q.dot(q);}
  static Map<int,SkinBone628> runtime(PuppetDocument d,int rig,Map<int,SkinPose628> poses){
    final bones=PuppetBone625.bones(d,rig),out=<int,SkinBone628>{};
    if(poses.keys.any((id)=>!bones.any((b)=>b.raw['uuid']==id)))throw const FormatException('骨格参照不正');
    for(final b in bones){final id=b.raw['uuid'] as int,h=SkinVec628.list(PuppetBone625.head(b)),t=SkinVec628.list(PuppetBone625.tail(b));
      final rest=SkinQuat628.rest(t-h,PuppetBone626.number(b.raw['restRoll'],0)),pose=poses[id]??const SkinPose628(),parent=b.parent==null?null:d.parts[b.parent!];
      if(!pose.rotation.finite||!pose.translation.finite||[pose.rotation.x,pose.rotation.y,pose.rotation.z].any((v)=>v.abs()>math.pi*2)||pose.translation.length>1e9)throw const FormatException('姿勢範囲不正');
      final limits=b.raw['rotationLimits'];if(limits!=null&&(limits is! List||limits.isNotEmpty))throw const FormatException('Rotation Limitsの拘束演算は未対応');
      if(parent?.raw['type']!='DepthBone'&&parent?.index!=rig)throw const FormatException('骨格の中間ノード未対応');
      final inherit=parent?.raw['type']=='DepthBone'&&b.raw['allowParentToTargets']!=false&&b.raw['lockToRoot']!=true;
      final tr=b.raw['lockTranslation']==true?SkinVec628.zero:pose.translation,rot=b.raw['lockRotation']==true?SkinQuat628.identity:SkinQuat628.euler(pose.rotation);
      if(inherit){final p=out[parent!.raw['uuid']];if(p==null)throw const FormatException('骨格順序不正');final offset=p.rest.inverse.apply(h-p.head);out[id]=SkinBone628(h,t,rest,p.posed+p.world.apply(offset+tr),(p.world*p.rest.inverse*rest*rot).unit());}
      else{out[id]=SkinBone628(h,t,rest,h+tr,(rest*rot).unit());}
    }
    return out;
  }
  static List<double> offsets(PuppetDocument d,int rig,int target,Map<int,SkinPose628> poses,{bool gpu672=false,bool gpuPacketOnly737=false,void Function(PuppetSkinGpuPacket737 packet)? gpuPacket737}){
    PuppetBone625.check(d);final binding=PuppetBone626.binding(d,rig,target),ids=PuppetBone625.sources(binding),rule=PuppetBone626.rule(binding);
    if(ids.isEmpty)throw const FormatException('Bone Sources がありません');
    final node=d.parts[target];if(!PuppetDepth619.editable(d,target)||node.raw.keys.any((k)=>k.toLowerCase().contains('weld')))throw const FormatException('拡張深度・Weldingは未対応');PuppetSkin627.planar(d,rig);PuppetSkin627.planar(d,target);
    if(node.raw['type']=='GridDeformer'&&!PuppetGridDeformer612.directScope617(d,target))throw const FormatException('Gridの直接Partのみ対応');
    if(node.raw['type']=='PathDeformer'){
      int? parent=node.parent;while(parent!=null){if(d.parts[parent].raw['type']!='Node')throw const FormatException('多重Path未対応');parent=d.parts[parent].parent;}
      final children=d.parts.where((p)=>p.parent==target).toList();if(children.isEmpty||children.any((p)=>p.raw['type']!='Part'||p.mesh==null||p.raw['lockToRoot']==true||d.parts.any((q)=>q.parent==p.index)||p.raw.keys.any((k)=>k.toLowerCase().contains('weld')||k.toLowerCase().contains('depth')))||children.fold<int>(0,(a,b)=>a+b.vertices.length~/2)>2000)throw const FormatException('Pathの直接Partのみ対応');
    }
    final bones=PuppetBone625.bones(d,rig),byId={for(final b in bones)b.raw['uuid'] as int:b};
    if(ids.any((id)=>!byId.containsKey(id))||poses.keys.any((id)=>!byId.containsKey(id))||bones.length>128)throw const FormatException('骨格参照または規模が未対応');
    final runtimeBones=runtime(d,rig,poses);
    final max=PuppetBone626.number(rule['maxInfluences'],4);final radius=PuppetBone626.number(rule['radiusScale'],1),minimum=PuppetBone626.number(rule['minimumRadius'],1),falloff=rule['falloff']??'gaussian';if(max<1||max>64||max!=max.roundToDouble()||radius<0||minimum<0||!const {'gaussian','linear'}.contains(falloff))throw const FormatException('Influence Rule不正');
    final multipliers=rule['multipliersByBoneUuid'];if(multipliers!=null&&multipliers is! Map)throw const FormatException('Bone multipliers');
    final cage=PuppetDepthCage620.read(node),rm=d.parts[rig].matrix,tm=node.matrix;
    final points=[for(final p in cage.points)PuppetSkin627.inverse(rm,PuppetSkin627.point(tm,p))],unit=PuppetDepthTools621.displayScale(points);
    final settings=<int,(double,double,double,double)>{};
    for(final id in ids){
      // The native special yaw/source-plane pivot correction is not ported.
      if(PuppetBone626.sourceValue(binding,id,'rotation')!=0)throw const FormatException('Source Rotationの専用補正は未対応');
      final w=PuppetBone626.sourceValue(binding,id,'weight'),ds=PuppetBone626.sourceValue(binding,id,'depthScale'),off=PuppetBone626.sourceValue(binding,id,'depthOffset'),mul=PuppetBone626.number(multipliers is Map?multipliers['$id']??multipliers[id]:null,1),b=runtimeBones[id]!;
      if(w<0||ds<=0||mul<0)throw const FormatException('Bone weight/depth設定不正');settings[id]=(w*mul,ds,off,math.max(1e-6,math.max((b.tail-b.head).length*radius,minimum)));
    }
    List<double>? gpuVertices737,gpuSources737;PuppetSkinGpuPacket737? packet737;
    // Prepare immutable source data before the expensive per-point CPU loop.
    // Playback can then dispatch the same canonical source layout directly to
    // the renderer's GPU storage buffer without mapping the result to CPU.
    final gridTarget737=node.raw['type']=='GridDeformer'&&PuppetGridDeformer612.directScope617(d,target);
    final pathTarget737=node.raw['type']=='PathDeformer'&&PuppetPath614.directDynamicScope689(d,target);
    if((gpu672||gpuPacket737!=null)&&max<=16&&ids.length<=128&&(gridTarget737||pathTarget737)){
      final packed=<double>[],vertices=<double>[];
      for(var i=0;i<points.length;i++)vertices.addAll([points[i].dx,points[i].dy,cage.depths[i]*unit,0.0]);
      final sorted=ids.toList()..sort();
      for(final id in sorted){
        final b=runtimeBones[id]!,s=settings[id]!,q=(b.world*b.rest.inverse).unit();
        final x=q.apply(const SkinVec628(1,0,0)),y=q.apply(const SkinVec628(0,1,0)),z=q.apply(const SkinVec628(0,0,1)),t=b.posed-b.head;
        packed.addAll([b.head.x,b.head.y,b.head.z,0.0,b.tail.x,b.tail.y,b.tail.z,0.0,
          x.x-1,y.x,z.x,t.x,x.y,y.y-1,z.y,t.y,s.$1,s.$2,s.$3*unit,s.$4]);
      }
      final det=tm[0]*tm[3]-tm[1]*tm[2];
      if(det.abs()>1e-12&&det.isFinite){
        final rigToTarget=<double>[
          (tm[3]*rm[0]-tm[2]*rm[1])/det,(tm[3]*rm[2]-tm[2]*rm[3])/det,
          (-tm[1]*rm[0]+tm[0]*rm[1])/det,(-tm[1]*rm[2]+tm[0]*rm[3])/det,
        ];
        final candidate=PuppetSkinGpuPacket737(points:List<double>.unmodifiable(vertices),sources:List<double>.unmodifiable(packed),influences:max.toInt(),linear:falloff=='linear',rigToTarget:List<double>.unmodifiable(rigToTarget),pathControls:pathTarget737);
        if(candidate.valid){packet737=candidate;gpuPacket737?.call(candidate);gpuVertices737=vertices;gpuSources737=packed;}
      }
    }
    if(gpuPacketOnly737&&packet737!=null)return List<double>.filled(points.length*2,0.0);
    final out=<double>[];
    for(var i=0;i<points.length;i++){
      final p=points[i],scores=<(int,double)>[],samples=<int,SkinVec628>{};
      for(final id in ids){final s=settings[id]!,b=runtimeBones[id]!,v=SkinVec628(p.dx,p.dy,(cage.depths[i]*s.$2+s.$3)*unit);samples[id]=v;scores.add((id,PuppetSkin627.score(distanceSquared(v,b.head,b.tail),s.$4,s.$1,falloff=='linear')));}
      var delta=SkinVec628.zero;
      for(final w in PuppetSkin627.weights(scores,max.toInt())){final v=samples[w.$1]!;delta+=(runtimeBones[w.$1]!.transform(v)-v)*w.$2;}
      final local=delta.x==0&&delta.y==0?Offset.zero:PuppetSkin627.inverse(tm,PuppetSkin627.point(rm,p+Offset(delta.x,delta.y)))-cage.points[i];out.addAll([local.dx,local.dy]);
    }
    if(out.any((v)=>!v.isFinite||v.abs()>1e9))throw const FormatException('Skinning overflow');
    if(gpu672&&gpuVertices737!=null&&gpuSources737!=null){
      final result=PuppetSkinGpu672.run(gpuVertices737,gpuSources737,max.toInt(),falloff=='linear');
      if(result!=null){
        final candidate=<double>[];
        for(var i=0;i<points.length;i++){
          final dx=result[2*i],dy=result[2*i+1];
          final local=dx==0&&dy==0?Offset.zero:PuppetSkin627.inverse(tm,PuppetSkin627.point(rm,points[i]+Offset(dx,dy)))-cage.points[i];
          candidate.addAll([local.dx,local.dy]);
        }
        // Absolute + small relative tolerance in target-local model units.
        if(List.generate(out.length,(i)=>candidate[i].isFinite&&candidate[i].abs()<=1e9&&(candidate[i]-out[i]).abs()<=1e-5+out[i].abs()*1e-6).every((v)=>v))return candidate;
      }
    }
    return out;
  }
  /// Keep GPU dispatch and readback off the Flutter UI isolate. Only plain
  /// model data enters the worker; document commit remains in the dock.
  static Future<PuppetDocument> writeGpu672(PuppetDocument d,PuppetKey609 key,int rig,int target,Map<int,SkinPose628> poses,{bool replace=false})=>Isolate.run(()=>write(d,key,rig,target,poses,replace:replace,gpu672:true));
  static PuppetDocument write(PuppetDocument d,PuppetKey609 key,int rig,int target,Map<int,SkinPose628> poses,{bool replace=false,bool gpu672=false}){
    final existing=key.binding(d,target);if(existing!=null){key.validateGrid(d,existing);if(existing['isSet'][key.x][key.y]==true&&!replace)throw const FormatException('既存キーの置換を許可してください');}
    return key.write(d,target,offsets(d,rig,target,poses,gpu672:gpu672));
  }
}
