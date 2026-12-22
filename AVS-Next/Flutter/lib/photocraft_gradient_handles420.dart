import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'photocraft_effect.dart';
import 'photocraft_live_gradient.dart';

/// Linear gradient handles in the source rectangle's logical coordinates.
/// The existing stored angle, scale and normalized center remain canonical.
PhotoEffectRecipe? photoLinearGradient420(PhotoEffectRecipe? recipe) {
  final stages=recipe==null?<PhotoEffectRecipe>[]:recipe.mode=='stack'?recipe.stages:[recipe];
  return stages.where((r)=>r.mode=='gradientFill'&&r.gradientShape=='linear'&&r.shape=='all'&&!r.invert).firstOrNull;
}
List<Offset> photoGradientHandles420(PhotoEffectRecipe r,Rect b){
  final rad=r.styleAngle*math.pi/180,axis=Offset(math.cos(rad),-math.sin(rad));
  final chord=math.min(b.width/math.max(axis.dx.abs(),1e-6),b.height/math.max(axis.dy.abs(),1e-6));
  final center=b.center+Offset(r.gradientX*b.width,r.gradientY*b.height),half=axis*(chord*r.gradientScale/2);
  return [center-half,center+half];
}
PhotoEffectRecipe photoGradientLine420(PhotoEffectRecipe root,Rect bounds,Offset a,Offset b){
  final old=photoLinearGradient420(root);
  if(old==null||bounds.isEmpty||(b-a).distance<.001)return root;
  final d=b-a,axis=d/d.distance,center=(a+b)/2;
  final chord=math.min(bounds.width/math.max(axis.dx.abs(),1e-6),bounds.height/math.max(axis.dy.abs(),1e-6));
  final updated=PhotoEffectRecipe.fromJson({...old.toJson(),
    'styleAngle':(-math.atan2(d.dy,d.dx)*180/math.pi)%360,
    'gradientScale':(d.distance/chord).clamp(.01,10.0).toDouble(),
    'gradientX':((center.dx-bounds.center.dx)/bounds.width).clamp(-1.0,1.0).toDouble(),
    'gradientY':((center.dy-bounds.center.dy)/bounds.height).clamp(-1.0,1.0).toDouble()});
  if(root.mode!='stack')return updated;
  return PhotoEffectRecipe.fromJson({...root.toJson(),'stages':[for(final stage in root.stages)(identical(stage,old)?updated:stage).toJson()]});
}

/// All classic fill geometries. Keep the original linear API for old callers/tests.
PhotoEffectRecipe? photoLiveGradient422(PhotoEffectRecipe? root){
  final stages=root==null?<PhotoEffectRecipe>[]:root.mode=='stack'?root.stages:[root];
  return stages.where((r)=>r.mode=='gradientFill'&&photoGradientShapes.contains(r.gradientShape)&&r.shape=='all'&&!r.invert&&r.valid).firstOrNull;
}

double photoGradientReach422(String shape,Rect bounds,Offset axis){
  final chord=math.min(bounds.width/math.max(axis.dx.abs(),1e-6),bounds.height/math.max(axis.dy.abs(),1e-6));
  if(shape=='linear')return chord;
  if(shape=='reflected')return chord/2;
  return math.sqrt(math.pow(bounds.width*axis.dx,2)+math.pow(bounds.height*axis.dy,2))/2;
}
List<Offset> photoLiveHandles422(PhotoEffectRecipe r,Rect bounds){
  if(r.gradientShape=='linear')return photoGradientHandles420(r,bounds);
  final angle=r.styleAngle*math.pi/180,axis=Offset(math.cos(angle),-math.sin(angle));
  final center=bounds.center+Offset(r.gradientX*bounds.width,r.gradientY*bounds.height);
  return [center,center+axis*(photoGradientReach422(r.gradientShape,bounds,axis)*r.gradientScale)];
}
PhotoEffectRecipe _replaceGradient422(PhotoEffectRecipe root,PhotoEffectRecipe old,PhotoEffectRecipe updated){
  if(!updated.valid)return root;
  if(root.mode!='stack')return updated;
  final next=PhotoEffectRecipe.fromJson({...root.toJson(),'stages':[for(final stage in root.stages)(identical(stage,old)?updated:stage).toJson()]});
  return next.valid?next:root;
}
PhotoEffectRecipe photoGradientLine422(PhotoEffectRecipe root,Rect bounds,Offset a,Offset b){
  final old=photoLiveGradient422(root),d=b-a;
  if(old==null||bounds.isEmpty||!a.isFinite||!b.isFinite||d.distance<.001)return root;
  // Use the exact stage selected by the live tool, even when another gradient follows it.
  final axis=d/d.distance,center=old.gradientShape=='linear'?(a+b)/2:a;
  final reach=photoGradientReach422(old.gradientShape,bounds,axis);
  if(!reach.isFinite||reach<=0)return root;
  final updated=PhotoEffectRecipe.fromJson({...old.toJson(),
    'styleAngle':(-math.atan2(d.dy,d.dx)*180/math.pi)%360,
    'gradientScale':(d.distance/reach).clamp(.01,10.0).toDouble(),
    'gradientX':((center.dx-bounds.center.dx)/bounds.width).clamp(-1.0,1.0).toDouble(),
    'gradientY':((center.dy-bounds.center.dy)/bounds.height).clamp(-1.0,1.0).toDouble()});
  return _replaceGradient422(root,old,updated);
}
/// Shape outline in source coordinates; caller applies the same pose as the image.
Path? photoGradientOutline422(String shape,List<Offset> line){
  if(line.length!=2)return null;
  final a=line[0],d=line[1]-a,n=Offset(-d.dy,d.dx);
  if(d.distanceSquared<1e-8)return null;
  if(shape=='radial'||shape=='angle')return Path()..addOval(Rect.fromCircle(center:a,radius:d.distance));
  if(shape=='diamond')return Path()..addPolygon([a+d,a+n,a-d,a-n],true);
  if(shape=='reflected')return Path()..moveTo(a.dx-d.dx,a.dy-d.dy)..lineTo(a.dx,a.dy);
  return null;
}

class PhotoGradientStop422{
  const PhotoGradientStop422(this.index,this.alpha,this.location,this.color);
  final int index;
  final bool alpha;
  final double location;
  final Color color;
}
/// Split opacity/color rows, including the angle ramp's circular tracks.
List<PhotoGradientStop422> photoGradientStops422(PhotoEffectRecipe r){
  final ramp=PhotoGradientRamp(r.styleColor,r.gradientTo,r.gradientEndOpacity,r.gradientColorStops,r.gradientOpacityStops);
  return [for(var i=0;i<ramp.colors.length;i++)PhotoGradientStop422(i,false,r.gradientReverse?1-ramp.colors[i][0]:ramp.colors[i][0],Color(0xff000000|ramp.colors[i][1].toInt())),
    for(var i=0;i<ramp.opacities.length;i++)PhotoGradientStop422(i,true,r.gradientReverse?1-ramp.opacities[i][0]:ramp.opacities[i][0],Color.fromARGB(255,(ramp.opacities[i][1]*255).round(),(ramp.opacities[i][1]*255).round(),(ramp.opacities[i][1]*255).round()))];
}
Offset photoGradientStopPoint422(PhotoGradientStop422 stop,List<Offset> guide,double unit){
  final d=guide[1]-guide[0],n=Offset(-d.dy,d.dx)/math.max(d.distance,1e-9);
  return guide[0]+d*stop.location+n*(stop.alpha?-20*unit:20*unit);
}
/// Keep adjacent stops ordered, preserve the other row and all other stages.
PhotoEffectRecipe photoGradientMoveStop422(PhotoEffectRecipe root,PhotoGradientStop422 stop,double delta){
  final old=photoLiveGradient422(root);
  if(old==null||!delta.isFinite||delta.abs()<1e-12)return root;
  final ramp=PhotoGradientRamp(old.styleColor,old.gradientTo,old.gradientEndOpacity,old.gradientColorStops,old.gradientOpacityStops);
  final row=[for(final s in stop.alpha?ramp.opacities:ramp.colors)List<double>.of(s)],i=stop.index;
  if(i<0||i>=row.length)return root;
  final x=row[i][0],lo=i==0?0.0:row[i-1][0]+math.min(.00001,(x-row[i-1][0])/2),hi=i==row.length-1?1.0:row[i+1][0]-math.min(.00001,(row[i+1][0]-x)/2);
  final next=(x+(old.gradientReverse?-delta:delta)).clamp(lo,hi).toDouble();
  if(next==x)return root;
  row[i][0]=next;
  final updated=PhotoEffectRecipe.fromJson({...old.toJson(),(stop.alpha?'gradientOpacityStops':'gradientColorStops'):row});
  return _replaceGradient422(root,old,updated);
}

/// Canvas edits share the existing split ramp format. A new stop samples the
/// current ramp; never interpolate a packed RGB integer as a scalar.
PhotoEffectRecipe photoGradientInsert425(PhotoEffectRecipe root,bool alpha,double displayed){
  final old=photoLiveGradient422(root);
  if(old==null||!displayed.isFinite||displayed<0||displayed>1)return root;
  final ramp=PhotoGradientRamp(old.styleColor,old.gradientTo,old.gradientEndOpacity,old.gradientColorStops,old.gradientOpacityStops);
  final row=[for(final s in alpha?ramp.opacities:ramp.colors)List<double>.of(s)];
  final t=old.gradientReverse?1-displayed:displayed;
  if(row.length>=16||row.any((s)=>(s[0]-t).abs()<.00001))return root;
  final value=alpha?ramp.opacity(t):ramp.rgb(t).toDouble();
  var at=row.indexWhere((s)=>s[0]>t);if(at<0)at=row.length;
  row.insert(at,[t,value]);
  return _replaceGradient422(root,old,PhotoEffectRecipe.fromJson({...old.toJson(),(alpha?'gradientOpacityStops':'gradientColorStops'):row}));
}

/// Refuse stale marker indices and keep a minimum of two stops per row.
PhotoEffectRecipe photoGradientEdit425(PhotoEffectRecipe root,PhotoGradientStop422 stop,{bool remove=false,double? value}){
  final old=photoLiveGradient422(root);
  if(old==null)return root;
  final ramp=PhotoGradientRamp(old.styleColor,old.gradientTo,old.gradientEndOpacity,old.gradientColorStops,old.gradientOpacityStops);
  final row=[for(final s in stop.alpha?ramp.opacities:ramp.colors)List<double>.of(s)],i=stop.index;
  if(i<0||i>=row.length||(row[i][0]-(old.gradientReverse?1-stop.location:stop.location)).abs()>1e-8)return root;
  if(remove){if(row.length<=2)return root;row.removeAt(i);}
  else{if(value==null||!value.isFinite||value<0||value>(stop.alpha?1:0xffffff)||(!stop.alpha&&value!=value.truncateToDouble())||value==row[i][1])return root;row[i][1]=value;}
  return _replaceGradient422(root,old,PhotoEffectRecipe.fromJson({...old.toJson(),(stop.alpha?'gradientOpacityStops':'gradientColorStops'):row}));
}

/// Project onto the displayed line, including the two parallel stop rows.
double? photoGradientTrack425(Offset p,List<Offset> guide,double unit,{int row=0}){
  if(guide.length!=2||!p.isFinite||!unit.isFinite||unit<=0)return null;
  final d=guide[1]-guide[0];if(d.distanceSquared<1e-8)return null;
  final n=Offset(-d.dy,d.dx)/d.distance,q=p-guide[0]-n*(row*20*unit);
  final t=(q.dx*d.dx+q.dy*d.dy)/d.distanceSquared;
  if(t<0||t>1||(q-d*t).distance>8*unit)return null;
  return t;
}

/// Clockwise angle positions match PhotoGradientSampler's screen-coordinate convention.
Offset photoAngleAnchor427(List<Offset> guide,double t,double radial){
  final d=guide[1]-guide[0],angle=math.atan2(d.dy,d.dx)+t*2*math.pi;
  return guide[0]+Offset(math.cos(angle),math.sin(angle))*math.max(.001,d.distance+radial);
}
double photoAngleLocation427(Offset p,List<Offset> guide){
  final d=guide[1]-guide[0],q=p-guide[0];
  return ((math.atan2(q.dy,q.dx)-math.atan2(d.dy,d.dx))/(2*math.pi))%1.0;
}
double photoAngleDelta427(Offset start,Offset end,List<Offset> guide){
  final a=photoAngleLocation427(start,guide),b=photoAngleLocation427(end,guide);
  return (b-a+.5)%1.0-.5;
}
Offset photoAngleStopPoint427(PhotoGradientStop422 stop,List<Offset> guide,double unit){
  final radius=math.max(.001,(guide[1]-guide[0]).distance);
  final gap=math.min(20*unit,radius*.35);
  // Separate 0 and 100 percent endpoints at the seam without wrapping values.
  final seam=stop.location==1?math.min(12*unit,gap*.6):0.0;
  return photoAngleAnchor427(guide,stop.location,(stop.alpha?-gap:gap)+seam);
}
double? photoAngleTrack427(Offset p,List<Offset> guide,double unit,{required int row}){
  if(guide.length!=2||!p.isFinite||!unit.isFinite||unit<=0)return null;
  final radius=(guide[1]-guide[0]).distance;if(radius<1e-6)return null;
  final gap=math.min(20*unit,radius*.35);
  if(((p-guide[0]).distance-(radius+row*gap)).abs()>math.min(8*unit,gap*.4))return null;
  return photoAngleLocation427(p,guide);
}
