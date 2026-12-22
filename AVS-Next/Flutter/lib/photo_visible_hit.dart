import 'dart:ui';

/// The compositor uses clamped bilinear interpolation at pixel centres. Match
/// that footprint instead of selecting a nearest texel across a transparent edge.
double photoSampleAlpha(Offset point, int width, int height, int Function(int,int) at) {
  if(width<=0||height<=0||!point.dx.isFinite||!point.dy.isFinite||
      point.dx<0||point.dy<0||point.dx>=width||point.dy>=height)return 0;
  final x=point.dx-.5,y=point.dy-.5,x0=x.floor(),y0=y.floor(),fx=x-x0,fy=y-y0;
  int sample(int i,int j)=>at(i.clamp(0,width-1).toInt(),j.clamp(0,height-1).toInt());
  final a=sample(x0,y0)*(1-fx)+sample(x0+1,y0)*fx;
  final b=sample(x0,y0+1)*(1-fx)+sample(x0+1,y0+1)*fx;
  return (a*(1-fy)+b*fy)/255;
}

/// A clipping scope is always last and its ID is the base placement ID.
/// The base itself is not clipped. Unknown/malformed bases are not guessed.
String? photoCompositeClipBase(String id, Object? scopes){
  if(scopes is! List||scopes.isEmpty)return null;
  final last=scopes.last;
  if(last is! Map||last['clipping']!=true)return null;
  final base=last['id'];
  if(base is! String||base.isEmpty)throw StateError('クリッピングベースが不正です');
  return base==id?null:base;
}

/// Source-atop preserves base alpha: a member can contribute only where both
/// its own source and its base have coverage. Never use the accumulated alpha
/// of unrelated lower layers, or a sibling sharing the same asset path.
bool photoVisibleClippedHit({required bool sourceHit,required String? baseId,
    required bool Function(String) baseHit})=>sourceHit&&(baseId==null||baseHit(baseId));
