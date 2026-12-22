import 'dart:math' as math;

/// AVSM/solver columns for Blender display-angle Euler Rx→Ry→Rz.
/// This is C Rz Ry Rx C^-1, exactly the rotation part of Rust Pose.apply;
/// dimensions are separate local half-extents, not an object scale.
List<List<double>> rigidSolverOrientation884(List<double> degrees){
  if(degrees.length!=3||degrees.any((v)=>!v.isFinite||v.abs()>360)){
    throw const FormatException('剛体のXYZ回転は−360〜360度で指定してください。');
  }
  final r=degrees.map((v)=>v*math.pi/180).toList();
  final sx=math.sin(r[0]),cx=math.cos(r[0]);
  final sy=math.sin(r[1]),cy=math.cos(r[1]);
  final sz=math.sin(r[2]),cz=math.cos(r[2]);
  List<double> col(double x,double y,double z){
    final x1=x,y1=cx*y-sx*z,z1=sx*y+cx*z;
    final x2=cy*x1+sy*z1,y2=y1,z2=-sy*x1+cy*z1;
    return [cz*x2-sz*y2,z2,-(sz*x2+cz*y2)];
  }
  return [col(1,0,0),col(0,0,1),col(0,-1,0)];
}

List<double> rigidPoseDegrees884(Object? rotation){
  if(rotation==null)return const [0,0,0];
  if(rotation is! List||rotation.length!=3||rotation.any((x)=>x is! num)){
    throw const FormatException('剛体の回転設定が無効です。');
  }
  return rotation.cast<num>().map((v)=>v.toDouble()).toList(growable:false);
}
