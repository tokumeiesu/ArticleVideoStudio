import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'puppet_document.dart';
import 'puppet_bone625.dart';
import 'puppet_bone626.dart';
import 'puppet_skin628.dart';

/// Two-link, planar, connected-chain IK for the existing spatial FK baker.
/// No authored rest, binding or constraint is modified by this solver.
class PuppetIk629 {
  static Offset xy(SkinVec628 p)=>Offset(p.x,p.y);
  static Offset tip(SkinBone628 b)=>xy(b.transform(b.tail));
  static double wrap(double a)=>math.atan2(math.sin(a),math.cos(a));
  static (int,int) chain(PuppetDocument d,int rig,int end,Map<int,SkinPose628> poses){
    PuppetBone625.check(d);
    final bones=PuppetBone625.bones(d,rig),matches=bones.where((b)=>b.raw['uuid']==end).toList();
    if(matches.length!=1||matches.single.parent==null)throw const FormatException('IK: 子ボーンを選択してください');
    final child=matches.single,parent=d.parts[child.parent!];
    if(parent.raw['type']!='DepthBone'||PuppetBone625.rigOf(d,parent.index)!=rig||child.raw['allowParentToTargets']==false||child.raw['lockToRoot']==true)throw const FormatException('IK: 継承する親子ボーンが必要です');
    for(final b in [parent,child]){
      final axis=PuppetBone625.vec(b.raw['hingeAxis']??[0,0,1]);
      if(b.raw['lockRotation']==true||axis[0].abs()>1e-8||axis[1].abs()>1e-8||axis[2].abs()<1e-8)throw const FormatException('IK: 回転ロック・非Zヒンジは未対応');
    }
    for(final b in bones){
      final h=PuppetBone625.head(b),t=PuppetBone625.tail(b),p=poses[b.raw['uuid']]??const SkinPose628();
      if(h[2].abs()>1e-8||t[2].abs()>1e-8||PuppetBone626.number(b.raw['restRoll'],0).abs()>1e-8||p.rotation.x.abs()>1e-8||p.rotation.y.abs()>1e-8||p.translation.z.abs()>1e-8)throw const FormatException('IK: 平面Rest・平面姿勢のみ対応');
    }
    final a=parent.raw['uuid'] as int;
    final p=poses[end]??const SkinPose628();
    if(p.translation.length>1e-8)throw const FormatException('IK: 子ボーンの平行移動をリセットしてください');
    final rt=PuppetSkin628.runtime(d,rig,poses),upper=rt[a]!,lower=rt[end]!;
    final len1=(upper.tail-upper.head).length,len2=(lower.tail-lower.head).length;
    if(len1<1e-6||len2<1e-6||!len1.isFinite||!len2.isFinite||(upper.tail-lower.head).length>math.max(len1,len2)*1e-7||(tip(upper)-xy(lower.posed)).distance>math.max(len1,len2)*1e-7)throw const FormatException('IK: 接続された非ゼロ長の2本のボーンが必要です');
    return (a,end);
  }
  static Map<int,SkinPose628> solve(PuppetDocument d,int rig,int end,Map<int,SkinPose628> poses,Offset target,{bool reverse=false}){
    if(!target.dx.isFinite||!target.dy.isFinite||target.distance>1e10)throw const FormatException('IK: 目標位置不正');
    final (a,b)=chain(d,rig,end,poses);
    final out=Map<int,SkinPose628>.of(poses);
    var rt=PuppetSkin628.runtime(d,rig,out);
    final root=xy(rt[a]!.posed),upper=xy(rt[b]!.posed)-root,lower=tip(rt[b]!)-xy(rt[b]!.posed),l1=upper.distance,l2=lower.distance;
    final v=target-root,dist=v.distance,phi=dist>1e-10?math.atan2(v.dy,v.dx):math.atan2(upper.dy,upper.dx);
    final r=dist.clamp((l1-l2).abs(),l1+l2).toDouble();
    // Equal-length links can fold exactly at the root. Choose a stable direction.
    final alpha=r<1e-10?math.pi/2:math.acos(((l1*l1+r*r-l2*l2)/(2*l1*r)).clamp(-1.0,1.0));
    final angle=phi+(reverse?-alpha:alpha),goal=root+Offset(math.cos(phi)*r,math.sin(phi)*r);
    void rotate(int id,double delta){
      final pose=out[id]??const SkinPose628(),axis=rt[id]!.world.apply(const SkinVec628(0,0,1));
      if(axis.z.abs()<1-1e-7)throw const FormatException('IK: 平面回転軸が必要です');
      out[id]=SkinPose628(rotation:SkinVec628(0,0,wrap(pose.rotation.z+delta*axis.z.sign)),translation:pose.translation);
    }
    rotate(a,wrap(angle-math.atan2(upper.dy,upper.dx)));
    rt=PuppetSkin628.runtime(d,rig,out);
    final joint=xy(rt[b]!.posed),current=tip(rt[b]!)-joint,wanted=goal-joint;
    if(wanted.distance>1e-10)rotate(b,wrap(math.atan2(wanted.dy,wanted.dx)-math.atan2(current.dy,current.dx)));
    return out;
  }
}

/// Canvas accepts a target in rig coordinates; the caller supplies the actual
/// FK pose and recalculates the ordinary deform-key preview.
class PuppetIkCanvas629 extends StatelessWidget {
  const PuppetIkCanvas629({super.key,required this.root,required this.joint,required this.tip,required this.target,required this.extent,required this.onTarget});
  final Offset root,joint,tip,target;final double extent;final ValueChanged<Offset> onTarget;
  @override Widget build(BuildContext context)=>LayoutBuilder(builder:(context,c){
    final size=Size(c.maxWidth,c.maxHeight),scale=math.min(size.width,size.height)/(2*extent),center=Offset(size.width/2,size.height/2);
    Offset world(Offset p)=>root+(p-center)/scale;
    return GestureDetector(behavior:HitTestBehavior.opaque,onTapDown:(d)=>onTarget(world(d.localPosition)),onPanStart:(d)=>onTarget(world(d.localPosition)),onPanUpdate:(d)=>onTarget(world(d.localPosition)),child:CustomPaint(size:size,painter:_IkPainter629(root,joint,tip,target,scale,Theme.of(context).colorScheme)));
  });
}
class _IkPainter629 extends CustomPainter {
  _IkPainter629(this.root,this.joint,this.tip,this.target,this.scale,this.colors);
  final Offset root,joint,tip,target;final double scale;final ColorScheme colors;
  @override void paint(Canvas canvas,Size size){
    final center=Offset(size.width/2,size.height/2);Offset p(Offset v)=>center+(v-root)*scale;
    canvas.drawRect(Offset.zero&size,Paint()..color=colors.surfaceContainerHighest);
    canvas.drawCircle(center,((joint-root).distance+(tip-joint).distance)*scale,Paint()..color=colors.outlineVariant..style=PaintingStyle.stroke);
    final bone=Paint()..color=colors.primary..strokeWidth=3..strokeCap=StrokeCap.round;
    canvas.drawLine(p(root),p(joint),bone);canvas.drawLine(p(joint),p(tip),bone);
    for(final v in [root,joint,tip]){canvas.drawCircle(p(v),5,Paint()..color=colors.primary);}
    final mark=Paint()..color=colors.tertiary..strokeWidth=1.5..style=PaintingStyle.stroke;
    canvas.drawLine(p(tip),p(target),mark);canvas.drawCircle(p(target),8,mark);
    canvas.drawLine(p(target)-const Offset(10,0),p(target)+const Offset(10,0),mark);canvas.drawLine(p(target)-const Offset(0,10),p(target)+const Offset(0,10),mark);
  }
  @override bool shouldRepaint(covariant _IkPainter629 old)=>true;
}
