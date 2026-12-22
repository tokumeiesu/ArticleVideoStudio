import 'dart:math' as math;

const porterDuffModes794=[
 'ADD','CLEAR','DARKEN','DST','DST_ATOP','DST_IN','DST_OUT','DST_OVER',
 'LIGHTEN','MULTIPLY','OVERLAY','SCREEN','SRC','SRC_ATOP','SRC_IN','SRC_OUT','SRC_OVER','XOR',
];

/// Comfy masks count transparency; the caller reverses them to opacity.
double porterOpacity794(String mode,double s,double d)=>switch(mode){
 'ADD'=>(s+d).clamp(0.0,1.0),
 'CLEAR'=>0.0,
 'DARKEN'||'LIGHTEN'||'MULTIPLY'||'OVERLAY'||'SCREEN'=>s+d-s*d,
 'DST'||'SRC_ATOP'=>d,
 'SRC'||'DST_ATOP'=>s,
 'DST_IN'||'SRC_IN'=>s*d,
 'DST_OUT'=>d*(1-s),
 'SRC_OUT'=>s*(1-d),
 'DST_OVER'=>d+(1-d)*s,
 'SRC_OVER'=>s+(1-s)*d,
 'XOR'=>s*(1-d)+d*(1-s),
 _=>throw FormatException('Unknown Porter-Duff blend'),
};

double porterChannel794(String mode,double s,double d,double source,double destination,double alpha){
 if(alpha<=1e-5)return 0;
 final a=source*s,b=destination*d;
 final p=switch(mode){
   'ADD'=>(a+b).clamp(0.0,1.0),
   'CLEAR'=>0.0,
   'DARKEN'=>(1-d)*a+(1-s)*b+math.min(a*d,b*s),
   'DST'=>b,
   'DST_ATOP'=>s*b+(1-d)*a,
   'DST_IN'=>s*b,
   'DST_OUT'=>(1-s)*b,
   'DST_OVER'=>b+(1-d)*a,
   'LIGHTEN'=>(1-d)*a+(1-s)*b+math.max(a*d,b*s),
   'MULTIPLY'=>(1-d)*a+(1-s)*b+a*b,
   'OVERLAY'=>(1-d)*a+(1-s)*b+(2*b<d?2*a*b:s*d-2*(s-a)*(d-b)),
   'SCREEN'=>a+b-a*b,
   'SRC'=>a,
   'SRC_ATOP'=>d*a+(1-s)*b,
   'SRC_IN'=>d*a,
   'SRC_OUT'=>(1-d)*a,
   'SRC_OVER'=>a+(1-s)*b,
   'XOR'=>(1-d)*a+(1-s)*b,
   _=>throw FormatException('Unknown Porter-Duff blend'),
 };
 return (p/alpha).clamp(0.0,1.0);
}
