import 'avs_language822.dart';
import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'photocraft_effect.dart';

/// PhotoCraft's RGB8 order: per-channel record, then composite record.
/// Natural cubic spline with fixed extrapolation at the end points.
List<int> photoCurveLut(List<Offset> points){
  final p=List<Offset>.of(points)..sort((a,b)=>a.dx.compareTo(b.dx));
  if(p.length<2||p.length>32||p.any((v)=>!v.dx.isFinite||!v.dy.isFinite||v.dx<0||v.dx>1||v.dy<0||v.dy>1))throw const FormatException('カーブ点不正');
  final n=p.length,c=List<double>.filled(n,0),d=List<double>.filled(n,0),m=List<double>.filled(n,0);
  for(var i=1;i<n;i++){if(p[i].dx-p[i-1].dx<1e-6)throw const FormatException('カーブ点重複');}
  for(var i=1;i<n-1;i++){final h0=p[i].dx-p[i-1].dx,h1=p[i+1].dx-p[i].dx,a=h0/6,b=(h0+h1)/3,cc=h1/6,r=(p[i+1].dy-p[i].dy)/h1-(p[i].dy-p[i-1].dy)/h0,den=b-a*c[i-1];c[i]=cc/den;d[i]=(r-a*d[i-1])/den;}
  for(var i=n-2;i>=1;i--){m[i]=d[i]-c[i]*m[i+1];}
  return List.generate(256,(k){final x=k/255;double y;if(x<=p.first.dx){y=p.first.dy;}else if(x>=p.last.dx){y=p.last.dy;}else{var i=0;while(x>p[i+1].dx)i++;final h=p[i+1].dx-p[i].dx,a=(p[i+1].dx-x)/h,b=(x-p[i].dx)/h;y=a*p[i].dy+b*p[i+1].dy+((a*a*a-a)*m[i]+(b*b*b-b)*m[i+1])*h*h/6;}return (y.clamp(0.0,1.0)*255).round();});
}
class PhotoLevels{
  const PhotoLevels({this.black=0,this.white=255,this.gamma=1,this.outBlack=0,this.outWhite=255});
  final int black,white,outBlack,outWhite;final double gamma;
  PhotoLevels edit({int? black,int? white,double? gamma,int? outBlack,int? outWhite})=>PhotoLevels(black:black??this.black,white:white??this.white,gamma:gamma??this.gamma,outBlack:outBlack??this.outBlack,outWhite:outWhite??this.outWhite);
  List<int> lut(){if(black<0||white>255||black>=white||!gamma.isFinite||gamma<.1||gamma>10||outBlack<0||outBlack>255||outWhite<0||outWhite>255)throw const FormatException('レベル補正範囲不正');
    double tone(double u){final power=1/gamma;if(gamma<=1)return math.pow(u,power).toDouble();const q=2.2;final a=math.pow(2,gamma).toDouble(),u1=math.pow((1-power/q)/(a*(1-1/q)),1/(1-power)).toDouble();if(u>=u1||u1<=0)return math.pow(u,power).toDouble();final b=(a*u1-math.pow(u1,power))/math.pow(u1,q);return b.isFinite?(a*u-b*math.pow(u,q)).toDouble():math.pow(u,power).toDouble();}
    return List.generate(256,(i){final u=(((i-black)/(white-black)).clamp(0.0,1.0)*255+.501).floor()/255;final t=(tone(u).clamp(0.0,1.0)*255).round()/255;return (outBlack+t*(outWhite-outBlack)).round().clamp(0,255).toInt();});
  }
}
List<List<int>> photoToneLuts(List<List<Offset>> curves,List<PhotoLevels> levels,{required bool curveMode}){
  final l=curveMode?curves.map(photoCurveLut).toList():levels.map((v)=>v.lut()).toList();
  return List.generate(3,(i)=>List.generate(256,(x)=>l[0][l[i+1][x]]));
}
class PhotoToneMask{
  const PhotoToneMask(this.rect,{this.ellipse=false,this.invert=false});final Rect rect;final bool ellipse,invert;
  bool has(double x,double y){final inside=rect.contains(Offset(x,y))&&(!ellipse||math.pow((x-rect.center.dx)/(rect.width/2),2)+math.pow((y-rect.center.dy)/(rect.height/2),2)<=1);return invert?!inside:inside;}
}
class PhotoToneImage{const PhotoToneImage(this.png,this.width,this.height,this.hist);final Uint8List png;final int width,height;final List<List<int>> hist;}
// Keep only transferable data in the isolate closure. PNG rows are straight
// RGBA8, so the correction does not introduce a second premultiplication loss.
Future<(Uint8List,List<List<int>>)> _toneInWorker(Uint8List raw,int w,int h,List<List<int>> lut,PhotoToneMask? mask,Map<String,dynamic>? effect,double scale){
  final m=mask==null?null:(mask.rect.left,mask.rect.top,mask.rect.right,mask.rect.bottom,mask.ellipse,mask.invert);
  return Isolate.run(()=>_tonePixels(effect==null?raw:photoEffectPixels(raw,w,h,PhotoEffectRecipe.fromJson(effect),scale:scale),w,h,lut,m));
}
(Uint8List,List<List<int>>) _tonePixels(Uint8List raw,int w,int h,List<List<int>> lut,(double,double,double,double,bool,bool)? mask){
  final hist=List.generate(4,(_)=>List<int>.filled(256,0)),stride=w*4+1,rows=Uint8List(stride*h);
  bool selected(double x,double y){final m=mask;if(m==null)return true;final inside=x>=m.$1&&x<m.$3&&y>=m.$2&&y<m.$4&&(!m.$5||math.pow((x-(m.$1+m.$3)/2)/((m.$3-m.$1)/2),2)+math.pow((y-(m.$2+m.$4)/2)/((m.$4-m.$2)/2),2)<=1);return m.$6?!inside:inside;}
  for(var y=0;y<h;y++){for(var x=0;x<w;x++){final i=(y*w+x)*4,j=y*stride+1+x*4,a=raw[i+3];if(a>0){for(var c=0;c<3;c++){hist[c+1][raw[i+c]]++;}hist[0][(.2126*raw[i]+.7152*raw[i+1]+.0722*raw[i+2]).round()]++;}
    final active=selected((x+.5)/w,(y+.5)/h);for(var c=0;c<3;c++){rows[j+c]=active?lut[c][raw[i+c]]:raw[i+c];}rows[j+3]=a;}}
  final out=BytesBuilder(copy:false)..add(const [137,80,78,71,13,10,26,10]);
  Uint8List be(int n)=>(ByteData(4)..setUint32(0,n,Endian.big)).buffer.asUint8List();
  final table=List.generate(256,(i){var c=i;for(var k=0;k<8;k++){c=(c&1)!=0?0xedb88320^(c>>>1):c>>>1;}return c;});
  void chunk(String type,List<int> data){final name=type.codeUnits;var crc=0xffffffff;for(final b in name){crc=table[(crc^b)&255]^(crc>>>8);}for(final b in data){crc=table[(crc^b)&255]^(crc>>>8);}out..add(be(data.length))..add(name)..add(data)..add(be(crc^0xffffffff));}
  chunk('IHDR',[...be(w),...be(h),8,6,0,0,0]);chunk('IDAT',ZLibEncoder().convert(rows));chunk('IEND',const []);
  return (out.takeBytes(),hist);
}
Future<PhotoToneImage> photoTonePng(String path,List<List<int>> lut,{PhotoToneMask? mask,int? previewSide,Map<String,dynamic>? effect})async{
  final file=File(path);if(await file.length()>64*1024*1024)throw StateError('画像容量上限64 MiB');
  final input=await ui.ImmutableBuffer.fromUint8List(await file.readAsBytes());
  try{final desc=await ui.ImageDescriptor.encoded(input);try{
    final w=desc.width,h=desc.height;if(w<1||h<1||w>8192||h>8192||w*h>32*1024*1024)throw StateError('画像寸法上限');
    final factor=previewSide==null?1.0:math.min(1.0,previewSide/math.max(w,h));
    final codec=await desc.instantiateCodec(targetWidth:math.max(1,(w*factor).round()),targetHeight:math.max(1,(h*factor).round()));
    try{if(codec.frameCount!=1)throw StateError('静止画像のみ');final source=(await codec.getNextFrame()).image;try{
      final data=await source.toByteData(format:ui.ImageByteFormat.rawStraightRgba);if(data==null)throw StateError('画素取得失敗');final sw=source.width,sh=source.height,raw=data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes);
      final mapped=await _toneInWorker(raw,sw,sh,lut,mask,effect,factor);
      return PhotoToneImage(mapped.$1,sw,sh,mapped.$2);
    }finally{source.dispose();}}finally{codec.dispose();}
  }finally{desc.dispose();}}finally{input.dispose();}
}

/// Properties-style RGB/individual-channel tone editor. The preview and saved
/// result share one LUT and source-normalized selection; no independent project.
class PhotoCraftToneEditor extends StatefulWidget{
  const PhotoCraftToneEditor({super.key,required this.path,required this.enabled,required this.onApply});
  final String path;final bool enabled;final Future<void> Function(Uint8List) onApply;
  @override State<PhotoCraftToneEditor> createState()=>_PhotoCraftToneEditorState();
}
class _PhotoCraftToneEditorState extends State<PhotoCraftToneEditor>{
  var curves=List.generate(4,(_)=>[Offset.zero,const Offset(1,1)]);var levels=List.filled(4,const PhotoLevels());
  bool curveMode=true,saving=false,selecting=false,ellipse=false,invert=false;int channel=0,generation=0;Rect? region;Offset? anchor;int? point;
  Timer? debounce;PhotoToneImage? image;String? error;
  PhotoToneMask? get mask=>region==null?null:PhotoToneMask(region!,ellipse:ellipse,invert:invert);
  List<List<int>> get lut=>photoToneLuts(curves,levels,curveMode:curveMode);
  @override void initState(){super.initState();refresh();}
  @override void dispose(){generation++;debounce?.cancel();super.dispose();}
  void refresh(){debounce?.cancel();final token=++generation;debounce=Timer(const Duration(milliseconds:160),()async{try{final next=await photoTonePng(widget.path,lut,mask:mask,previewSide:360);if(mounted&&generation==token)setState((){image=next;error=null;});}catch(e){if(mounted&&generation==token)setState(()=>error=e.toString());}});}
  void change(VoidCallback f){setState(f);refresh();}
  void reset(){change((){curves=List.generate(4,(_)=>[Offset.zero,const Offset(1,1)]);levels=List.filled(4,const PhotoLevels());region=null;error=null;});}
  Future<void> apply()async{if(saving||!widget.enabled)return;setState(()=>saving=true);try{final png=await photoTonePng(widget.path,lut,mask:mask);if(!mounted)return;await widget.onApply(png.png);if(mounted)reset();}catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>saving=false);}}
  Offset normalized(Offset p,Size s)=>Offset((p.dx/s.width).clamp(0.0,1.0).toDouble(),(p.dy/s.height).clamp(0.0,1.0).toDouble());
  Offset curvePoint(Offset p,Size s){final v=normalized(p,s);return Offset(v.dx,1-v.dy);}
  void startCurve(Offset p,Size s){final q=curvePoint(p,s),list=curves[channel];var nearest=0;for(var i=1;i<list.length;i++){if((q-list[i]).distance<(q-list[nearest]).distance)nearest=i;}
    if((q-list[nearest]).distance>.075&&list.length<16&&q.dx>.01&&q.dx<.99&&list.every((v)=>(v.dx-q.dx).abs()>.01)){change((){list.add(q);list.sort((a,b)=>a.dx.compareTo(b.dx));point=list.indexOf(q);});}else{point=nearest;moveCurve(p,s);}}
  void moveCurve(Offset p,Size s){final i=point;if(i==null)return;final q=curvePoint(p,s),list=curves[channel];final x=i==0?0.0:i==list.length-1?1.0:q.dx.clamp(list[i-1].dx+.005,list[i+1].dx-.005).toDouble();change(()=>list[i]=Offset(x,q.dy));}
  @override Widget build(BuildContext context){final enabled=widget.enabled&&!saving,l=levels[channel];
    Widget slider(String title,double value,double min,double max,ValueChanged<double> update,{bool fractional=false})=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('$title ${fractional?value.toStringAsFixed(2):value.round()}'),Slider(value:value,min:min,max:max,onChanged:enabled?update:null)]);
    return ListView(padding:const EdgeInsets.all(6),children:[
      SegmentedButton<bool>(segments: [ButtonSegment(value:true,label:Text(avsMessage822(context,'gui.ac05dba9e0234524'))),ButtonSegment(value:false,label:Text(avsMessage822(context,'gui.01b234782487c638')))],selected:{curveMode},onSelectionChanged:enabled?(v)=>change(()=>curveMode=v.single):null),
      Row(children:[ Text(avsMessage822(context,'gui.a04e1c30d9c45367')),const SizedBox(width:8),Expanded(child:DropdownButton<int>(isExpanded:true,value:channel,items:[for(var i=0;i<4;i++)DropdownMenuItem(value:i,child:Text(_toneChannelLabelL10n(context,i)))],onChanged:enabled?(v)=>setState(()=>channel=v!):null))]),
      AspectRatio(aspectRatio:1.25,child:LayoutBuilder(builder:(context,b){final size=Size(b.maxWidth,b.maxHeight);return GestureDetector(behavior:HitTestBehavior.opaque,onPanStart:enabled&&curveMode?(d)=>startCurve(d.localPosition,size):null,onPanUpdate:enabled&&curveMode?(d)=>moveCurve(d.localPosition,size):null,onPanEnd:(_)=>point=null,onTapUp:enabled&&curveMode?(d){startCurve(d.localPosition,size);point=null;}:null,child:CustomPaint(painter:_ToneGraph(curveMode?photoCurveLut(curves[channel]):levels[channel].lut(),image?.hist[channel],curveMode?curves[channel]:const [],Theme.of(context).colorScheme)));})),
      if(curveMode)Wrap(children:[TextButton(onPressed:enabled?()=>change(()=>curves[channel]=[Offset.zero,const Offset(1,1)]):null,child: Text(avsMessage822(context,'gui.abb038b2020b9de3'))),TextButton(onPressed:enabled&&curves[channel].length>2?()=>change(()=>curves[channel].removeAt(curves[channel].length-2)):null,child: Text(avsMessage822(context,'gui.e6fa91f92844e6a5')))])else ...[
        slider(avsText822(context,'入力黒','Input Black'),l.black.toDouble(),0,254,(v)=>change(()=>levels[channel]=l.edit(black:math.min(v.round(),l.white-1)))),slider(avsText822(context,'入力白','Input White'),l.white.toDouble(),1,255,(v)=>change(()=>levels[channel]=l.edit(white:math.max(v.round(),l.black+1)))),slider(avsText822(context,'ガンマ','Gamma'),l.gamma,.1,3,(v)=>change(()=>levels[channel]=l.edit(gamma:v)),fractional:true),slider(avsText822(context,'出力黒','Output Black'),l.outBlack.toDouble(),0,255,(v)=>change(()=>levels[channel]=l.edit(outBlack:v.round()))),slider(avsText822(context,'出力白','Output White'),l.outWhite.toDouble(),0,255,(v)=>change(()=>levels[channel]=l.edit(outWhite:v.round())))],
      if(image!=null)AspectRatio(aspectRatio:image!.width/image!.height,child:LayoutBuilder(builder:(context,b){final size=Size(b.maxWidth,b.maxHeight);return GestureDetector(behavior:HitTestBehavior.opaque,onPanStart:enabled&&selecting?(d){anchor=normalized(d.localPosition,size);setState(()=>region=Rect.fromPoints(anchor!,anchor!));}:null,onPanUpdate:enabled&&selecting?(d){if(anchor!=null)setState(()=>region=Rect.fromPoints(anchor!,normalized(d.localPosition,size)));}:null,onPanEnd:(_){anchor=null;if(region!=null&&(region!.width<.002||region!.height<.002))region=null;refresh();},child:Stack(fit:StackFit.expand,children:[Image.memory(image!.png,fit:BoxFit.fill,gaplessPlayback:true),if(region!=null)CustomPaint(painter:_ToneSelection(region!,ellipse))]));})),
      Wrap(spacing:4,children:[FilterChip(label: Text(avsMessage822(context,'gui.eb3213c624ff717c')),selected:selecting,onSelected:enabled?(v)=>setState(()=>selecting=v):null),FilterChip(label: Text(avsMessage822(context,'gui.832ca92089464458')),selected:ellipse,onSelected:enabled?(v)=>change(()=>ellipse=v):null),FilterChip(label: Text(avsMessage822(context,'gui.e72335e559bc49c9')),selected:invert,onSelected:enabled?(v)=>change(()=>invert=v):null),TextButton(onPressed:enabled?()=>change(()=>region=null):null,child: Text(avsMessage822(context,'gui.41295add2251f9ec')))]),
      Wrap(children:[FilledButton.tonal(onPressed:enabled?apply:null,child: Text(avsMessage822(context,'gui.32c3b774bf010123'))),TextButton(onPressed:enabled?reset:null,child: Text(avsMessage822(context,'gui.7cd840c836315650')))]),if(saving)const LinearProgressIndicator(),if(error!=null)Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error)), Text(avsMessage822(context,'gui.07d690fdce8fc25e'),style:TextStyle(fontSize:11))]);
  }
}
class _ToneGraph extends CustomPainter{
  _ToneGraph(this.lut,this.hist,this.points,this.colors);final List<int> lut;final List<int>? hist;final List<Offset> points;final ColorScheme colors;
  @override void paint(Canvas c,Size s){c.drawRect(Offset.zero&s,Paint()..color=colors.surfaceContainerHighest);final grid=Paint()..color=colors.outlineVariant;for(var i=0;i<=4;i++){c.drawLine(Offset(i*s.width/4,0),Offset(i*s.width/4,s.height),grid);c.drawLine(Offset(0,i*s.height/4),Offset(s.width,i*s.height/4),grid);}
    if(hist!=null){final peak=hist!.fold<int>(1,(a,b)=>math.max(a,b));final p=Path()..moveTo(0,s.height);for(var i=0;i<256;i++){p.lineTo(i*s.width/255,s.height*(1-hist![i]/peak));}p.lineTo(s.width,s.height);p.close();c.drawPath(p,Paint()..color=colors.onSurface.withValues(alpha:.16));}
    final p=Path();for(var i=0;i<256;i++){final x=i*s.width/255,y=(1-lut[i]/255)*s.height;if(i==0){p.moveTo(x,y);}else{p.lineTo(x,y);}}c.drawPath(p,Paint()..color=colors.primary..strokeWidth=1.8..style=PaintingStyle.stroke);for(final p in points){c.drawCircle(Offset(p.dx*s.width,(1-p.dy)*s.height),3,Paint()..color=colors.primary);}}
  @override bool shouldRepaint(covariant _ToneGraph old)=>true;
}
class _ToneSelection extends CustomPainter{
  _ToneSelection(this.region,this.ellipse);final Rect region;final bool ellipse;
  @override void paint(Canvas c,Size s){final r=Rect.fromLTRB(region.left*s.width,region.top*s.height,region.right*s.width,region.bottom*s.height);final paint=Paint()..color=Colors.white..strokeWidth=1.5..style=PaintingStyle.stroke;if(ellipse){c.drawOval(r,paint);}else{c.drawRect(r,paint);}}
  @override bool shouldRepaint(covariant _ToneSelection old)=>old.region!=region||old.ellipse!=ellipse;
}

String _toneChannelLabelL10n(BuildContext context,int i)=>['RGB',avsText822(context,'赤','Red'),avsText822(context,'緑','Green'),avsText822(context,'青','Blue')][i];
