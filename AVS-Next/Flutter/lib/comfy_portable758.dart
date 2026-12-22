import 'dart:convert';
import 'dart:io' show zlib;
import 'dart:math' as math;
import 'dart:typed_data';
import 'comfy_porter_duff794.dart';

const _portableTypes758={
  'PorterDuffImageComposite',
  'JoinImageWithAlpha','SplitImageWithAlpha','ImagePadForOutpaint',
  'ImageToMask','ImageColorToMask','CropMask','MaskComposite','SolidMask','InvertMask','ThresholdMask','GrowMask','FeatherMask','MaskToImage','ImageCompositeMasked',
  'AVSLoadImage','LoadImage','EmptyImage','ImageInvert','AVSBlendSolidImages',
  'PrimitiveBoundingBox','ImageCrop','ImageCropV2','PreviewImage','MaskPreview','SaveImage','ImageScale','ImageScaleBy','ImageRotate','ImageFlip','ImageStitch',
};
const comfyOrientationChoices777={
  'PorterDuffImageComposite':{'mode':porterDuffModes794},
  'MaskComposite':{'operation':['multiply','add','subtract','and','or','xor']},
  'ImageToMask':{'channel':['red','green','blue','alpha']},
  'ImageStitch':{'direction':['right','down','left','up'],'spacing_color':['white','black','red','green','blue']},
  'ImageRotate':{'rotation':['none','90 degrees','180 degrees','270 degrees']},
  'ImageFlip':{'flip_method':['x-axis: vertically','y-axis: horizontally']},
};
const _scaleTypes763={'ImageScale','ImageScaleBy'};
const _scaleModes763={'nearest-exact','bilinear','area'};
bool portableComfyGraph758(Object? graph)=>graph is Map&&graph.isNotEmpty&&graph.values.every((node){
  if(node is! Map||!_portableTypes758.contains(node['class_type']))return false;
  final p=node['inputs'];
  if(node['class_type']=='ImageCompositeMasked'&&(p is! Map||p['resize_source'] is! bool))return false;
  final options=comfyOrientationChoices777[node['class_type']];
  if(options!=null){
    if(p is! Map||!options.entries.every((e)=>e.value.contains(p[e.key])))return false;
    if(node['class_type']=='ImageStitch')return p['match_image_size'] is bool&&
      (p['match_image_size']==false||p['image2']==null);
    return true;
  }
  if(!_scaleTypes763.contains(node['class_type']))return true;
  return p is Map&&_scaleModes763.contains(p['upscale_method']);
});
bool portableComfyText758(String text){
  try{final raw=jsonDecode(text);return portableComfyGraph758(raw is Map&&raw.length==1&&raw.containsKey('prompt')?raw['prompt']:raw);}
  catch(_){return false;}
}

class _Rgb758{
  _Rgb758(this.w,this.h,this._pixels,[this.alpha790,this.rgb805]);
  final int w,h;
  Uint8List? _pixels;
  final Float32List? rgb805;
  Uint8List get pixels {
    final bytes=_pixels;
    if(bytes!=null)return bytes;
    final precise=rgb805!;
    final rgb=Uint8List(precise.length);
    for(var i=0;i<precise.length;i++){rgb[i]=precise[i].round().clamp(0,255);}
    return _pixels=rgb;
  }
  final Float32List? alpha790;
}
class _Mask788{
  _Mask788(this.w,this.h,this.weights);
  final int w,h;
  final Float32List weights;
}
class _Box758{
  _Box758(this.x,this.y,this.w,this.h);
  final int x,y,w,h;
}

Never _invalid758(String reason)=>throw FormatException(reason);

/// A bounded, file-free subset. Other ComfyUI graphs keep their existing
/// Python/tensor adapters. All selected files are decoded by the shared GUI.
Map<String,dynamic> runPortableComfy758(Map<String,dynamic> request){
  final graph=request['workflow'],images=request['images'];
  if(request.length!=3||request['op']!='portable_graph758'||graph is! Map||!portableComfyGraph758(graph)||
      images is! Map||graph.length>16||images.length>4){
    _invalid758('共通画像ノードの形式・個数が不正です');
  }
  for(final entry in graph.entries){
    final id=entry.key,node=entry.value;
    if(id is! String||!RegExp(r'^[A-Za-z0-9_:-]{1,64}$').hasMatch(id)||
        node is! Map||node['inputs'] is! Map||node.keys.any((k)=>!{'class_type','inputs','_meta'}.contains(k))||
        (node.containsKey('_meta')&&node['_meta'] is! Map)){
      _invalid758('共通画像ノードの識別子・入力が不正です');
    }
  }
  final loaded={for(final e in graph.entries)if({'LoadImage','AVSLoadImage'}.contains(e.value['class_type']))e.key};
  if(images.length!=loaded.length||images.keys.any((k)=>!loaded.contains(k)))_invalid758('入力画像の選択が一致しません');
  final sinks=graph.keys.where((k)=>{'PreviewImage','MaskPreview','SaveImage'}.contains(graph[k]['class_type'])).cast<String>().toList()..sort();
  if(sinks.isEmpty||sinks.length>4)_invalid758('プレビューまたは画像保存ノードが1〜4個必要です');
  final seen=<String,Object>{},visiting=<String>{},usedSinks=<String>{};
  const pixels=1024*1024;
  var work=0,readPixels=0,outPixels=0;
  int integer(Object? value,int min,int max){
    if(value is! int||value<min||value>max)_invalid758('画像ノードの整数値が範囲外です');
    return value;
  }
  void exact(Map input,Set<String> fields){
    if(input.length!=fields.length||input.keys.any((k)=>!fields.contains(k)))_invalid758('画像ノードの入力欄が一致しません');
  }
  void charge788(int w,int h){
    work+=w*h;if(work>8*pixels)_invalid758('画像グラフの処理画素上限を超えました');
  }
  Uint8List reserve(int w,int h){charge788(w,h);return Uint8List(w*h*3);}
  Float32List maskWeights788(int w,int h){charge788(w,h);return Float32List(w*h);}
  double fraction788(Object? value){
    if(value is! num||!value.isFinite||value<0||value>1)_invalid758('マスク値は0～1で指定してください');
    return value.toDouble();
  }
  List<(int,int,double)> axis788(int src,int dst)=>List.generate(dst,(i){
    final v=((i+.5)*src/dst-.5).clamp(0.0,(src-1).toDouble());
    final a=v.floor();return (a,math.min(a+1,src-1),v-a);
  });
  double sample788(List<num> source,int stride,int channels,int channel,(int,int,double) x,(int,int,double) y){
    final (x0,x1,fx)=x;final(y0,y1,fy)=y;
    double row(int r)=>source[(r*stride+x0)*channels+channel]*(1-fx)+source[(r*stride+x1)*channels+channel]*fx;
    return row(y0)*(1-fy)+row(y1)*fy;
  }
  // Match the desktop RGB worker's Python ties-to-even geometry, independent
  // of per-platform image codecs. The sampling path is entirely integer RGB.
  int even763(double v){final lower=v.floor(),f=v-lower;return f>.5||(f==.5&&lower.isOdd)?lower+1:lower;}
  _Rgb758 resize763(_Rgb758 src,Map p,bool by){
    final method=p['upscale_method'];
    if(!_scaleModes763.contains(method))_invalid758('未対応の画像補間方式です');
    final crop=by?'disabled':p['crop'];
    if(!{'disabled','center'}.contains(crop))_invalid758('画像の切り抜き方式が不正です');
    var w=0,h=0;
    if(by){
      final factor=p['scale_by'];
      if(factor is! num||!factor.isFinite||factor<.01||factor>8)_invalid758('拡大率は0.01〜8です');
      w=even763(src.w*factor.toDouble());h=even763(src.h*factor.toDouble());
    }else{
      w=integer(p['width'],0,1024);h=integer(p['height'],0,1024);
      if(w==0&&h==0)return src;
      if(w==0){w=math.max(1,even763(src.w*h/src.h));}
      if(h==0){h=math.max(1,even763(src.h*w/src.w));}
    }
    integer(w,1,1024);integer(h,1,1024);
    var x=0,y=0;
    if(crop=='center'){
      if(src.w*h>w*src.h){x=even763((src.w-src.h*w/h)/2);}
      else if(src.w*h<w*src.h){y=even763((src.h-src.w*h/w)/2);}
    }
    final cw=src.w-2*x,ch=src.h-2*y;
    if(cw<1||ch<1)_invalid758('中央切り抜きの結果が空です');
    if((w,h,cw,ch)==(src.w,src.h,src.w,src.h))return src;
    final prior=src.rgb805;
    if(method=='area'||prior!=null){
      charge788(w,h);
      final rgb=Float32List(w*h*3);
      double at(int i)=>prior?[i]??src.pixels[i].toDouble();
      if(method=='area'){
        // Keep adaptive-bin means in float32 byte units, not 8-bit pixels.
        // Float64 sums preserve fractional data even across large images.
        charge788(cw,ch);
        final stride=cw+1;
        final sums=Float64List(stride*(ch+1));
        for(var k=0;k<3;k++){
          for(var j=1;j<=ch;j++){
            var row=0.0;
            for(var i=1;i<=cw;i++){
              row+=at(((y+j-1)*src.w+x+i-1)*3+k);
              sums[j*stride+i]=row+sums[(j-1)*stride+i];
            }
          }
          for(var j=0;j<h;j++){
            final y0=j*ch~/h,y1=((j+1)*ch+h-1)~/h;
            for(var i=0;i<w;i++){
              final x0=i*cw~/w,x1=((i+1)*cw+w-1)~/w;
              final n=(x1-x0)*(y1-y0);
              final s=sums[y1*stride+x1]-sums[y0*stride+x1]-sums[y1*stride+x0]+sums[y0*stride+x0];
              rgb[(j*w+i)*3+k]=(s/n).clamp(0.0,255.0);
            }
          }
        }
      }else if(method=='nearest-exact'){
        for(var j=0,out=0;j<h;j++){
          final sy=y+(2*j+1)*ch~/(2*h);
          for(var i=0;i<w;i++,out+=3){
            final sx=x+(2*i+1)*cw~/(2*w),index=(sy*src.w+sx)*3;
            rgb.setRange(out,out+3,prior!,index);
          }
        }
      }else{
        final xs=axis788(cw,w),ys=axis788(ch,h);
        var out=0;
        for(final (ya,yb,fy) in ys){for(final (xa,xb,fx) in xs){
          final a=((y+ya)*src.w+x+xa)*3,b=((y+ya)*src.w+x+xb)*3;
          final c=((y+yb)*src.w+x+xa)*3,d=((y+yb)*src.w+x+xb)*3;
          for(var k=0;k<3;k++){
            rgb[out++]=((at(a+k)*(1-fx)+at(b+k)*fx)*(1-fy)+(at(c+k)*(1-fx)+at(d+k)*fx)*fy).clamp(0.0,255.0);
          }
        }}
      }
      return _Rgb758(w,h,null,null,rgb);
    }
    final pixels=reserve(w,h);
    if(method=='nearest-exact'){
      for(var j=0,at=0;j<h;j++){
        final sy=y+(2*j+1)*ch~/(2*h);
        for(var i=0;i<w;i++,at+=3){
          final sx=x+(2*i+1)*cw~/(2*w),index=(sy*src.w+sx)*3;
          pixels.setRange(at,at+3,src.pixels,index);
        }
      }
    }else{
      List<(int,int,int,int)> weights(int a,int b,int offset){
        final d=2*b;
        return List.generate(b,(i){
          final z=((2*i+1)*a-b).clamp(0,(a-1)*d),base=z~/d,f=z%d;
          return (offset+base,offset+math.min(base+1,a-1),d-f,f);
        });
      }
      final xs=weights(cw,w,x),ys=weights(ch,h,y),den=4*w*h;
      var out=0;
      for(final (ya,yb,wa,wb) in ys){for(final (xa,xb,wx,wy) in xs){
        final a=(ya*src.w+xa)*3,b=(ya*src.w+xb)*3,c=(yb*src.w+xa)*3,d=(yb*src.w+xb)*3;
        for(var k=0;k<3;k++){
          pixels[out++]=((src.pixels[a+k]*wx+src.pixels[b+k]*wy)*wa+
            (src.pixels[c+k]*wx+src.pixels[d+k]*wy)*wb+den~/2)~/den;
        }
      }}
    }
    return _Rgb758(w,h,pixels);
  }
  final loadMasks789=<String,_Mask788>{};
  int digit789(int c){
    if(c>=48&&c<=57)return c-48;if(c>=97&&c<=102)return c-87;
    _invalid758('Invalid hexadecimal image payload');
  }
  late Object Function(String) read;
  T input<T extends Object>(Object? value,{bool alphaImage790=false}){
    if(value is! List||value.length!=2||value.first is! String||value[1] is! int||
        !graph.containsKey(value.first))_invalid758('Invalid image node link');
    final id=value.first as String,port=value[1] as int;
    if(port!=0&&(port!=1||!{'LoadImage','SplitImageWithAlpha','PorterDuffImageComposite','ImagePadForOutpaint'}.contains(graph[id]['class_type'])))_invalid758('Invalid image output port');
    final Object item;
    final visited=read(id);
    if(port==1){
      final img=visited as _Rgb758;
      item=loadMasks789.putIfAbsent(id,(){
        if(graph[id]['class_type']!='LoadImage')throw StateError('Missing computed image mask');
        final data=images[id] as Map,alpha=data['alpha_hex'] as String?;
        // ComfyUI uses 64x64 zero MASK if no real alpha channel is present.
        if(alpha==null)return _Mask788(64,64,maskWeights788(64,64));
        final mask=maskWeights788(img.w,img.h);
        for(var i=0;i<mask.length;i++){
          final alphaByte=(digit789(alpha.codeUnitAt(i*2))<<4)|digit789(alpha.codeUnitAt(i*2+1));
          mask[i]=(255-alphaByte)/255;
        }
        return _Mask788(img.w,img.h,mask);
      });
    }else{item=visited;}
    if(item is! T)_invalid758('画像と切り抜き範囲の接続型が一致しません');
    if(item is _Rgb758&&item.alpha790!=null&&!alphaImage790)_invalid758('RGBA image must be saved or split before an RGB-only node');
    return item;
  }
  _Box758 box(Map p)=>_Box758(integer(p['x'],0,16384),integer(p['y'],0,16384),integer(p['width'],1,16384),integer(p['height'],1,16384));
  read=(String id){
    if(seen.containsKey(id))return seen[id]!;
    if(!visiting.add(id))_invalid758('ワークフローに循環があります');
    final n=graph[id] as Map,p=n['inputs'] as Map,t=n['class_type'];
    final Object result;
    switch(t){
      case 'PrimitiveBoundingBox':
        exact(p,{'x','y','width','height'});result=box(p);
      case 'LoadImage':
      case 'AVSLoadImage':
        exact(p,t=='LoadImage'?{'image'}:{});
        if(t=='LoadImage'&&(p['image'] is! String||(p['image'] as String).length>512))
          _invalid758('画像ラベルが不正です');
        final data=images[id];if(data is! Map)_invalid758('選択画像がありません');
        exact(data,{'width','height','rgb_hex',if(t=='LoadImage'&&data.containsKey('alpha_hex'))'alpha_hex'});
        final w=integer(data['width'],1,1024),h=integer(data['height'],1,1024),hex=data['rgb_hex'];
        readPixels+=w*h;
        if(readPixels>pixels||hex is! String||hex.length!=w*h*6)_invalid758('入力画像の画素数が上限を超えました');
        if(data.containsKey('alpha_hex')){
          final alpha=data['alpha_hex'];
          if(alpha is! String||alpha.length!=w*h*2)_invalid758('Invalid alpha plane');
          for(var i=0;i<alpha.length;i++){digit789(alpha.codeUnitAt(i));}
        }
        final rgb=reserve(w,h);
        for(var i=0;i<rgb.length;i++){rgb[i]=(digit789(hex.codeUnitAt(i*2))<<4)|digit789(hex.codeUnitAt(i*2+1));}
        result=_Rgb758(w,h,rgb);
      case 'EmptyImage':
        exact(p,{'width','height','batch_size','color'});
        final w=integer(p['width'],1,1024),h=integer(p['height'],1,1024),c=integer(p['color'],0,0xffffff);
        integer(p['batch_size'],1,1);final rgb=reserve(w,h);
        for(var i=0;i<rgb.length;i+=3){rgb[i]=c>>16;rgb[i+1]=(c>>8)&255;rgb[i+2]=c&255;}
        result=_Rgb758(w,h,rgb);
      case 'ImagePadForOutpaint':
        exact(p,{'image','left','top','right','bottom','feathering'});
        final a=input<_Rgb758>(p['image'],alphaImage790:true);
        final left=integer(p['left'],0,1024),top=integer(p['top'],0,1024);
        final right=integer(p['right'],0,1024),bottom=integer(p['bottom'],0,1024);
        final feather=integer(p['feathering'],0,16384);
        final w=integer(left+a.w+right,1,1024),h=integer(top+a.h+bottom,1,1024);
        charge788(w,h);
        final rgb=Float32List(w*h*3)..fillRange(0,w*h*3,127.5);
        final mask=maskWeights788(w,h)..fillRange(0,w*h,1);
        final srcAlpha=a.alpha790;
        final alpha=srcAlpha==null?null:maskWeights788(w,h);
        alpha?.fillRange(0,w*h,0.5);
        final source=a.rgb805;
        final useFeather=feather>0&&feather*2<a.w&&feather*2<a.h;
        for(var y=0;y<a.h;y++){
          final row=y*a.w,dst=(y+top)*w+left;
          if(source!=null){rgb.setRange(dst*3,(dst+a.w)*3,source,row*3);}
          else{for(var k=0;k<a.w*3;k++){rgb[dst*3+k]=a.pixels[row*3+k].toDouble();}}
          if(alpha!=null)alpha.setRange(dst,dst+a.w,srcAlpha!,row);
          if(!useFeather){mask.fillRange(dst,dst+a.w,0);continue;}
          // Match ComfyUI's edge distances, including its one-pixel asymmetry.
          final dy=math.min(top==0?a.h:y,bottom==0?a.h:a.h-y);
          for(var x=0;x<a.w;x++){
            final distance=math.min(dy,math.min(left==0?a.w:x,right==0?a.w:a.w-x));
            final weight=distance<feather?(feather-distance)/feather:0.0;
            mask[dst+x]=weight*weight;
          }
        }
        loadMasks789[id]=_Mask788(w,h,mask);
        result=_Rgb758(w,h,null,alpha,rgb);
      case 'ImageCrop':
      case 'ImageCropV2':
        exact(p,t=='ImageCrop'?{'image','width','height','x','y'}:{'image','crop_region'});
        final a=input<_Rgb758>(p['image']);
        final b=t=='ImageCrop'?box(p):input<_Box758>(p['crop_region']);
        final x=math.min(b.x,a.w-1),y=math.min(b.y,a.h-1),w=math.min(b.w,a.w-x),h=math.min(b.h,a.h-y);
        final prior=a.rgb805;
        if(prior!=null){
          charge788(w,h);
          final rgb=Float32List(w*h*3);
          for(var row=0;row<h;row++){rgb.setRange(row*w*3,(row+1)*w*3,prior,((y+row)*a.w+x)*3);}
          result=_Rgb758(w,h,null,null,rgb);
        }else{
          final rgb=reserve(w,h);
          for(var row=0;row<h;row++){rgb.setRange(row*w*3,(row+1)*w*3,a.pixels,((y+row)*a.w+x)*3);}
          result=_Rgb758(w,h,rgb);
        }
      case 'ImageScale':
      case 'ImageScaleBy':
        final by=t=='ImageScaleBy';
        exact(p,by?{'image','upscale_method','scale_by'}:{'image','upscale_method','width','height','crop'});
        result=resize763(input<_Rgb758>(p['image']),p,by);
      case 'PorterDuffImageComposite':
        exact(p,{'source','source_alpha','destination','destination_alpha','mode'});
        final src=input<_Rgb758>(p['source']),dst=input<_Rgb758>(p['destination']);
        final am=input<_Mask788>(p['source_alpha']),bm=input<_Mask788>(p['destination_alpha']);
        final size=(dst.w,dst.h),mode=p['mode'] as String;
        if((src.w,src.h)!=size||(am.w,am.h)!=size||(bm.w,bm.h)!=size){
          _invalid758('Porter-Duff: 画像とマスクを同じ大きさに揃えてください');
        }
        final rgb=reserve(dst.w,dst.h),mask=maskWeights788(dst.w,dst.h);
        for(var i=0;i<mask.length;i++){
          final s=1-am.weights[i],d=1-bm.weights[i],alpha=porterOpacity794(mode,s,d);
          mask[i]=1-alpha;
          for(var k=0;k<3;k++){
            final j=i*3+k;
            rgb[j]=(porterChannel794(mode,s,d,src.pixels[j]/255,dst.pixels[j]/255,alpha)*255).round();
          }
        }
        loadMasks789[id]=_Mask788(dst.w,dst.h,mask);
        result=_Rgb758(dst.w,dst.h,rgb);

      case 'JoinImageWithAlpha':
        exact(p,{'image','alpha'});
        final img=input<_Rgb758>(p['image'],alphaImage790:true),mask=input<_Mask788>(p['alpha']);
        final alpha=maskWeights788(img.w,img.h),xs=axis788(mask.w,img.w),ys=axis788(mask.h,img.h);
        for(var y=0;y<img.h;y++){
          for(var x=0;x<img.w;x++){alpha[y*img.w+x]=1-sample788(mask.weights,mask.w,1,0,xs[x],ys[y]);}
        }
        result=_Rgb758(img.w,img.h,img.rgb805==null?img.pixels:null,alpha,img.rgb805);
      case 'SplitImageWithAlpha':
        exact(p,{'image'});
        final img=input<_Rgb758>(p['image'],alphaImage790:true),alpha=img.alpha790;
        final mask=maskWeights788(img.w,img.h);
        if(alpha!=null){for(var i=0;i<mask.length;i++){mask[i]=1-alpha[i];}}
        loadMasks789[id]=_Mask788(img.w,img.h,mask);
        result=_Rgb758(img.w,img.h,img.rgb805==null?img.pixels:null,null,img.rgb805);

      case 'ImageToMask':
      case 'ImageColorToMask':
        final byColor=t=='ImageColorToMask';
        exact(p,{'image',byColor?'color':'channel'});
        final a=input<_Rgb758>(p['image'],alphaImage790:!byColor);
        final data=maskWeights788(a.w,a.h);
        if(byColor){
          final target=integer(p['color'],0,0xffffff);
          for(var i=0;i<data.length;i++){
            final j=i*3,color=(a.pixels[j]<<16)|(a.pixels[j+1]<<8)|a.pixels[j+2];
            data[i]=color==target?1:0;
          }
        }else{
          final channel=const ['red','green','blue','alpha'].indexOf(p['channel']);
          if(channel<0)_invalid758('Unsupported image channel');
          if(channel==3){
            final alpha=a.alpha790;
            if(alpha==null)_invalid758('ImageToMask alpha requires RGBA input (JoinImageWithAlpha)');
            data.setAll(0,alpha);
          }else{
            for(var i=0;i<data.length;i++){
              final offset=i*3+channel;
              data[i]=(a.rgb805?[offset]??a.pixels[offset])/255;
            }
          }
        }
        result=_Mask788(a.w,a.h,data);
      case 'CropMask':
        exact(p,{'mask','x','y','width','height'});
        final mask=input<_Mask788>(p['mask']);
        final x=integer(p['x'],0,mask.w-1),y=integer(p['y'],0,mask.h-1);
        final w=math.min(integer(p['width'],1,16384),mask.w-x),
          h=math.min(integer(p['height'],1,16384),mask.h-y);
        final weights=maskWeights788(w,h);
        for(var row=0;row<h;row++){
          final start=(y+row)*mask.w+x;
          weights.setRange(row*w,(row+1)*w,mask.weights,start);
        }
        result=_Mask788(w,h,weights);
      case 'MaskComposite':
        exact(p,{'destination','source','x','y','operation'});
        final dst=input<_Mask788>(p['destination']),src=input<_Mask788>(p['source']);
        final x=integer(p['x'],0,16384),y=integer(p['y'],0,16384);
        final out=maskWeights788(dst.w,dst.h)..setAll(0,dst.weights);
        final w=math.min(src.w,dst.w-x),h=math.min(src.h,dst.h-y);
        final op=p['operation'];
        for(var row=0;row<h;row++){
          for(var col=0;col<w;col++){
            final i=(y+row)*dst.w+x+col,a=out[i],b=src.weights[row*src.w+col];
            // Torch rounding of 0.5 is ties-to-even, so 0.5 is false.
            final value=switch(op){
              'multiply'=>a*b,'add'=>a+b,'subtract'=>a-b,
              'and'=>a>0.5&&b>0.5?1.0:0.0,'or'=>a>0.5||b>0.5?1.0:0.0,
              'xor'=>(a>0.5)!=(b>0.5)?1.0:0.0,
              _=>_invalid758('Unsupported mask composite operation'),
            };
            out[i]=value.clamp(0,1).toDouble();
          }
        }
        result=_Mask788(dst.w,dst.h,out);
      case 'SolidMask':
        exact(p,{'width','height','value'});
        final w=integer(p['width'],1,1024),h=integer(p['height'],1,1024);
        final value=fraction788(p['value']),data=maskWeights788(w,h);
        data.fillRange(0,data.length,value);result=_Mask788(w,h,data);
      case 'InvertMask':
      case 'ThresholdMask':
        final threshold=t=='ThresholdMask';
        exact(p,{'mask',if(threshold)'value'});
        final a=input<_Mask788>(p['mask']),data=maskWeights788(a.w,a.h);
        // PyTorch converts the threshold scalar to the mask tensor's dtype.
        final edge=threshold?Float32List.fromList([fraction788(p['value'])]).single:0;
        for(var i=0;i<data.length;i++){data[i]=threshold?(a.weights[i]>edge?1:0):(1-a.weights[i]);}
        result=_Mask788(a.w,a.h,data);
      case 'GrowMask':
        exact(p,{'mask','expand','tapered_corners'});
        final a=input<_Mask788>(p['mask']);
        final amount=integer(p['expand'],-16384,16384),tapered=p['tapered_corners'];
        if(tapered is! bool)_invalid758('Grow Mask: invalid tapered_corners');
        final diameter=tapered?a.w+a.h-2:math.max(a.w,a.h)-1;
        final count=math.min(amount.abs(),diameter);
        if(count==0){result=a;break;}
        // Check total work before any intermediate allocation. Two buffers
        // suffice even when repeatedly growing or eroding fractional masks.
        charge788(a.w*count,a.h);
        final first=Float32List(a.weights.length);
        final second=count==1?first:Float32List(a.weights.length);
        var src=a.weights;
        final maxFilter=amount>0;
        for(var i=0;i<count;i++){
          final dst=i.isEven?first:second;
          for(var y=0;y<a.h;y++){
            final above=y==0?0:-a.w,below=y==a.h-1?0:a.w;
            for(var x=0;x<a.w;x++){
              final l=x==0?0:-1,r=x==a.w-1?0:1,at=y*a.w+x;
              // The radius-one reflected boundary is equivalent to repeating
              // the edge sample, also for one-pixel-wide or -high masks.
              var v=src[at];
              final left=src[at+l],right=src[at+r],top=src[at+above],bottom=src[at+below];
              if(maxFilter){
                v=math.max(math.max(v,left),math.max(right,math.max(top,bottom)));
                if(!tapered)v=math.max(v,math.max(math.max(src[at+above+l],src[at+above+r]),math.max(src[at+below+l],src[at+below+r])));
              }else{
                v=math.min(math.min(v,left),math.min(right,math.min(top,bottom)));
                if(!tapered)v=math.min(v,math.min(math.min(src[at+above+l],src[at+above+r]),math.min(src[at+below+l],src[at+below+r])));
              }
              dst[at]=v;
            }
          }
          src=dst;
        }
        result=_Mask788(a.w,a.h,src);
      case 'FeatherMask':
        exact(p,{'mask','left','top','right','bottom'});
        final a=input<_Mask788>(p['mask']);
        final left=math.min(integer(p['left'],0,16384),a.w),right=math.min(integer(p['right'],0,16384),a.w);
        final top=math.min(integer(p['top'],0,16384),a.h),bottom=math.min(integer(p['bottom'],0,16384),a.h);
        if((left,top,right,bottom)==(0,0,0,0)){result=a;break;}
        final dst=maskWeights788(a.w,a.h)..setAll(0,a.weights);
        // Each multiply rounds to float32; overlapping sides multiply rather
        // than overwrite each other, as in ComfyUI's in-place edge passes.
        for(var y=0;y<a.h;y++){
          for(var x=0;x<a.w;x++){
            final at=y*a.w+x;
            if(x<left)dst[at]*=(x+1)/left;
            if(a.w-x<=right)dst[at]*=(a.w-x)/right;
            if(y<top)dst[at]*=(y+1)/top;
            if(a.h-y<=bottom)dst[at]*=(a.h-y)/bottom;
          }
        }
        result=_Mask788(a.w,a.h,dst);
      case 'MaskToImage':
        exact(p,{'mask'});final a=input<_Mask788>(p['mask']);charge788(a.w,a.h);
        final rgb=Float32List(a.weights.length*3);
        for(var i=0;i<a.weights.length;i++){rgb.fillRange(i*3,i*3+3,a.weights[i]*255);}
        result=_Rgb758(a.w,a.h,null,null,rgb);
      case 'ImageCompositeMasked':
        exact(p,{'destination','source','x','y','resize_source',if(p.containsKey('mask'))'mask'});
        final dst=input<_Rgb758>(p['destination']),src=input<_Rgb758>(p['source']);
        final mask=p['mask']==null?null:input<_Mask788>(p['mask']);
        final x=integer(p['x'],0,16384),y=integer(p['y'],0,16384);
        final resize=p['resize_source']==true;
        final w=resize?dst.w:src.w,h=resize?dst.h:src.h;
        if(x>=dst.w||y>=dst.h){result=dst;break;}
        final ow=math.min(w,dst.w-x),oh=math.min(h,dst.h-y);
        final sx=resize?axis788(src.w,w):null,sy=resize?axis788(src.h,h):null;
        final mx=mask==null?null:axis788(mask.w,w),my=mask==null?null:axis788(mask.h,h);
        final rgb=reserve(dst.w,dst.h)..setAll(0,dst.pixels);
        for(var j=0;j<oh;j++){
          for(var i=0;i<ow;i++){
            final a=mask==null?1.0:sample788(mask.weights,mask.w,1,0,mx![i],my![j]);
            final at=((y+j)*dst.w+x+i)*3;
            for(var k=0;k<3;k++){
              final v=resize?sample788(src.pixels,src.w,3,k,sx![i],sy![j]):src.pixels[(j*src.w+i)*3+k];
              rgb[at+k]=(v*a+dst.pixels[at+k]*(1-a)).round().clamp(0,255);
            }
          }
        }
        result=_Rgb758(dst.w,dst.h,rgb);

      case 'ImageStitch':
        exact(p,{'image1','direction','match_image_size','spacing_width','spacing_color',if(p.containsKey('image2'))'image2'});
        final a=input<_Rgb758>(p['image1']);
        final width=integer(p['spacing_width'],0,1024),gap=width+(width%2);
        if(p['image2']==null){result=a;break;}
        final b=input<_Rgb758>(p['image2']),direction=p['direction'];
        final horizontal=direction=='left'||direction=='right',reversed=direction=='left'||direction=='up';
        final first=reversed?b:a,second=reversed?a:b;
        final w=horizontal?a.w+b.w+gap:math.max(a.w,b.w);
        final h=horizontal?math.max(a.h,b.h):a.h+b.h+gap;
        integer(w,1,1024);integer(h,1,1024);
        final color=p['spacing_color'],pad=color=='white'?255:0;
        final (r,g,blue)=switch(color){
          'white'=>(255,255,255),'red'=>(255,0,0),'green'=>(0,255,0),'blue'=>(0,0,255),_=>(0,0,0),
        };
        final useFloat=a.rgb805!=null||b.rgb805!=null;
        final Float32List? precise;
        final Uint8List? rgb;
        if(useFloat){
          charge788(w,h);
          precise=Float32List(w*h*3)..fillRange(0,w*h*3,pad.toDouble());rgb=null;
        }else{
          rgb=reserve(w,h)..fillRange(0,w*h*3,pad);precise=null;
        }
        final start=horizontal?first.w:first.h;
        for(var y=horizontal?0:start;y<(horizontal?h:start+gap);y++){
          for(var x=horizontal?start:0;x<(horizontal?start+gap:w);x++){
            final at=(y*w+x)*3;
            if(precise!=null){
              precise[at]=r.toDouble();precise[at+1]=g.toDouble();precise[at+2]=blue.toDouble();
            }else{
              rgb![at]=r;rgb[at+1]=g;rgb[at+2]=blue;
            }
          }
        }
        void place(_Rgb758 image,int beside){
          final x=horizontal?beside:(w-image.w)~/2,y=horizontal?(h-image.h)~/2:beside;
          for(var row=0;row<image.h;row++){
            final at=((y+row)*w+x)*3;
            final from=row*image.w*3,count=image.w*3;
            if(precise!=null){
              final source=image.rgb805;
              if(source!=null){precise.setRange(at,at+count,source,from);}
              else{
                final bytes=image.pixels;
                for(var k=0;k<count;k++){precise[at+k]=bytes[from+k].toDouble();}
              }
            }else{rgb!.setRange(at,at+count,image.pixels,from);}
          }
        }
        place(first,0);place(second,start+gap);
        result=_Rgb758(w,h,rgb,null,precise);
      case 'ImageRotate':
      case 'ImageFlip':
        final key=t=='ImageRotate'?'rotation':'flip_method';
        exact(p,{'image',key});
        final a=input<_Rgb758>(p['image']);
        final mode=p[key];
        if(mode=='none'){result=a;break;}
        final swap=mode=='90 degrees'||mode=='270 degrees';
        final w=swap?a.h:a.w,h=swap?a.w:a.h,prior=a.rgb805;
        final Uint8List? rgb;
        final Float32List? precise;
        if(prior!=null){
          charge788(w,h);precise=Float32List(w*h*3);rgb=null;
        }else{
          precise=null;rgb=reserve(w,h);
        }
        var to=0;
        for(var y=0;y<h;y++){
          for(var x=0;x<w;x++){
            final (sx,sy)=switch(mode){
              '90 degrees'=>(y,a.h-1-x),
              '180 degrees'=>(a.w-1-x,a.h-1-y),
              '270 degrees'=>(a.w-1-y,x),
              'x-axis: vertically'=>(x,a.h-1-y),
              'y-axis: horizontally'=>(a.w-1-x,y),
              _=>_invalid758('Unsupported image orientation'),
            };
            final from=(sy*a.w+sx)*3;
            if(precise!=null){precise.setRange(to,to+3,prior!,from);}
            else{rgb!.setRange(to,to+3,a.pixels,from);}
            to+=3;
          }
        }
        result=_Rgb758(w,h,rgb,null,precise);
      case 'ImageInvert':
        exact(p,{'image'});final a=input<_Rgb758>(p['image']),prior=a.rgb805;
        if(prior!=null){
          charge788(a.w,a.h);
          final precise=Float32List(prior.length);
          for(var i=0;i<precise.length;i++){precise[i]=255-prior[i];}
          result=_Rgb758(a.w,a.h,null,null,precise);
        }else{
          final rgb=reserve(a.w,a.h);
          for(var i=0;i<rgb.length;i++){rgb[i]=255-a.pixels[i];}
          result=_Rgb758(a.w,a.h,rgb);
        }
      case 'AVSBlendSolidImages':
        exact(p,{'a','b','weight'});
        final a=input<_Rgb758>(p['a']),b=input<_Rgb758>(p['b']),weight=integer(p['weight'],0,100);
        if(a.w!=b.w||a.h!=b.h)_invalid758('合成する画像サイズをそろえてください');
        final fa=a.rgb805,fb=b.rgb805;
        if(fa!=null||fb!=null){
          charge788(a.w,a.h);
          final precise=Float32List(a.w*a.h*3),scale=weight/100;
          final ba=fa==null?a.pixels:null,bb=fb==null?b.pixels:null;
          for(var i=0;i<precise.length;i++){
            final x=fa?[i]??ba![i].toDouble(),y=fb?[i]??bb![i].toDouble();
            precise[i]=x*(1-scale)+y*scale;
          }
          result=_Rgb758(a.w,a.h,null,null,precise);
        }else{
          final rgb=reserve(a.w,a.h);
          for(var i=0;i<rgb.length;i++){rgb[i]=(a.pixels[i]*(100-weight)+b.pixels[i]*weight+50)~/100;}
          result=_Rgb758(a.w,a.h,rgb);
        }
      default: _invalid758('画像出力ノードは入力に接続できません');
    }
    visiting.remove(id);seen[id]=result;return result;
  };
  final outputs=<Map<String,dynamic>>[];
  for(final id in sinks){
    final n=graph[id] as Map,p=n['inputs'] as Map,t=n['class_type'];
    final maskPreview=t=='MaskPreview';
    exact(p,t=='SaveImage'?{'images','filename_prefix'}:maskPreview?{'mask',if(p.containsKey('filename_prefix'))'filename_prefix'}:{'images'});
    final label=t=='SaveImage'?p['filename_prefix']:maskPreview?(p['filename_prefix']??'ComfyUI'):'プレビュー $id';
    if(label is! String||label.trim().isEmpty||label.length>80||label.contains(RegExp(r'[\x00-\x1f/\\:]')))
      _invalid758('出力名は80文字以内のラベルにしてください');
    final _Rgb758 img;
    if(maskPreview){
      // Same grayscale values as upstream MaskToImage, no file opened or saved.
      final mask=input<_Mask788>(p['mask']),rgb=reserve(mask.w,mask.h);
      for(var i=0;i<mask.weights.length;i++){
        final v=(mask.weights[i]*255).round().clamp(0,255),j=i*3;
        rgb[j]=v;rgb[j+1]=v;rgb[j+2]=v;
      }
      img=_Rgb758(mask.w,mask.h,rgb);
    }else{img=input<_Rgb758>(p['images'],alphaImage790:true);}

    outPixels+=img.w*img.h;if(outPixels>pixels)_invalid758('合計出力画素数が上限を超えました');
    outputs.add({'node':id,'label':label,'width':img.w,'height':img.h,'png':base64Encode(_encodePng758(img)),if(img.alpha790!=null)'rgba790':true});
    usedSinks.add(id);
  }
  if(seen.length+usedSinks.length!=graph.length)_invalid758('出力につながらない画像ノードがあります');
  return {'executed':true,'backend':'avs_portable_rgb758','outputs':outputs};
}

final _pngCrc758=List<int>.generate(256,(int entry){
  var c=entry;for(var k=0;k<8;k++){c=(c>>>1)^((c&1)==1?0xedb88320:0);}return c;
});
Uint8List _encodePng758(_Rgb758 img){
  final alpha=img.alpha790,channels=alpha==null?3:4,stride=1+img.w*channels;
  final raw=Uint8List(img.h*stride);
  for(var y=0;y<img.h;y++){
    final offset=y*stride+1;
    if(alpha==null){raw.setRange(offset,offset+img.w*3,img.pixels,y*img.w*3);}
    else{
      for(var x=0;x<img.w;x++){
        final i=y*img.w+x,to=offset+x*4;
        raw.setRange(to,to+3,img.pixels,i*3);
        raw[to+3]=(alpha[i]*255).round().clamp(0,255);
      }
    }
  }
  final b=BytesBuilder()..add([137,80,78,71,13,10,26,10]);
  Uint8List be(int v)=>(ByteData(4)..setUint32(0,v,Endian.big)).buffer.asUint8List();
  void chunk(String code,List<int> data){
    final tag=code.codeUnits;var crc=0xffffffff;
    for(final segment in [tag,data]){for(final byte in segment){crc=(crc>>>8)^_pngCrc758[(crc^byte)&255];}}
    b..add(be(data.length))..add(tag)..add(data)..add(be(crc^0xffffffff));
  }
  chunk('IHDR',[...be(img.w),...be(img.h),8,alpha==null?2:6,0,0,0]);
  chunk('IDAT',zlib.encode(raw));
  chunk('IEND',const []);
  return b.takeBytes();
}

