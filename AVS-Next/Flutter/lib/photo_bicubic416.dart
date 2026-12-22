import 'dart:math' as math;
import 'dart:typed_data';

/// Keys cubic convolution, a=-0.75 (PhotoCraft Free Transform reference).
List<double> photoCubicWeights416(double t) {
  const a=-.75;
  double near(double x)=>(a+2)*x*x*x-(a+3)*x*x+1;
  double far(double x)=>a*(x*x*x-5*x*x+8*x-4);
  return [far(1+t),near(t),near(1-t),far(2-t)];
}

/// Warp an isolated premultiplied RGBA8 selection. The inverse maps destination
/// pixel-center indices to source pixel-center indices. Outside the isolated
/// raster is transparent; unrelated original colours are never sampled.
/// Runs in a worker isolate; no Flutter/UI objects cross the boundary.
Uint8List photoWarpBicubic416(Map<String,Object> args) {
  final w=args['width'] as int,h=args['height'] as int;
  final pixels=args['pixels'] as Uint8List,m=args['inverse'] as List<double>;
  final box=args['region'] as List<int>;
  if(w<=0||h<=0||pixels.length!=w*h*4||m.length!=6||m.any((v)=>!v.isFinite)||box.length!=4) {
    throw ArgumentError('Invalid bicubic raster or affine mapping');
  }
  final result=Uint8List(pixels.length);
  final x0=box[0].clamp(0,w).toInt(),y0=box[1].clamp(0,h).toInt();
  final x1=box[2].clamp(0,w).toInt(),y1=box[3].clamp(0,h).toInt();
  for(var y=y0;y<y1;y++) {
    for(var x=x0;x<x1;x++) {
      final u=m[0]+m[2]*x+m[4]*y,v=m[1]+m[3]*x+m[5]*y;
      if(u<=-2||v<=-2||u>=w+1||v>=h+1)continue;
      final ix=u.floor(),iy=v.floor();
      final wx=photoCubicWeights416(u-ix),wy=photoCubicWeights416(v-iy);
      var r=0.0,g=0.0,b=0.0,a=0.0;
      for(var j=0;j<4;j++) {
        final sy=iy+j-1;if(sy<0||sy>=h)continue;
        for(var i=0;i<4;i++) {
          final sx=ix+i-1;if(sx<0||sx>=w)continue;
          final p=(sy*w+sx)*4,k=wx[i]*wy[j];
          r+=pixels[p]*k;g+=pixels[p+1]*k;b+=pixels[p+2]*k;a+=pixels[p+3]*k;
        }
      }
      if(a<=0)continue;
      final alpha=a.clamp(0.0,255.0),out=(y*w+x)*4;
      // Divide by the UNCLAMPED alpha before restoring premultiplication.
      // Negative lobes and overshoots must not create invalid RGBA8 values.
      final factor=alpha/a;
      result[out]=(r*factor).clamp(0.0,alpha).round();
      result[out+1]=(g*factor).clamp(0.0,alpha).round();
      result[out+2]=(b*factor).clamp(0.0,alpha).round();
      result[out+3]=alpha.round();
    }
  }
  return result;
}

/// Destination bounding box expanded by the support of the source kernel.
/// Using all four transformed corners handles rotation and anisotropic scales.
List<int> photoBicubicRegion416(List<double> corners,int w,int h) {
  if(corners.length!=8||corners.any((v)=>!v.isFinite))throw ArgumentError('Invalid transform bounds');
  final xs=[for(var i=0;i<8;i+=2)corners[i]],ys=[for(var i=1;i<8;i+=2)corners[i]];
  return [xs.reduce(math.min).floor().clamp(0,w).toInt(),ys.reduce(math.min).floor().clamp(0,h).toInt(),xs.reduce(math.max).ceil().clamp(0,w).toInt(),ys.reduce(math.max).ceil().clamp(0,h).toInt()];
}
