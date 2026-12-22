import 'dart:math' as math;
import 'dart:typed_data';
import 'photocraft_filters.dart';
import 'photocraft_styles.dart';
import 'photocraft_live_gradient.dart';

/// Source-normalized selection. Rasterized at the actual source resolution;
/// the same recipe is used for the preview and the saved result.
class PhotoEffectRecipe {
  const PhotoEffectRecipe({this.shape='all',this.points=const [],this.feather=0,this.invert=false,this.mode='tone',this.brightness=0,this.contrast=1,this.strength=1,this.stages=const [],this.radius=2,this.amount=50,this.threshold=0,this.mono=false,this.gaussian=false,this.styleColor=0x000000,this.styleSize=8,this.styleDistance=5,this.styleAngle=120,this.stylePosition='inside',this.maskDabs=const [],this.gradientTo=0xffffff,this.gradientShape='linear',this.gradientScale=1,this.gradientReverse=false,this.gradientX=0,this.gradientY=0,this.gradientEndOpacity=1,this.gradientColorStops=const [],this.gradientOpacityStops=const [],this.bevel=const PhotoBevelSettings()});
  final String shape,mode;
  final List<List<double>> points;
  final double feather,brightness,contrast,strength;
  final bool invert,mono,gaussian;
  final double radius,amount;
  final int threshold;
  final List<PhotoEffectRecipe> stages;
  final int styleColor,gradientTo;
  final String gradientShape;
  final double gradientScale,gradientX,gradientY,gradientEndOpacity;
  final bool gradientReverse;
  final List<List<double>> gradientColorStops,gradientOpacityStops;
  final double styleSize,styleDistance,styleAngle;
  final String stylePosition;
  final PhotoBevelSettings bevel;
  // x, y, radius (relative to short side), opacity, white/black value.
  final List<List<double>> maskDabs;
  static List<List<double>> readStops(dynamic value)=>(value as List? ?? []).map((v)=>(v as List).map((p)=>(p as num).toDouble()).toList()).toList();
  static PhotoBevelSettings readBevel(Map<String,dynamic> m){
    if(m['mode']=='bevel'){
      if(m['bevel'] is! Map)throw const FormatException('ベベル設定がありません');
      return PhotoBevelSettings.fromJson(Map<String,dynamic>.from(m['bevel'] as Map));
    }
    if(m['bevel']!=null)throw const FormatException('ベベル以外の効果にベベル設定があります');
    return const PhotoBevelSettings();
  }
  factory PhotoEffectRecipe.fromJson(Map<String,dynamic> m)=>PhotoEffectRecipe(shape:m['shape'] as String,points:(m['points'] as List).map((v)=>(v as List).map((p)=>(p as num).toDouble()).toList()).toList(),feather:(m['feather'] as num).toDouble(),invert:m['invert'] as bool,mode:m['mode'] as String,brightness:(m['brightness'] as num).toDouble(),contrast:(m['contrast'] as num).toDouble(),strength:(m['strength'] as num).toDouble(),radius:(m['radius'] as num? ?? 2).toDouble(),amount:(m['amount'] as num? ?? 50).toDouble(),threshold:(m['threshold'] as int? ?? 0),mono:m['mono']==true,gaussian:m['gaussian']==true,styleColor:m['styleColor'] as int? ?? 0,gradientTo:m['gradientTo'] as int? ?? 0xffffff,gradientShape:m['gradientShape'] as String? ?? 'linear',gradientScale:(m['gradientScale'] as num? ?? 1).toDouble(),gradientReverse:m['gradientReverse']==true,gradientX:(m['gradientX'] as num? ?? 0).toDouble(),gradientY:(m['gradientY'] as num? ?? 0).toDouble(),gradientEndOpacity:(m['gradientEndOpacity'] as num? ?? 1).toDouble(),gradientColorStops:readStops(m['gradientColorStops']),gradientOpacityStops:readStops(m['gradientOpacityStops']),styleSize:(m['styleSize'] as num? ?? 8).toDouble(),styleDistance:(m['styleDistance'] as num? ?? 5).toDouble(),styleAngle:(m['styleAngle'] as num? ?? 120).toDouble(),stylePosition:m['stylePosition'] as String? ?? 'inside',bevel:readBevel(m),maskDabs:(m['maskDabs'] as List? ?? []).map((v)=>(v as List).map((p)=>(p as num).toDouble()).toList()).toList(),stages:(m['stages'] as List? ?? []).map((v)=>PhotoEffectRecipe.fromJson(Map<String,dynamic>.from(v as Map))).toList());
  Map<String,dynamic> toJson()=>{'shape':shape,'points':points,'feather':feather,'invert':invert,'mode':mode,'brightness':brightness,'contrast':contrast,'strength':strength,'radius':radius,'amount':amount,'threshold':threshold,'mono':mono,'gaussian':gaussian,'styleColor':styleColor,if(photoGradientModes.contains(mode))...{'gradientTo':gradientTo,'gradientShape':gradientShape,'gradientScale':gradientScale,'gradientReverse':gradientReverse,'gradientX':gradientX,'gradientY':gradientY,'gradientEndOpacity':gradientEndOpacity,if(gradientColorStops.isNotEmpty)'gradientColorStops':gradientColorStops,if(gradientOpacityStops.isNotEmpty)'gradientOpacityStops':gradientOpacityStops},'styleSize':styleSize,'styleDistance':styleDistance,'styleAngle':styleAngle,'stylePosition':stylePosition,if(mode=='bevel')'bevel':bevel.toJson(),if(maskDabs.isNotEmpty)'maskDabs':maskDabs,if(stages.isNotEmpty)'stages':stages.map((r)=>r.toJson()).toList()};
  bool get valid {
    if(mode=='bevel'&&!bevel.valid)return false;
    if(!photoGradientStopsValid(gradientColorStops,opacity:false)||!photoGradientStopsValid(gradientOpacityStops,opacity:true)||(!photoGradientModes.contains(mode)&&(gradientColorStops.isNotEmpty||gradientOpacityStops.isNotEmpty)))return false;
    if(mode=='stack')return shape=='all'&&points.isEmpty&&maskDabs.isEmpty&&stages.isNotEmpty&&stages.length<=8&&stages.every((r)=>r.mode!='stack'&&r.valid);
    if(stages.isNotEmpty)return false;
    final count=switch(shape){'all'=>points.isEmpty,'rect'||'ellipse'=>points.length==2&&points.every((p)=>p.length==2)&&points[0][0]!=points[1][0]&&points[0][1]!=points[1][1],'lasso'=>points.length>=3&&points.length<=256,_=>false};
    bool range(double v,double lo,double hi)=>v.isFinite&&v>=lo&&v<=hi;
    return count&&points.every((p)=>p.length==2&&p.every((v)=>range(v,0,1)))&&range(feather,0,.1)&&range(brightness,-1,1)&&range(contrast,0,2)&&range(strength,0,1)&&['tone','mask','blur','sharpen','noise','average','boxBlur','motionBlur','median','minimum','maximum',...photoStyleModes,...photoGradientModes].contains(mode)&&gradientTo>=0&&gradientTo<=0xffffff&&photoGradientShapes.contains(gradientShape)&&range(gradientScale,.01,10)&&range(gradientX,-1,1)&&range(gradientY,-1,1)&&range(gradientEndOpacity,0,1)&&styleColor>=0&&styleColor<=0xffffff&&range(styleSize,1,64)&&range(styleDistance,0,64)&&range(styleAngle,0,360)&&['inside','outside','center'].contains(stylePosition)&&(maskDabs.isEmpty||mode=='mask'&&maskDabs.length<=2048&&maskDabs.every((d)=>d.length==5&&range(d[0],0,1)&&range(d[1],0,1)&&range(d[2],.001,.05)&&range(d[3],0,1)&&(d[4]==0||d[4]==1)))&&range(radius,.5,10)&&range(amount,0,100)&&threshold>=0&&threshold<=255;
  }
}

/// Even-odd scanline polygon and elliptical / rectangular marquee. Coverage
/// is an 8-bit mask, with a separable edge-clamped box feather. O(pixels +
/// rows * edges), rather than testing every polygon edge at each pixel.
Uint8List photoEffectCoverage(int w,int h,PhotoEffectRecipe recipe){
  if(w<1||h<1||w>8192||h>8192||w*h>32*1024*1024||!recipe.valid)throw const FormatException('選択範囲または画像寸法が不正です');
  var mask=Uint8List(w*h);
  if(recipe.shape=='all'){mask.fillRange(0,mask.length,255);}else{
    void span(int y,double a,double b){final x0=(a*w-.5).ceil().clamp(0,w).toInt(),x1=(b*w-.5).ceil().clamp(0,w).toInt();if(x1>x0)mask.fillRange(y*w+x0,y*w+x1,255);}
    final points=recipe.points;
    if(recipe.shape=='lasso'){
      for(var y=0;y<h;y++){
        final fy=(y+.5)/h,crossings=<double>[];
        for(var i=0;i<points.length;i++){
          final a=points[i],b=points[(i+1)%points.length];
          if((a[1]>fy)!=(b[1]>fy))crossings.add(a[0]+(fy-a[1])*(b[0]-a[0])/(b[1]-a[1]));
        }
        crossings.sort();for(var i=0;i+1<crossings.length;i+=2){span(y,crossings[i],crossings[i+1]);}
      }
    }else{
      final a=points[0],b=points[1],left=math.min(a[0],b[0]),right=math.max(a[0],b[0]),top=math.min(a[1],b[1]),bottom=math.max(a[1],b[1]);
      for(var y=0;y<h;y++){
        final fy=(y+.5)/h;if(fy<top||fy>=bottom)continue;
        if(recipe.shape=='rect'){span(y,left,right);}else{final cy=(top+bottom)/2,ry=(bottom-top)/2,cx=(left+right)/2,rx=(right-left)/2,dy=(fy-cy)/ry;final dx=rx*math.sqrt(math.max(0.0,1-dy*dy));span(y,cx-dx,cx+dx);}
      }
    }
  }
  final r=(recipe.feather*math.min(w,h)).round();
  if(r>0){
    final tmp=Uint8List(mask.length),out=Uint8List(mask.length),den=2*r+1;
    for(var y=0;y<h;y++){
      final row=y*w;int sum=0;for(var k=-r;k<=r;k++){sum+=mask[row+k.clamp(0,w-1).toInt()];}
      for(var x=0;x<w;x++){
        tmp[row+x]=(sum+den~/2)~/den;
        sum+=mask[row+(x+r+1).clamp(0,w-1).toInt()]-mask[row+(x-r).clamp(0,w-1).toInt()];
      }
    }
    for(var x=0;x<w;x++){
      int sum=0;for(var k=-r;k<=r;k++){sum+=tmp[k.clamp(0,h-1).toInt()*w+x];}
      for(var y=0;y<h;y++){
        out[y*w+x]=(sum+den~/2)~/den;
        sum+=tmp[(y+r+1).clamp(0,h-1).toInt()*w+x]-tmp[(y-r).clamp(0,h-1).toInt()*w+x];
      }
    }
    mask=out;
  }
  if(recipe.invert){for(var i=0;i<mask.length;i++){mask[i]=255-mask[i];}}
  if(recipe.maskDabs.isNotEmpty){
    var budget=0;
    for(final d in recipe.maskDabs){
      final cx=d[0]*w,cy=d[1]*h,r=d[2]*math.min(w,h);
      final x0=math.max(0,(cx-r).floor()),x1=math.min(w,(cx+r).ceil()),y0=math.max(0,(cy-r).floor()),y1=math.min(h,(cy+r).ceil());
      budget+=(x1-x0)*(y1-y0);if(budget>128*1024*1024)throw StateError('マスクブラシの処理量上限です');
      for(var y=y0;y<y1;y++){for(var x=x0;x<x1;x++){
        final distance=math.sqrt(math.pow(x+.5-cx,2)+math.pow(y+.5-cy,2));
        final weight=(2*(1-distance/r)).clamp(0.0,1.0)*d[3];final i=y*w+x;
        mask[i]=(mask[i]+(255*d[4]-mask[i])*weight).round();
      }}
    }
  }
  return mask;
}
/// RGBA8 straight alpha. Tone mixes RGB only; the mask multiplies existing
/// alpha instead of replacing it. No mutation of the original file.
Uint8List photoEffectPixels(Uint8List raw,int w,int h,PhotoEffectRecipe recipe,{double scale=1}){
  if(w<1||h<1||w>8192||h>8192||w*h>32*1024*1024||raw.length!=w*h*4||!recipe.valid)throw const FormatException('RGBA画素サイズまたは効果が不正');
  if(recipe.mode=='stack'){var result=raw;for(final stage in recipe.stages){result=photoEffectPixels(result,w,h,stage,scale:scale);}return result;}
  if(photoGradientModes.contains(recipe.mode)){return photoGradientPixels(raw,w,h,photoEffectCoverage(w,h,recipe),overlay:recipe.mode=='gradientOverlay',from:recipe.styleColor,to:recipe.gradientTo,shape:recipe.gradientShape,angle:recipe.styleAngle,scale:recipe.gradientScale,reverse:recipe.gradientReverse,offsetX:recipe.gradientX,offsetY:recipe.gradientY,endOpacity:recipe.gradientEndOpacity,strength:recipe.strength,colorStops:recipe.gradientColorStops,opacityStops:recipe.gradientOpacityStops);}
  if(recipe.mode=='bevel')return photoInnerBevelPixels(raw,w,h,photoEffectCoverage(w,h,recipe),size:recipe.styleSize,angle:recipe.styleAngle,strength:recipe.strength,settings:recipe.bevel,scale:scale);
  if(photoStyleModes.contains(recipe.mode)){return photoStylePixels(raw,w,h,photoEffectCoverage(w,h,recipe),mode:recipe.mode,color:recipe.styleColor,size:recipe.styleSize*scale,distance:recipe.styleDistance*scale,angle:recipe.styleAngle,position:recipe.stylePosition,strength:recipe.strength);}
  if(['blur','sharpen','noise','average','boxBlur','motionBlur','median','minimum','maximum'].contains(recipe.mode)){return photoFilterPixels(raw,w,h,photoEffectCoverage(w,h,recipe),mode:recipe.mode,radius:recipe.radius*scale,amount:recipe.amount,angle:recipe.styleAngle,threshold:recipe.threshold,strength:recipe.strength,mono:recipe.mono,gaussian:recipe.gaussian);}
  final mask=photoEffectCoverage(w,h,recipe),out=Uint8List.fromList(raw);
  final lut=List.generate(256,(v)=>((v-128)*recipe.contrast+128+255*recipe.brightness).round().clamp(0,255).toInt());
  for(var p=0;p<mask.length;p++){
    final i=p*4,coverage=mask[p]/255;
    if(recipe.mode=='mask'){out[i+3]=(raw[i+3]*(1-recipe.strength*(1-coverage))).round();}
    else{final weight=coverage*recipe.strength;for(var c=0;c<3;c++){final v=raw[i+c];out[i+c]=(v+(lut[v]-v)*weight).round();}}
  }
  return out;
}

/// Paint the first raster mask without changing other effects or their order.
/// An absent mask starts white; no destructive pixel edits are performed.
PhotoEffectRecipe photoMaskWithDabs(PhotoEffectRecipe? original,List<List<double>> dabs){
  if(dabs.isEmpty)throw const FormatException('マスクの筆跡がありません');
  if(original!=null&&!original.valid)throw const FormatException('マスクの効果データが不正です');
  final stages=<PhotoEffectRecipe>[if(original!=null)...(original.mode=='stack'?original.stages:[original])];
  var index=stages.indexWhere((r)=>r.mode=='mask');
  if(index<0){if(stages.length>=8)throw StateError('効果数の上限です');index=stages.length;stages.add(const PhotoEffectRecipe(mode:'mask'));}
  final old=stages[index];
  final next=PhotoEffectRecipe.fromJson({...old.toJson(),'maskDabs':[...old.maskDabs,...dabs]});
  if(!next.valid)throw StateError('マスクの記録点または設定の上限です');
  stages[index]=next;
  return PhotoEffectRecipe(mode:'stack',stages:stages);
}
PhotoEffectRecipe? photoFirstMask(PhotoEffectRecipe? recipe){
  if(recipe==null)return null;
  if(recipe.mode=='mask')return recipe;
  for(final stage in recipe.stages){if(stage.mode=='mask')return stage;}
  return null;
}

/// Mask-specific menu operations. Preserve all non-mask stages and their order.
/// A 0/1 mask can be toggled without losing intermediate density settings.
PhotoEffectRecipe? photoChangeFirstMask(PhotoEffectRecipe recipe,{required bool remove}){
  if(!recipe.valid)throw const FormatException('効果データが不正です');
  final stages=<PhotoEffectRecipe>[...(recipe.mode=='stack'?recipe.stages:[recipe])];
  final index=stages.indexWhere((r)=>r.mode=='mask');
  if(index<0)throw StateError('マスクがありません');
  if(remove){stages.removeAt(index);}else{
    final old=stages[index];if(old.strength!=0&&old.strength!=1)throw StateError('マスクの強さを変更せずに切り替えることはできません');
    stages[index]=PhotoEffectRecipe.fromJson({...old.toJson(),'strength':1.0-old.strength});
  }
  return stages.isEmpty?null:PhotoEffectRecipe(mode:'stack',stages:stages);
}
