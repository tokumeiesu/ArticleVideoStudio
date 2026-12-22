import 'dart:math' as math;

double _angle885(double v)=>(v+180)%360-180;
double _diff885(double a,double b)=>_angle885(a-b);
List<double> _poseVec885(List<double> v)=>[v[0],-v[2],v[1]];

/// Extracts legacy Blender-facing XYZ Euler channels from the sampled solver
/// frame. Both Euler branches represent the same basis; choose the one closest
/// to the preceding sample. At gimbal lock retain the preceding free Z angle.
List<double> rigidBlenderEuler885(List<List<double>> q,List<double> previousDegrees){
  if(q.length!=3||q.any((v)=>v.length!=3||v.any((x)=>!x.isFinite))||
      previousDegrees.length!=3||previousDegrees.any((x)=>!x.isFinite)){
    throw const FormatException('角運動の姿勢サンプルが無効です。');
  }
  final b0=_poseVec885(q[0]),b1=_poseVec885(q[2].map((v)=>-v).toList()),b2=_poseVec885(q[1]);
  final xy=math.sqrt(b0[0]*b0[0]+b0[1]*b0[1]);
  final y=math.atan2(-b0[2],xy), deg=180/math.pi;
  if(xy<1e-8){
    final z=previousDegrees[2], k=math.atan2(-b0[2]>0?b1[0]:-b1[0],b1[1])*deg;
    return [_angle885(k+(-b0[2]>0?z:-z)), y*deg,_angle885(z)];
  }
  final x=math.atan2(b1[2],b2[2])*deg,z=math.atan2(b0[1],b0[0])*deg,yd=y*deg;
  final primary=[_angle885(x),yd,_angle885(z)];
  final alternate=[_angle885(x+180),_angle885(180-yd),_angle885(z+180)];
  double score(List<double> v)=>List<double>.generate(3,(i)=>_diff885(v[i],previousDegrees[i]))
      .fold(0.0,(a,d)=>a+d*d);
  return score(primary)<=score(alternate)?primary:alternate;
}
