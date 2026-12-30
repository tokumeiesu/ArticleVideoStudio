import 'avs_language822.dart';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'photocraft_cube415.dart';
import 'package:flutter/material.dart';
import 'dock_services.dart';
import 'core.dart';
import 'photocraft_gradient_stops.dart';
import 'photocraft_live_gradient.dart';
import 'color_circle.dart';
export 'photo_tone_programs.dart';

const photoAdjustmentPrefix='avs-photo-adjustment://';
const photoAdjustmentKind='photo_adjustment';
const photoAdjustmentMenu=<(String,String)>[
  ('brightness_contrast','明るさ・コントラスト…'),('levels','レベル補正…'),('curves','トーンカーブ…'),('exposure','露光量…'),('vibrance','自然な彩度（旧方式）…'),('hue_saturation','色相・彩度…'),('color_balance','カラーバランス…'),('black_white','白黒…'),('photo_filter','レンズフィルター…'),('channel_mixer','チャンネルミキサー…'),('lookup','カラールックアップ…'),('invert','階調の反転…'),('posterize','ポスタリゼーション…'),('threshold','2階調化…'),('gradient_map','グラデーションマップ…'),('selective_color','特定色域の選択…'),
];
bool photoAdjustmentSupported(String mode)=>const ['brightness_contrast','saturation','invert','levels','curves','hue_saturation','exposure','black_white','posterize','threshold','vibrance','color_balance','gradient_map','channel_mixer','photo_filter','selective_color','lookup'].contains(mode);
bool photoAdjustmentPath(String path)=>path.startsWith(photoAdjustmentPrefix);
const adjustmentMaskWidth=128,adjustmentMaskHeight=72;
const adjustmentMaskHDWidth=512,adjustmentMaskHDHeight=288;
// PhotoCraft mask foreground conversion: flat Rec.601 RGB8 gray (no dithering).
double photoAdjustmentMaskGray417(Color color){
  final rgb=color.toARGB32();
  final weighted=30*((rgb>>16)&255)+59*((rgb>>8)&255)+11*(rgb&255);
  // Exact integer arithmetic and ties-to-even, including red (76.5 -> 76).
  final q=weighted~/100,r=weighted%100;
  return (q+(r>50||(r==50&&q.isOdd)?1:0))/255.0;
}
class PhotoAdjustmentMask {
  PhotoAdjustmentMask(this.pixels,{this.enabled=true,this.density=100});
  final Uint8List pixels;final bool enabled;final int density;
  bool get active=>enabled&&density>0;
  int get width=>pixels.length==adjustmentMaskHDWidth*adjustmentMaskHDHeight?adjustmentMaskHDWidth:adjustmentMaskWidth;
  int get height=>pixels.length==adjustmentMaskHDWidth*adjustmentMaskHDHeight?adjustmentMaskHDHeight:adjustmentMaskHeight;
  // Preserve old pixels on load. Only an intentional brush edit upgrades them.
  PhotoAdjustmentMask highResolution(){
    if(width==adjustmentMaskHDWidth)return PhotoAdjustmentMask(Uint8List.fromList(pixels),enabled:enabled,density:density);
    final out=Uint8List(adjustmentMaskHDWidth*adjustmentMaskHDHeight);
    for(var y=0;y<adjustmentMaskHDHeight;y++){for(var x=0;x<adjustmentMaskHDWidth;x++){
      final sx=(x+.5)*width/adjustmentMaskHDWidth-.5,sy=(y+.5)*height/adjustmentMaskHDHeight-.5;
      final x0=sx.floor(),y0=sy.floor(),fx=sx-x0,fy=sy-y0;
      int at(int a,int b)=>pixels[b.clamp(0,height-1).toInt()*width+a.clamp(0,width-1).toInt()];
      final top=at(x0,y0)*(1-fx)+at(x0+1,y0)*fx,bot=at(x0,y0+1)*(1-fx)+at(x0+1,y0+1)*fx;
      out[y*adjustmentMaskHDWidth+x]=(top*(1-fy)+bot*fy).round();
    }}
    return PhotoAdjustmentMask(out,enabled:enabled,density:density);
  }
  PhotoAdjustmentMask withDabs(List<List<double>> dabs){
    if(dabs.length>2048)throw ArgumentError('マスク筆跡の上限');
    final result=highResolution(),w=result.width,h=result.height;
    for(final d in dabs){
      if(d.length!=5||d.any((v)=>!v.isFinite)||d[0]<0||d[0]>1||d[1]<0||d[1]>1||d[2]<=0||d[2]>.05||d[3]<0||d[3]>1||d[4]<0||d[4]>1)throw ArgumentError('不正なマスク筆跡');
      final cx=d[0]*w,cy=d[1]*h,r=d[2]*math.min(w,h),value=d[4]*255;
      for(var y=math.max(0,(cy-r).floor());y<=math.min(h-1,(cy+r).ceil());y++){for(var x=math.max(0,(cx-r).floor());x<=math.min(w-1,(cx+r).ceil());x++){
        final dx=x+.5-cx,dy=y+.5-cy;final dist=math.sqrt(dx*dx+dy*dy);if(dist>=r)continue;
        final i=y*w+x,weight=(1-dist/r)*d[3];result.pixels[i]=(result.pixels[i]+(value-result.pixels[i])*weight).round().clamp(0,255).toInt();
      }}
    }return result;
  }
  factory PhotoAdjustmentMask.white()=>PhotoAdjustmentMask(Uint8List(adjustmentMaskWidth*adjustmentMaskHeight)..fillRange(0,adjustmentMaskWidth*adjustmentMaskHeight,255));
  static PhotoAdjustmentMask? parse(List<String> fields){
    if(fields.length!=7||fields[3]!='mask'||!['0','1'].contains(fields[4]))return null;
    final density=int.tryParse(fields[5]),hex=fields[6];
    if(density==null||density<0||density>100||'$density'!=fields[5]||(hex.length!=adjustmentMaskWidth*adjustmentMaskHeight*2&&hex.length!=adjustmentMaskHDWidth*adjustmentMaskHDHeight*2)||!RegExp(r'^[0-9a-f]+$').hasMatch(hex))return null;
    final bytes=Uint8List(hex.length~/2);int nibble(int v)=>v<=57?v-48:v-87;
    for(var i=0;i<bytes.length;i++){bytes[i]=nibble(hex.codeUnitAt(i*2))*16+nibble(hex.codeUnitAt(i*2+1));}
    return PhotoAdjustmentMask(bytes,enabled:fields[4]=='1',density:density);
  }
  Map<String,dynamic> toJson(){const digits='0123456789abcdef';final hex=Uint8List(pixels.length*2);for(var i=0;i<pixels.length;i++){hex[2*i]=digits.codeUnitAt(pixels[i]>>4);hex[2*i+1]=digits.codeUnitAt(pixels[i]&15);}return {'enabled':enabled,'density':density,'pixels':String.fromCharCodes(hex)};}
  ui.Image toImage(){final rec=ui.PictureRecorder();paint(ui.Canvas(rec),Size(width.toDouble(),height.toDouble()));final pic=rec.endRecording();try{return pic.toImageSync(width,height);}finally{pic.dispose();}}
  void paint(Canvas canvas,Size size){
    final p=Paint()..isAntiAlias=false;final w=math.min(width,math.max(1,size.width.ceil())),h=math.min(height,math.max(1,size.height.ceil()));final sx=size.width/w,sy=size.height/h;
    int at(int x,int y)=>pixels[((y+.5)*height/h).floor()*width+((x+.5)*width/w).floor()];
    for(var y=0;y<h;y++){var x=0;while(x<w){final v=at(x,y);var end=x+1;while(end<w&&at(end,y)==v){end++;}p.color=Color.fromARGB(255,v,v,v);canvas.drawRect(Rect.fromLTRB(x*sx,y*sy,end*sx,(y+1)*sy),p);x=end;}}
  }
}
class PhotoDocumentAdjustment {
  const PhotoDocumentAdjustment(this.mode,this.a,this.b,{this.mask,this.channels,this.points,this.selective,this.lookup});
  // Ephemeral preview: retain all channel, curve and LUT settings verbatim.
  PhotoDocumentAdjustment withMask(PhotoAdjustmentMask value)=>PhotoDocumentAdjustment(mode,a,b,mask:value,channels:channels,points:points,selective:selective,lookup:lookup);
  // Mask is immutable for the lifetime of a settings dialog. The owner token guards it.
  String get previewSignature417=>'$mode/$a/$b/$channels/$points/$selective/$lookup';
  final String? lookup;
  final List<List<int>>? selective;
  final List<List<int>>? points;
  final List<(int,int)>? channels;
  final PhotoAdjustmentMask? mask;
  final String mode;final int a,b;
  int get shaderMode=>points!=null||mode=='color_balance'?13:channels!=null&&mode=='levels'?11:channels!=null&&mode=='curves'?12:mask?.active==true&&mode=='brightness_contrast'?1:mask?.active==true&&mode=='saturation'?2:mask?.active==true&&mode=='invert'?3:const {'lookup':19,'gradient_map':15,'channel_mixer':16,'photo_filter':17,'selective_color':18,'levels':4,'curves':5,'hue_saturation':6,'exposure':7,'black_white':8,'posterize':9,'threshold':10,'vibrance':14}[mode]??0;
  bool get nonlinear=>shaderMode!=0;
  int get saturation=>b~/201-100;
  int get lightness=>b%201-100;
  int get exposureOffset=>b~/1000-1000;
  int get exposureGamma=>b%1000;
  int weight(int i)=>(((i<3?a:b)>>((i%3)*8))&255)-100;
  static int packWeights(List<int> w)=>(w[0]+100)|((w[1]+100)<<8)|((w[2]+100)<<16);
  List<double> get shaderValues=>mode=='levels'?[inputBlack.toDouble(),inputWhite.toDouble(),outputBlack.toDouble(),outputWhite.toDouble(),gamma]:mode=='curves'?[point1.dx,point1.dy,point2.dx,point2.dy,1.0]:[a.toDouble(),b.toDouble(),0.0,0.0,1.0];
  int get inputBlack=>a&255;
  int get inputWhite=>b~/1000;
  int get outputBlack=>(a>>8)&255;
  int get outputWhite=>a>>16;
  double get gamma=>(b%1000)/100;
  Offset get point1=>Offset((a~/256)/255,(a%256)/255);
  Offset get point2=>Offset((b~/256)/255,(b%256)/255);
  static int packLevels(int black,int outBlack,int outWhite)=>black|(outBlack<<8)|(outWhite<<16);
  static int packPoint(int x,int y)=>x*256+y;
  static PhotoDocumentAdjustment? parse(String path){
    if(!photoAdjustmentPath(path))return null;final all=path.substring(photoAdjustmentPrefix.length).split('/');
    final maskIndex=all.indexOf('mask');final parts=maskIndex<0?all:all.sublist(0,maskIndex);
    if(parts.length!=3&&parts.length!=10&&parts.length!=8&&parts.length!=13&&parts.length!=5)return null;
    final mask=maskIndex<0?null:PhotoAdjustmentMask.parse([...parts.take(3),...all.sublist(maskIndex)]);if(maskIndex>=0&&mask==null)return null;
    if(parts[0]=='lookup'){final n=int.tryParse(parts[1]),b=int.tryParse(parts[2]);if(parts.length!=5||n==null||b==null||'$n'!=parts[1]||'$b'!=parts[2]||parts[3]!='cube'||!validCube415(n,parts[4])||(b!=0&&b!=1))return null;return PhotoDocumentAdjustment('lookup',n,b,mask:mask,lookup:parts[4]);}
    if(parts.length==5)return null;
    List<List<int>>? selective;
    if(parts.length==13){if(parts[0]!='selective_color'||parts[3]!='selective')return null;selective=[];for(final field in parts.skip(4)){final row=<int>[];for(final token in field.split(',')){final v=int.tryParse(token);if(v==null||'$v'!=token||v< -100||v>100)return null;row.add(v);}if(row.length!=4)return null;selective.add(row);}}
    if(parts[0]=='selective_color'&&selective==null)return null;
    List<List<int>>? points;
    if(parts.length==8){
      if(parts[0]!='curves'||parts[1]!='21845'||parts[2]!='43690'||parts[3]!='points')return null;
      points=[];for(final field in parts.skip(4)){final row=<int>[];for(final token in field.split(',')){final v=int.tryParse(token);if(v==null||'$v'!=token)return null;row.add(v);}if(!validCurvePoints411(row))return null;points.add(row);}
    }
    List<(int,int)>? channels;
    if(parts.length==10){if(parts[3]!='rgb'||!['levels','curves','color_balance','gradient_map','channel_mixer'].contains(parts[0]))return null;channels=[];for(var i=4;i<10;i+=2){if(['color_balance','gradient_map','channel_mixer'].contains(parts[0])){final x=int.tryParse(parts[i]),y=int.tryParse(parts[i+1]);if(x==null||y==null||'$x'!=parts[i]||'$y'!=parts[i+1]||!(parts[0]=='color_balance'?validBalance412(x,y):parts[0]=='channel_mixer'?validMixer413(x,y):x>=0&&x<=0xffffff&&y>=0&&y<255))return null;channels.add((x,y));}else{final r=parse('$photoAdjustmentPrefix${parts[0]}/${parts[i]}/${parts[i+1]}');if(r==null)return null;channels.add((r.a,r.b));}}}
    final a=int.tryParse(parts[1]),b=int.tryParse(parts[2]);if(a==null||b==null)return null;
    final mode=parts[0];if('$a'!=parts[1]||'$b'!=parts[2])return null;if(mode=='gradient_map'&&(channels==null||!validGradient413(channels)))return null;if(mode=='channel_mixer'&&channels==null)return null;if(mode=='brightness_contrast'&&a>=-150&&a<=150&&b>=-50&&b<=100||mode=='saturation'&&a>=-100&&a<=100&&b==0||mode=='invert'&&a==0&&b==0||mode=='levels'&&a>=0&&a<=0xffffff&&b>=0&&b<=255999&&(a&255)<b~/1000&&b%1000>=10&&((a>>8)&255)<=(a>>16)||mode=='curves'&&a>=0&&a<=65535&&b>=0&&b<=65535&&a~/256>0&&a~/256<b~/256&&b~/256<255||mode=='hue_saturation'&&a>=-180&&a<=180&&b>=0&&b<=40400||mode=='exposure'&&a>=-2000&&a<=2000&&b>=0&&b<=2000999&&b%1000>=10||mode=='black_white'&&a>=0&&a<=0xffffff&&b>=0&&b<=0xffffff||mode=='posterize'&&a>=2&&a<=255&&b==0||mode=='threshold'&&a>=1&&a<=255&&b==0||mode=='vibrance'&&a>=-100&&a<=100&&b>=-100&&b<=100||mode=='color_balance'&&(a==0||a==1)&&b==0||mode=='gradient_map'&&a>=0&&a<=0xffffff&&b>=0&&b<=0xffffff||mode=='channel_mixer'&&(a==0||a==1)&&b==0||mode=='photo_filter'&&a>=0&&a<=0xffffff&&b>=0&&b<=201&&parts.length==3||mode=='selective_color'&&(a==0||a==1)&&b==0&&selective!=null)return PhotoDocumentAdjustment(mode,a,b,mask:mask,channels:channels,points:points,selective:selective);return null;
  }
  static double whole(double x)=>(x.clamp(0.0,1.0)*255+.5).floor()/255;
  static double gammaTone(double u,double g){
    final c=1/g,q=2.2;if(g<=1||u<=0)return math.pow(u,c).toDouble();
    final slope=math.pow(2,g).toDouble(),join=math.pow((1-c/q)/(slope*(1-1/q)),1/(1-c)).toDouble();
    if(join<=0||u>=join)return math.pow(u,c).toDouble();
    return (slope*u-(slope*join-math.pow(join,c))*math.pow(u/join,q)).toDouble();
  }
  // Same natural cubic interpolation as the two nonlinear shader paths.
  double tone(double v){
    if(points!=null)return curveTable411(points![0])[(whole(v)*255).round()]/255;
    if(mode=='levels'){
      final u=whole((whole(v)*255-inputBlack)/(inputWhite-inputBlack));
      final t=whole(gammaTone(u,gamma));
      return whole((outputBlack+t*(outputWhite-outputBlack))/255);
    }
    if(mode!='curves')return v;
    final p=point1,q=point2,x=whole(v),h0=p.dx,h1=q.dx-p.dx,h2=1-q.dx;
    final r1=6*((q.dy-p.dy)/h1-p.dy/h0),r2=6*((1-q.dy)/h2-(q.dy-p.dy)/h1);
    final d1=2*(h0+h1),d2=2*(h1+h2),det=d1*d2-h1*h1;
    final m1=(r1*d2-h1*r2)/det,m2=(d1*r2-h1*r1)/det;
    final (lo,hi,yl,yh,ml,mh)=x>q.dx?(q.dx,1.0,q.dy,1.0,m2,0.0):x>p.dx?(p.dx,q.dx,p.dy,q.dy,m1,m2):(0.0,p.dx,0.0,p.dy,0.0,m1);
    final h=hi-lo,t=(x-lo)/h,s=1-t;
    return whole(s*yl+t*yh+((s*s*s-s)*ml+(t*t*t-t)*mh)*h*h/6);
  }
  List<double> get channelUniforms=>[for(final c in channels??const [(0,0),(0,0),(0,0)])... [c.$1.toDouble(),c.$2.toDouble()]];
  double channelTone(double v,int channel){if(points!=null){return composedCurveTables411(points!)[channel][(whole(v)*255).round()]/255;}final c=channels?[channel];return tone(c==null?v:PhotoDocumentAdjustment(mode,c.$1,c.$2).tone(v));}
  String summaryL10n(BuildContext context)=>mode=='lookup'?avsFormat822(context,'photo.adj.lookup',{'size':a,'interp':avsText822(context,b==1?'三線形':'四面体')}):mode=='photo_filter'?avsFormat822(context,'photo.adj.filter',{'density':b%101,'preserve':b>=101?avsText822(context,' / 輝度を保持'):''}):mode=='selective_color'?avsText822(context,a==1?'特定色域の選択（相対値）':'特定色域の選択（絶対値）'):mode=='gradient_map'?avsFormat822(context,'photo.adj.gradMap',{'n':2+(channels?.where((p)=>p.$2>0).length??0)}):mode=='channel_mixer'?avsText822(context,a==1?'チャンネルミキサー（モノクロ）':'チャンネルミキサー（RGB）'):mode=='color_balance'?avsFormat822(context,'photo.adj.colorBalance',{'preserve':a==1?avsText822(context,' / 輝度を保持'):''}):mode=='vibrance'?avsFormat822(context,'photo.adj.vibrance',{'v':a,'s':b}):points!=null?avsText822(context,'RGB＋R/G/B カーブ（制御点）'):channels!=null?avsText822(context,'RGB＋R/G/B 個別補正'):mode=='hue_saturation'?avsFormat822(context,'photo.adj.hsl',{'h':a,'s':saturation,'l':lightness}):mode=='exposure'?avsFormat822(context,'photo.adj.exposure',{'e':(a/100).toStringAsFixed(2),'o':(exposureOffset/1000).toStringAsFixed(3),'g':(exposureGamma/100).toStringAsFixed(2)}):mode=='black_white'?List.generate(6,weight).join(' / '):mode=='posterize'?avsFormat822(context,'photo.adj.posterize',{'n':a}):mode=='threshold'?avsFormat822(context,'photo.adj.threshold',{'n':a}):mode=='levels'?avsFormat822(context,'photo.adj.levels',{'ib':inputBlack,'g':gamma.toStringAsFixed(2),'iw':inputWhite,'ob':outputBlack,'ow':outputWhite}):mode=='curves'?'RGB • (${a~/256}, ${a%256}) / (${b~/256}, ${b%256})':mode=='invert'?avsText822(context,'階調反転'):mode=='saturation'?avsFormat822(context,'photo.adj.sat',{'s':a}):avsFormat822(context,'photo.adj.bc',{'b':a,'c':b});
  String get summary=>mode=='lookup'?'3D LUT $a³ / ${b==1?'三線形':'四面体'}':mode=='photo_filter'?'レンズフィルター / 濃度 ${b%101}%${b>=101?' / 輝度を保持':''}':mode=='selective_color'?'特定色域の選択（${a==1?'相対値':'絶対値'}）':mode=='gradient_map'?'グラデーションマップ（${2+(channels?.where((p)=>p.$2>0).length??0)} 色）':mode=='channel_mixer'?(a==1?'チャンネルミキサー（モノクロ）':'チャンネルミキサー（RGB）'):mode=='color_balance'?'シャドウ・中間調・ハイライト${a==1?' / 輝度を保持':''}':mode=='vibrance'?'自然な彩度（旧方式）: $a / 彩度: $b':points!=null?'RGB＋R/G/B カーブ（制御点）':channels!=null?'RGB＋R/G/B 個別補正': mode=='hue_saturation'?'色相: $a° / 彩度: $saturation / 明度: $lightness':mode=='exposure'?'露光量: ${(a/100).toStringAsFixed(2)} / オフセット: ${(exposureOffset/1000).toStringAsFixed(3)} / ガンマ: ${(exposureGamma/100).toStringAsFixed(2)}':mode=='black_white'?List.generate(6,weight).join(' / '):mode=='posterize'?'階調数: $a':mode=='threshold'?'しきい値: $a':mode=='levels'?'入力 $inputBlack / ${gamma.toStringAsFixed(2)} / $inputWhite、出力 $outputBlack / $outputWhite':mode=='curves'?'RGB • (${a~/256}, ${a%256}) / (${b~/256}, ${b%256})':mode=='invert'?'階調反転':mode=='saturation'?'彩度: $a':'明るさ: $a / コントラスト: $b';
  List<double> matrix(double opacity){
    if(nonlinear)throw StateError('nonlinear adjustment requires tone shader');
    final m=<double>[];final weight=opacity.clamp(0.0,1.0).toDouble();const luma=[.2126,.7152,.0722];
    for(var i=0;i<3;i++){
      for(var j=0;j<3;j++){
        final identity=i==j?1.0:0.0;
        final v=mode=='invert'?-identity:mode=='saturation'?identity*(1+a/100)-luma[j]*a/100:identity*(1+b/100);
        m.add(identity+(v-identity)*weight);
      }
      m.add(0);m.add((mode=='invert'?255.0:mode=='brightness_contrast'?a-127.5*b/100:0.0)*weight);
    }
    return [...m,0,0,0,1,0];
  }
}
bool photoDocumentIsolated(DockServices s){final f=s.transfers.node(s.folderFocus('image'));final meta=f?['legacy'];return f?['folder_kind']=='image'&&meta is Map&&meta['photo_isolated_group_v1']==true;}
Future<void> editPhotoDocumentAdjustment(BuildContext context,{String? mode,Json? layer})async{
  final s=DockServices.of(context),root=s.folderFocus('image'),rev=s.snapshot['revision'],b=s.raster;
  if(root==null||b==null||!s.writable||s.playing||b.controls.editing||b.controls.hasDraft||b.controls.hasCompositeDraft||!photoDocumentIsolated(s)||!s.transfers.editable(root))return;
  final old=layer==null?null:PhotoDocumentAdjustment.parse(layer['path'] as String);final kind=old?.mode??mode;if(kind==null||!photoAdjustmentSupported(kind))return;
  final id=layer?['id'] as String?;if(id!=null&&!s.transfers.editable(id))return;
  final selected=b.activeId;final selectedNode=s.transfers.node(selected);final above=selectedNode?['parent']==root&&selectedNode?['asset']!=null?selected:null;
  // Existing layer only: no temporary project assets or commands during the dialog.
  final previewOwner=Object(),previewEpoch=b.controls.projectEpoch;
  var previewOpen=true;
  void preview(PhotoDocumentAdjustment recipe){
    if(!previewOpen||id==null||old==null||!context.mounted)return;
    final now=DockServices.of(context);
    if(!now.writable||now.playing||now.snapshot['revision']!=rev||now.folderFocus('image')!=root||now.raster?.controls.projectEpoch!=previewEpoch||!now.transfers.editable(id)){
      b.controls.clearAdjustmentPreview417(previewOwner);return;
    }
    if(recipe.mode=='gradient_map'&&!validGradient413(recipe.channels??const [])){b.controls.clearAdjustmentPreview417(previewOwner);return;}
    b.controls.setAdjustmentPreview417(previewOwner,id,rev as int,previewEpoch,recipe);
  }
  final ValueChanged<PhotoDocumentAdjustment>? onPreview=id==null||old==null?null:preview;
  Future<T?> present<T>(WidgetBuilder builder)async{
    try{return await showDialog<T>(context:context,builder:builder,barrierColor:onPreview==null?null:Colors.black26);}
    finally{previewOpen=false;b.controls.clearAdjustmentPreview417(previewOwner);}
  }
  if(kind=='lookup'){
    final result=await present<CubeSettings415>((_)=>CubeDialog415(initial:old==null||old.lookup==null?null:CubeSettings415(old.a,old.b==1,old.lookup!),onPreview:onPreview==null?null:(v)=>onPreview.call(PhotoDocumentAdjustment('lookup',v.size,v.linear?1:0,lookup:v.hex,mask:old?.mask))));
    if(result==null||!context.mounted)return;final now=DockServices.of(context);if(!now.writable||now.playing||now.snapshot['revision']!=rev||now.folderFocus('image')!=root||now.raster?.controls.projectEpoch!=previewEpoch||(id!=null&&!now.transfers.editable(id)))return;
    now.raster?.controls.targetPixels();now.command({'op':id==null?'create_photo_lookup':'edit_photo_lookup',if(id==null)...{'folder':root,'above':above}else 'id':id,'size':result.size,'linear':result.linear,'hex':result.hex,'expected_revision':rev});return;
  }
  if(kind=='selective_color'){
    final result=await present<(bool,List<List<int>>)>((_)=>_SelectiveDialog414(old:old,onPreview:onPreview));
    if(result==null||!context.mounted)return;final now=DockServices.of(context);if(!now.writable||now.playing||now.snapshot['revision']!=rev||now.folderFocus('image')!=root||now.raster?.controls.projectEpoch!=previewEpoch||(id!=null&&!now.transfers.editable(id)))return;
    now.raster?.controls.targetPixels();now.command({'op':id==null?'create_photo_selective_adjustment':'edit_photo_selective_adjustment',if(id==null)...{'folder':root,'above':above}else 'id':id,'relative':result.$1,'rows':result.$2,'expected_revision':rev});return;
  }
  if(kind=='curves'){
    final points=await present<List<List<int>>>((_)=>_CurvePointsDialog411(old:old,onPreview:onPreview));
    if(points==null||!context.mounted)return;
    final now=DockServices.of(context);if(!now.writable||now.playing||now.snapshot['revision']!=rev||now.folderFocus('image')!=root||now.raster?.controls.projectEpoch!=previewEpoch||(id!=null&&!now.transfers.editable(id)))return;
    now.raster?.controls.targetPixels();now.command({'op':id==null?'create_photo_curve_points':'edit_photo_curve_points',if(id==null)...{'folder':root,'above':above}else 'id':id,'points':[for(final row in points) [...row,...List<int>.filled(16-row.length,-1)]],'expected_revision':rev});return;
  }
  final result=await present<(int,int,List<(int,int)>?)>((ctx)=>_PhotoAdjustmentDialog(mode:kind,old:old,onPreview:onPreview));
  if(result==null||!context.mounted)return;final now=DockServices.of(context);if(!now.writable||now.playing||now.snapshot['revision']!=rev||now.folderFocus('image')!=root||now.raster?.controls.projectEpoch!=previewEpoch||(id!=null&&!now.transfers.editable(id)))return;
  now.raster?.controls.targetPixels();now.command({'op':result.$3!=null?(id==null?'create_photo_channel_adjustment':'edit_photo_channel_adjustment'):(id==null?'create_photo_adjustment':'edit_photo_adjustment'),if(id==null)...{'folder':root,'above':above}else 'id':id,'mode':kind,'a':result.$1,'b':result.$2,if(result.$3!=null)'channels':[for(final c in result.$3!) [c.$1,c.$2]],'expected_revision':rev});
}

/// Dialog-based grayscale mask editing. Each confirmed edit is one shared history step.
Future<void> editPhotoAdjustmentMask(BuildContext context,Json layer,{String action='edit'})async{
  final s=DockServices.of(context),root=s.folderFocus('image'),rev=s.snapshot['revision'],b=s.raster,id=layer['id'] as String;
  if(root==null||b==null||!s.writable||s.playing||b.controls.editing||b.controls.hasDraft||b.controls.hasCompositeDraft||!s.transfers.editable(id)||layer['parent']!=root)return;
  final recipe=PhotoDocumentAdjustment.parse(layer['path'] as String);if(recipe==null)return;
  final old=recipe.mask;PhotoAdjustmentMask? result;
  if(action=='remove'){if(old==null)return;}
  else if(action=='toggle'){if(old==null)return;result=PhotoAdjustmentMask(old.pixels,enabled:!old.enabled,density:old.density);}
  else if(action=='invert'){if(old==null)return;result=PhotoAdjustmentMask(Uint8List.fromList(old.pixels.map((v)=>255-v).toList()),enabled:old.enabled,density:old.density);}
  else{result=await showDialog<PhotoAdjustmentMask>(context:context,builder:(ctx)=>_AdjustmentMaskDialog(mask:(old??PhotoAdjustmentMask.white()).highResolution()));if(result==null)return;}
  if(!context.mounted)return;final now=DockServices.of(context);if(!now.writable||now.playing||now.snapshot['revision']!=rev||now.folderFocus('image')!=root||!now.transfers.editable(id))return;
  now.command({'op':'set_photo_adjustment_mask','id':id,'mask':result?.toJson(),'expected_revision':rev});
}
class PhotoAdjustmentMaskThumbnail extends StatelessWidget{
 const PhotoAdjustmentMaskThumbnail({super.key,required this.mask});final PhotoAdjustmentMask mask;
 @override Widget build(BuildContext context)=>CustomPaint(painter:_AdjustmentMaskPainter(mask,0));
}
class _AdjustmentMaskPainter extends CustomPainter{
 const _AdjustmentMaskPainter(this.mask,this.revision);final PhotoAdjustmentMask mask;final int revision;
 @override void paint(Canvas c,Size s){mask.paint(c,s);if(!mask.enabled){c.drawLine(Offset.zero,Offset(s.width,s.height),Paint()..color=Colors.red..strokeWidth=2);c.drawLine(Offset(s.width,0),Offset(0,s.height),Paint()..color=Colors.red..strokeWidth=2);}}
 @override bool shouldRepaint(covariant _AdjustmentMaskPainter old)=>old.revision!=revision||old.mask!=mask;
}
class _AdjustmentMaskDialog extends StatefulWidget{
 const _AdjustmentMaskDialog({required this.mask});final PhotoAdjustmentMask mask;
 @override State<_AdjustmentMaskDialog> createState()=>_AdjustmentMaskDialogState();
}
class _AdjustmentMaskDialogState extends State<_AdjustmentMaskDialog>{
 late final int maskWidth=widget.mask.width,maskHeight=widget.mask.height;
 late Uint8List pixels=Uint8List.fromList(widget.mask.pixels);late bool enabled=widget.mask.enabled;late int density=widget.mask.density;
 bool white=false;double radius=32,opacity=1;int revision=0;Offset? last;
 final pointers=<int,Offset>{};int? paintPointer;bool blocked=false;Uint8List? before;
 PhotoAdjustmentMask get mask=>PhotoAdjustmentMask(pixels,enabled:enabled,density:density);
 void paintAt(Offset at,Size size,double pressure){
   final p=Offset(at.dx/size.width*maskWidth,at.dy/size.height*maskHeight);
   final from=last??p,d=(p-from).distance;final steps=math.max(1,(d/math.max(1.0,radius*.2)).ceil());
   for(var j=1;j<=steps;j++){
     final q=Offset.lerp(from,p,j/steps)!;
     final x0=math.max(0,(q.dx-radius).floor()),x1=math.min(maskWidth-1,(q.dx+radius).ceil()),y0=math.max(0,(q.dy-radius).floor()),y1=math.min(maskHeight-1,(q.dy+radius).ceil());
     for(var y=y0;y<=y1;y++){for(var x=x0;x<=x1;x++){final k=(Offset(x+.5,y+.5)-q).distance/radius;if(k>=1)continue;final w=(1-k).clamp(0.0,1.0)*opacity*pressure;final i=y*maskWidth+x;pixels[i]=(pixels[i]+((white?255:0)-pixels[i])*w).round().clamp(0,255).toInt();}}
   }
   last=p;setState(()=>revision++);
 }
 void down(PointerDownEvent e,Size size){if(e.kind==ui.PointerDeviceKind.mouse&&(e.buttons&1)==0)return;pointers[e.pointer]=e.localPosition;if(pointers.length>1){if(before!=null)pixels=before!;blocked=true;last=null;paintPointer=null;before=null;setState(()=>revision++);return;}if(blocked)return;paintPointer=e.pointer;before=Uint8List.fromList(pixels);last=null;paintAt(e.localPosition,size,pressure(e));}
 double pressure(PointerEvent e)=>e.pressureMax>e.pressureMin?((e.pressure-e.pressureMin)/(e.pressureMax-e.pressureMin)).clamp(.05,1.0).toDouble():1.0;
 void end(PointerEvent e,{bool cancel=false}){pointers.remove(e.pointer);if(e.pointer==paintPointer){if(cancel&&before!=null){pixels=before!;setState(()=>revision++);}last=null;paintPointer=null;before=null;}if(pointers.isEmpty)blocked=false;}
 @override Widget build(BuildContext context)=>CallbackShortcuts(bindings:{const SingleActivator(LogicalKeyboardKey.keyD):()=>setState(()=>white=false),const SingleActivator(LogicalKeyboardKey.keyX):()=>setState(()=>white=!white)},child:Focus(autofocus:true,child:AlertDialog(title: Text(avsMessage822(context,'gui.e02b0abd652d8f17')),content:SizedBox(width:440,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   Text(avsFormat822(context,'format.13666f4f23996d87',{'v1': (maskWidth).toString(), 'v2': (maskHeight).toString()})),
   AspectRatio(aspectRatio:16/9,child:LayoutBuilder(builder:(ctx,c){final size=Size(c.maxWidth,c.maxHeight);return Listener(behavior:HitTestBehavior.opaque,onPointerDown:(e)=>down(e,size),onPointerMove:(e){if(!blocked&&e.pointer==paintPointer)paintAt(e.localPosition,size,pressure(e));},onPointerUp:(e)=>end(e),onPointerCancel:(e)=>end(e,cancel:true),child:CustomPaint(painter:_AdjustmentMaskPainter(mask,revision)));})),
   Row(children:[ChoiceChip(label: Text(avsMessage822(context,'gui.68188c54c737e698')),selected:!white,onSelected:(_)=>setState(()=>white=false)),const SizedBox(width:8),ChoiceChip(label: Text(avsMessage822(context,'gui.f95c862b4edf22ba')),selected:white,onSelected:(_)=>setState(()=>white=true))]),
   Text(avsFormat822(context,'format.81327c7c464b8997',{'v1': (radius.round()).toString()})),Slider(value:radius,min:1,max:128,onChanged:(v)=>setState(()=>radius=v)),
   Text(avsFormat822(context,'format.c4875ad3ab02b26e',{'v1': ((opacity * 100).round()).toString()})),Slider(value:opacity,min:.05,max:1,onChanged:(v)=>setState(()=>opacity=v)),
   Text(avsFormat822(context,'format.cbae6171a1294e8f',{'v1': (density).toString()})),Slider(value:density.toDouble(),min:0,max:100,divisions:100,onChanged:(v)=>setState(()=>density=v.round())),
   CheckboxListTile(value:enabled,onChanged:(v)=>setState(()=>enabled=v??true),title: Text(avsMessage822(context,'gui.7082c95603c2f858'))),
   Wrap(children:[TextButton(onPressed:()=>setState((){pixels.fillRange(0,pixels.length,255);revision++;}),child: Text(avsMessage822(context,'gui.74d5ed1741bfb247'))),TextButton(onPressed:()=>setState((){pixels.fillRange(0,pixels.length,0);revision++;}),child: Text(avsMessage822(context,'gui.883e35debafe58f6'))),TextButton(onPressed:()=>setState((){for(var i=0;i<pixels.length;i++){pixels[i]=255-pixels[i];}revision++;}),child: Text(avsMessage822(context,'gui.9e92bd92171722d2')))]),
 ]))),actions:[TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),FilledButton(onPressed:()=>Navigator.pop(context,mask),child:const Text('OK'))])));
}

class _PhotoAdjustmentDialog extends StatefulWidget {
 const _PhotoAdjustmentDialog({required this.mode,this.old,this.onPreview});
 final String mode;final PhotoDocumentAdjustment? old;final ValueChanged<PhotoDocumentAdjustment>? onPreview;
 @override State<_PhotoAdjustmentDialog> createState()=>_PhotoAdjustmentDialogState();
}
class _PhotoAdjustmentDialogState extends State<_PhotoAdjustmentDialog>{
 late int a=widget.old?.a??(widget.mode=='levels'?PhotoDocumentAdjustment.packLevels(0,0,255):widget.mode=='curves'?85*257:widget.mode=='black_white'?PhotoDocumentAdjustment.packWeights([40,60,40]):widget.mode=='posterize'?4:widget.mode=='threshold'?128:widget.mode=='color_balance'?1:widget.mode=='photo_filter'?0xec8a00:0);
 late int b=widget.old?.b??(widget.mode=='levels'?255100:widget.mode=='curves'?170*257:widget.mode=='hue_saturation'?20200:widget.mode=='exposure'?1000100:widget.mode=='black_white'?PhotoDocumentAdjustment.packWeights([60,20,80]):widget.mode=='gradient_map'?0xffffff:widget.mode=='photo_filter'?126:0);
 late List<List<double>> mapStops=[[0,a.toDouble()],for(final row in widget.old?.channels??const <(int,int)>[])if(row.$2>0)[row.$2/255,row.$1.toDouble()],[1,b.toDouble()]];
 int mixerChannel=0;
 late List<(int,int)> mixerSettings=List.of(widget.old?.channels??mixerIdentity413());
 List<int> get mixerWeights=>unpackMixer413(mixerSettings[a==1?0:mixerChannel]);
 void setMixer(int i,int v){final row=mixerWeights;row[i]=v;mixerSettings[a==1?0:mixerChannel]=packMixer413(row);}
 int balanceRange=1;
 late final List<(int,int)> balanceSettings=List.of(widget.old?.channels??List.filled(3,(0x646464,0)));
 int balanceValue(int i)=>((balanceSettings[balanceRange].$1>>(8*i))&255)-100;
 void setBalance(int i,int value){final p=balanceSettings[balanceRange].$1;balanceSettings[balanceRange]=((p&~(255<<(8*i)))|((value+100)<<(8*i)),0);}
 int? dragged;
 int channel=0;
 bool get isTone=>widget.mode=='levels'||widget.mode=='curves';
 (int,int) get identity=>widget.mode=='levels'?(PhotoDocumentAdjustment.packLevels(0,0,255),255100):(85*257,170*257);
 late final List<(int,int)> channelSettings=[(a,b),...(widget.old?.channels??List.filled(3,identity))];
 void switchChannel(int next){setState((){channelSettings[channel]=(a,b);channel=next;a=channelSettings[next].$1;b=channelSettings[next].$2;dragged=null;});}
 (int,int,List<(int,int)>?) result(){if(widget.mode=='gradient_map'){final rows=[for(final s in mapStops.skip(1).take(mapStops.length-2))(s[1].toInt(),(s[0]*255).round())];return (mapStops.first[1].toInt(),mapStops.last[1].toInt(),[...rows,...List.filled(3-rows.length,(0,0))]);}if(widget.mode=='channel_mixer')return (a,0,mixerSettings);if(widget.mode=='color_balance')return (a,0,balanceSettings);if(!isTone)return (a,b,null);channelSettings[channel]=(a,b);return (channelSettings[0].$1,channelSettings[0].$2,channelSettings.sublist(1));}
 PhotoDocumentAdjustment get recipe=>PhotoDocumentAdjustment(widget.mode,a,b);
 Widget slider(String name,int value,int min,int max,ValueChanged<int> onChanged,{String? display})=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('${avsText822(context,name)}: ${display??value}'),Slider(value:value.toDouble(),min:min.toDouble(),max:max.toDouble(),divisions:max-min,onChanged:(v)=>setState(()=>onChanged(v.round())))]);
 void levels({int? black,int? white,int? ob,int? ow,int? g}){final r=recipe;a=PhotoDocumentAdjustment.packLevels(black??r.inputBlack,ob??r.outputBlack,ow??r.outputWhite);b=(white??r.inputWhite)*1000+(g??(r.gamma*100).round());}
 void movePoint(Offset p,Size size,{bool begin=false}){
  final x=(p.dx/size.width*255).round().clamp(1,254).toInt(),y=((1-p.dy/size.height)*255).round().clamp(0,255).toInt();
  if(begin){final q=Offset(p.dx/size.width,1-p.dy/size.height);dragged=(q-recipe.point1).distance<=(q-recipe.point2).distance?0:1;}
  setState((){if(dragged==0){a=PhotoDocumentAdjustment.packPoint(x.clamp(1,b~/256-1).toInt(),y);}else if(dragged==1){b=PhotoDocumentAdjustment.packPoint(x.clamp(a~/256+1,254).toInt(),y);}});
 }
 @override Widget build(BuildContext context){final r=recipe,kind=widget.mode;if(isTone){channelSettings[channel]=(a,b);}
  if(widget.onPreview!=null){final v=result(),draft=PhotoDocumentAdjustment(kind,v.$1,v.$2,channels:v.$3==null?null:List.of(v.$3!),mask:widget.old?.mask);WidgetsBinding.instance.addPostFrameCallback((_){if(mounted)widget.onPreview?.call(draft);});}
  return AlertDialog(title:Text(avsText822(context,photoAdjustmentMenu.firstWhere((e)=>e.$1==kind,orElse:()=>('saturation','色相・彩度（旧彩度）…')).$2)),content:SizedBox(width:370,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   Text(avsMessage822(context,'gui.b3593213bf31d18c')),
  if(widget.onPreview!=null) Text(avsMessage822(context,'gui.bd473db5a6fa9b31')),
  if(kind=='levels'||kind=='curves')...[const SizedBox(height:8),DropdownButton<int>(value:channel,isExpanded:true,onChanged:(v){if(v!=null)switchChannel(v);},items:[for(var i=0;i<4;i++)DropdownMenuItem(value:i,child:Text(avsFormat822(context,'format.d06eab2d164f778f',{'v1': (avsText822(context,const ['RGB','レッド','グリーン','ブルー'][i])).toString()})))]),AspectRatio(aspectRatio:kind=='curves'?1:2,child:LayoutBuilder(builder:(context,c){final size=Size(c.maxWidth,c.maxHeight);return GestureDetector(behavior:HitTestBehavior.opaque,onPanStart:kind=='curves'?(e)=>movePoint(e.localPosition,size,begin:true):null,onPanUpdate:kind=='curves'?(e)=>movePoint(e.localPosition,size):null,onPanEnd:(_)=>dragged=null,onPanCancel:()=>dragged=null,child:CustomPaint(painter:_PhotoToneGraph(r,Theme.of(context).colorScheme.onSurface,[Theme.of(context).colorScheme.primary,Colors.red,Colors.green,Colors.blue][channel])));})),
   if(kind=='levels')...[slider('入力 黒',r.inputBlack,0,254,(v)=>levels(black:math.min(v,r.inputWhite-1))),slider('中間調 ガンマ',(r.gamma*100).round(),10,999,(v)=>levels(g:v),display:r.gamma.toStringAsFixed(2)),slider('入力 白',r.inputWhite,1,255,(v)=>levels(white:math.max(v,r.inputBlack+1))),slider('出力 黒',r.outputBlack,0,255,(v)=>levels(ob:math.min(v,r.outputWhite))),slider('出力 白',r.outputWhite,0,255,(v)=>levels(ow:math.max(v,r.outputBlack)))]
   else ...[Text(r.summaryL10n(context)), Text(avsMessage822(context,'gui.8f627c8f2b5b9f99'))],
   TextButton(onPressed:()=>setState((){a=kind=='levels'?PhotoDocumentAdjustment.packLevels(0,0,255):85*257;b=kind=='levels'?255100:170*257;}),child: Text(avsMessage822(context,'gui.7809b95f5e8c803f'))),
   TextButton(onPressed:()=>setState((){for(var i=0;i<4;i++){channelSettings[i]=identity;}a=identity.$1;b=identity.$2;}),child: Text(avsMessage822(context,'gui.32962abc9c1c9470'))),
  ]else if(kind=='hue_saturation')...[ Text(avsMessage822(context,'gui.53381ef02c85999a')),slider('色相',a,-180,180,(v)=>a=v,display:'$a°'),slider('彩度',r.saturation,-100,100,(v)=>b=(v+100)*201+r.lightness+100),slider('明度',r.lightness,-100,100,(v)=>b=(r.saturation+100)*201+v+100),TextButton(onPressed:()=>setState((){a=0;b=20200;}),child: Text(avsMessage822(context,'gui.1a7caec234151169')))]
  else if(kind=='exposure')...[slider('露光量',a,-2000,2000,(v)=>a=v,display:(a/100).toStringAsFixed(2)),slider('オフセット',r.exposureOffset,-1000,1000,(v)=>b=(v+1000)*1000+r.exposureGamma,display:(r.exposureOffset/1000).toStringAsFixed(3)),slider('ガンマ補正',r.exposureGamma,10,999,(v)=>b=(r.exposureOffset+1000)*1000+v,display:(r.exposureGamma/100).toStringAsFixed(2)),TextButton(onPressed:()=>setState((){a=0;b=1000100;}),child: Text(avsMessage822(context,'gui.1a7caec234151169')))]
  else if(kind=='black_white')...[for(var i=0;i<6;i++)slider(avsText822(context,const ['レッド','イエロー','グリーン','シアン','ブルー','マゼンタ'][i]),r.weight(i),-100,155,(v){final w=List.generate(6,r.weight);w[i]=v;a=PhotoDocumentAdjustment.packWeights(w.sublist(0,3));b=PhotoDocumentAdjustment.packWeights(w.sublist(3));}),TextButton(onPressed:()=>setState((){a=PhotoDocumentAdjustment.packWeights([40,60,40]);b=PhotoDocumentAdjustment.packWeights([60,20,80]);}),child: Text(avsMessage822(context,'gui.1a7caec234151169')))]
  else if(kind=='color_balance')...[DropdownButton<int>(value:balanceRange,isExpanded:true,items:[for(var i=0;i<3;i++)DropdownMenuItem(value:i,child:Text(avsText822(context,const ['シャドウ','中間調','ハイライト'][i])))],onChanged:(v){if(v!=null)setState(()=>balanceRange=v);}),for(var i=0;i<3;i++)slider(avsText822(context,const ['シアン ↔ レッド','マゼンタ ↔ グリーン','イエロー ↔ ブルー'][i]),balanceValue(i),-100,100,(v)=>setBalance(i,v)),CheckboxListTile(contentPadding:EdgeInsets.zero,title: Text(avsMessage822(context,'gui.a22d77a0ec135688')),value:a==1,onChanged:(v)=>setState(()=>a=v==true?1:0)),TextButton(onPressed:()=>setState(()=>balanceSettings[balanceRange]=(0x646464,0)),child: Text(avsMessage822(context,'gui.51a67b851ecb10ff'))),TextButton(onPressed:()=>setState((){for(var i=0;i<3;i++)balanceSettings[i]=(0x646464,0);a=1;}),child: Text(avsMessage822(context,'gui.a8c36c9db7c19f44')))]
  else if(kind=='photo_filter')...[Row(children:[ Text(avsMessage822(context,'gui.b6179378fe665b5b')),const Spacer(),InkWell(onTap:()async{final color=await showColorCircle(context,Color(0xff000000|a));if(color!=null&&mounted)setState(()=>a=color.toARGB32()&0xffffff);},child:Container(width:48,height:30,color:Color(0xff000000|a),child:const Icon(Icons.colorize,size:17))) ]),slider('濃度',b%101,0,100,(v)=>b=(b>=101?101:0)+v,display:'${b%101}%'),CheckboxListTile(contentPadding:EdgeInsets.zero,title: Text(avsMessage822(context,'gui.a22d77a0ec135688')),value:b>=101,onChanged:(v)=>setState(()=>b=b%101+(v==true?101:0))),TextButton(onPressed:()=>setState((){a=0xec8a00;b=126;}),child: Text(avsMessage822(context,'gui.1a7caec234151169')))]
  else if(kind=='gradient_map')...[PhotoGradientStopsEditor(ramp:PhotoGradientRamp(0,0xffffff,1,mapStops,const []),enabled:true,colorOnly:true,onChanged:(colors,_)=>setState(()=>mapStops=colors)),TextButton(onPressed:()=>setState(()=>mapStops=[for(final s in mapStops.reversed)[(255-(s[0]*255).round())/255,s[1]]]),child: Text(avsMessage822(context,'gui.9f5e2bd93cc9fad6'))),TextButton(onPressed:()=>setState(()=>mapStops=[[0,0],[1,16777215]]),child: Text(avsMessage822(context,'gui.1a7caec234151169')))]
  else if(kind=='channel_mixer')...[CheckboxListTile(contentPadding:EdgeInsets.zero,title: Text(avsMessage822(context,'gui.969beae69850e363')),value:a==1,onChanged:(v)=>setState(()=>a=v==true?1:0)),if(a==0)DropdownButton<int>(value:mixerChannel,isExpanded:true,items:[for(var i=0;i<3;i++)DropdownMenuItem(value:i,child:Text(avsFormat822(context,'format.9ebd357b3dcb7aa3',{'v1': (avsText822(context,const ['レッド','グリーン','ブルー'][i])).toString()})))],onChanged:(v){if(v!=null)setState(()=>mixerChannel=v);}),if(a==1) Text(avsMessage822(context,'gui.d7f1e99c4e603d11')),for(var i=0;i<4;i++)slider(avsText822(context,const ['レッド','グリーン','ブルー','定数'][i]),mixerWeights[i],-200,200,(v)=>setMixer(i,v),display:'${mixerWeights[i]}%'),Text(avsFormat822(context,'format.35cd70c59362ba08',{'v1': (mixerWeights.take(3).reduce((x, y) => x + y)).toString()})),TextButton(onPressed:()=>setState(()=>mixerSettings=mixerIdentity413()),child: Text(avsMessage822(context,'gui.a8c36c9db7c19f44')))]
  else if(kind=='vibrance')...[ Text(avsMessage822(context,'gui.cb2a27f33558e300')),slider('自然な彩度',a,-100,100,(v)=>a=v),slider('彩度',b,-100,100,(v)=>b=v),TextButton(onPressed:()=>setState((){a=0;b=0;}),child: Text(avsMessage822(context,'gui.1a7caec234151169')))]
  else if(kind=='posterize')slider('階調数',a,2,255,(v)=>a=v)
  else if(kind=='threshold')slider('しきい値',a,1,255,(v)=>a=v)
  else if(kind!='invert')...[slider(kind=='saturation'?'彩度':'明るさ',a,kind=='saturation'?-100:-150,kind=='saturation'?100:150,(v)=>a=v),if(kind=='brightness_contrast')slider('コントラスト',b,-50,100,(v)=>b=v)],
 ]))),actions:[TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),FilledButton(onPressed:()=>Navigator.pop(context,result()),child:const Text('OK'))]);}
}
class _PhotoToneGraph extends CustomPainter{
 const _PhotoToneGraph(this.recipe,this.ink,this.highlight);final PhotoDocumentAdjustment recipe;final Color ink,highlight;
 @override void paint(Canvas canvas,Size size){
  final rect=Offset.zero&size;canvas.drawRect(rect,Paint()..color=ink.withAlpha(18));final grid=Paint()..color=ink.withAlpha(70)..strokeWidth=1;
  for(var i=0;i<=4;i++){final x=size.width*i/4,y=size.height*i/4;canvas.drawLine(Offset(x,0),Offset(x,size.height),grid);canvas.drawLine(Offset(0,y),Offset(size.width,y),grid);}
  canvas.drawLine(Offset(0,size.height),Offset(size.width,0),grid);
  final curve=Path();for(var i=0;i<=255;i++){final x=i*size.width/255,y=(1-recipe.tone(i/255))*size.height;if(i==0){curve.moveTo(x,y);}else{curve.lineTo(x,y);}}
  canvas.drawPath(curve,Paint()..color=highlight..strokeWidth=2..style=PaintingStyle.stroke);
  if(recipe.mode=='curves')for(final p in [recipe.point1,recipe.point2]){canvas.drawCircle(Offset(p.dx*size.width,(1-p.dy)*size.height),5,Paint()..color=highlight);}
 }
 @override bool shouldRepaint(covariant _PhotoToneGraph old)=>old.recipe.a!=recipe.a||old.recipe.b!=recipe.b||old.ink!=ink||old.highlight!=highlight;
}


/// 8-bit natural cubic spline. Keep editable points, not just the rendered table.
bool validCurvePoints411(List<int> p)=>p.length>=2&&p.length<=16&&p.every((v)=>v>=0&&v<=65535)&&p.first~/256==0&&p.last~/256==255&&List.generate(p.length-1,(i)=>p[i]~/256<p[i+1]~/256).every((v)=>v);
List<int> curveTable411(List<int> p){
 if(!validCurvePoints411(p))throw ArgumentError('Invalid curve points');
 final n=p.length,x=p.map((v)=>(v~/256).toDouble()).toList(),y=p.map((v)=>(v%256).toDouble()).toList();
 final c=List<double>.filled(n,0),d=List<double>.filled(n,0),m=List<double>.filled(n,0);
 for(var i=1;i<n-1;i++){final h0=x[i]-x[i-1],h1=x[i+1]-x[i],den=2*(h0+h1)-h0*c[i-1];c[i]=h1/den;d[i]=(6*((y[i+1]-y[i])/h1-(y[i]-y[i-1])/h0)-h0*d[i-1])/den;}
 for(var i=n-2;i>0;i--){m[i]=d[i]-c[i]*m[i+1];}
 var i=0;return List.generate(256,(k){while(i<n-2&&k>x[i+1]){i++;}final h=x[i+1]-x[i],t=(k-x[i])/h,s=1-t;return (s*y[i]+t*y[i+1]+((s*s*s-s)*m[i]+(t*t*t-t)*m[i+1])*h*h/6).clamp(0.0,255.0).round();});
}
List<List<int>> composedCurveTables411(List<List<int>> points){final tables=points.map(curveTable411).toList();return List.generate(3,(i)=>[for(final v in tables[i+1]) tables[0][v]]);}
ui.Image curveImage411(List<List<int>> points){
 return adjustmentTableImage412(composedCurveTables411(points));
}
ui.Image adjustmentTableImage412(List<List<int>> t){
 final rec=ui.PictureRecorder(),p=Paint()..isAntiAlias=false;final c=ui.Canvas(rec);
 for(var i=0;i<256;i++){p.color=Color.fromARGB(255,t[0][i],t[1][i],t[2][i]);c.drawRect(Rect.fromLTWH(i.toDouble(),0,1,1),p);}
 final pic=rec.endRecording();try{return pic.toImageSync(256,1);}finally{pic.dispose();}
}
bool validGradient413(List<(int,int)> rows){var last=0;var padding=false;for(final r in rows){if(r.$2==0){if(r.$1!=0)return false;padding=true;}else{if(padding||r.$2<=last||r.$2>=255||r.$1<0||r.$1>0xffffff)return false;last=r.$2;}}return rows.length==3;}
bool validMixer413(int a,int b)=>a>=0&&a<401*401&&b>=0&&b<401*401;
(int,int) packMixer413(List<int> v)=>(v[0]+200+(v[1]+200)*401,v[2]+200+(v[3]+200)*401);
List<int> unpackMixer413((int,int) p)=>[p.$1%401-200,p.$1~/401-200,p.$2%401-200,p.$2~/401-200];
List<(int,int)> mixerIdentity413()=>List.generate(3,(i)=>packMixer413(List.generate(4,(j)=>i==j?100:0)));
// Same folded color balance curve as Rust, using the existing RGB lookup texture.
bool validBalance412(int a,int b)=>b==0&&a>=0&&a<=0xffffff&&List.generate(3,(i)=>((a>>(8*i))&255)<=200).every((v)=>v);
List<List<int>> balanceTables412(List<(int,int)> pairs,bool preserve){
 final t=pairs.map((p)=>List.generate(3,(i)=>(((p.$1>>(8*i))&255)-100).toDouble())).toList();
 double hi(List<double> r)=>r.reduce((a,b)=>math.max(a,b).toDouble());double lo(List<double> r)=>r.reduce((a,b)=>math.min(a,b).toDouble());
 return List.generate(3,(c){final s=t[0][c],m=t[1][c],h=t[2][c];final black=preserve?hi(t[0])-s:math.max(0.0,-s),white=preserve?h-lo(t[2]):math.max(0.0,h),mid=preserve?m-(hi(t[1])+lo(t[1]))/2:m+(s+h)/2;
 final b=black/255,w=1-white/255,g=math.pow(2,mid/100).toDouble(),e=1/g,slope=math.pow(2,g).toDouble();final join=g>1?math.min(1.0,2*math.pow(slope,1/(e-1)).toDouble()):0.0;
 return List.generate(256,(i){final v=i/255;if(v>=w)return 255;if(v<=b)return 0;final u=(v-b)/(w-b);double y;if(join>0&&u<join){final t=u/join,t2=t*t,t3=t2*t;y=(t3-2*t2+t)*join*slope+(3*t2-2*t3)*math.pow(join,e).toDouble()+(t3-t2)*join*e*math.pow(join,e-1).toDouble();}else{y=math.pow(u,e).toDouble();}return (y.clamp(0.0,1.0)*255).round();});});
}
ui.Image balanceImage412(PhotoDocumentAdjustment recipe)=>adjustmentTableImage412(balanceTables412(recipe.channels??List.filled(3,(0x646464,0)),recipe.a==1));
class _CurvePointsDialog411 extends StatefulWidget{
 const _CurvePointsDialog411({this.old,this.onPreview});final PhotoDocumentAdjustment? old;final ValueChanged<PhotoDocumentAdjustment>? onPreview;
 @override State<_CurvePointsDialog411> createState()=>_CurvePointsDialog411State();
}
class _CurvePointsDialog411State extends State<_CurvePointsDialog411>{
 late final List<List<int>> points=initialPoints();
 List<List<int>> initialPoints(){final old=widget.old;if(old?.points!=null)return old!.points!.map((p)=>List<int>.of(p)).toList();final channels=old?.channels;return [old==null?[0,65535]:[0,old.a,old.b,65535],for(var i=0;i<3;i++) channels==null?[0,65535]:[0,channels[i].$1,channels[i].$2,65535]];}
 int channel=0;int? selected;bool dragging=false;
 final graphFocus=FocusNode();Offset? dragOrigin;
 @override void dispose(){graphFocus.dispose();super.dispose();}
 List<int> get row=>points[channel];
 void pick(Offset pos,Size size){
   graphFocus.requestFocus();
   final x=(pos.dx/size.width*255).round().clamp(0,255).toInt(),y=((1-pos.dy/size.height)*255).round().clamp(0,255).toInt();
   setState((){var nearest=-1;var distance=12.0;for(var i=0;i<row.length;i++){final p=Offset((row[i]~/256)*size.width/255,(1-(row[i]%256)/255)*size.height);final d=(pos-p).distance;if(d<=distance){nearest=i;distance=d;}}
    if(nearest>=0){selected=nearest;return;}final existing=row.indexWhere((p)=>p~/256==x);if(existing>=0){selected=existing;return;}if(row.length>=16){selected=null;return;}final index=row.indexWhere((p)=>p~/256>x);if(index<1)return;row.insert(index,x*256+y);selected=index;});
 }
 void update(int? x,int? y){final i=selected;if(i==null)return;setState((){final old=row[i],lo=i==0?0:row[i-1]~/256+1,hi=i==row.length-1?255:row[i+1]~/256-1;final nx=i==0?0:i==row.length-1?255:(x??old~/256).clamp(lo,hi).toInt();row[i]=nx*256+(y??old%256).clamp(0,255).toInt();});}
 void remove(){final i=selected;if(i==null)return;setState((){if(i>0&&i<row.length-1)row.removeAt(i);selected=null;});}
 void step(int d){if(selected!=null)setState(()=>selected=(selected!+d+row.length)%row.length);}
 @override Widget build(BuildContext context){final ink=Theme.of(context).colorScheme.onSurface,highlight=[ink,Colors.red,Colors.green,Colors.blue][channel],i=selected;
 if(widget.onPreview!=null){final draft=PhotoDocumentAdjustment('curves',21845,43690,points:[for(final p in points)List<int>.of(p)],mask:widget.old?.mask);WidgetsBinding.instance.addPostFrameCallback((_){if(mounted)widget.onPreview?.call(draft);});}
 return AlertDialog(title: Text(avsMessage822(context,'gui.56c93cb6478b14ae')),content:SizedBox(width:370,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
 if(widget.onPreview!=null) Text(avsMessage822(context,'gui.689bb79484251b60')),
 DropdownButton<int>(value:channel,isExpanded:true,onChanged:(v){if(v!=null)setState((){channel=v;selected=null;});},items:[for(var k=0;k<4;k++)DropdownMenuItem(value:k,child:Text(avsFormat822(context,'format.d06eab2d164f778f',{'v1': (avsText822(context,const ['RGB','レッド','グリーン','ブルー'][k])).toString()})))]),
 CallbackShortcuts(bindings:{const SingleActivator(LogicalKeyboardKey.delete):remove,const SingleActivator(LogicalKeyboardKey.tab,control:true):()=>step(1),const SingleActivator(LogicalKeyboardKey.tab,control:true,shift:true):()=>step(-1)},child:Focus(focusNode:graphFocus,autofocus:true,child:AspectRatio(aspectRatio:1,child:LayoutBuilder(builder:(ctx,c){final size=Size(c.maxWidth,c.maxHeight);return GestureDetector(behavior:HitTestBehavior.opaque,onTapUp:(e)=>pick(e.localPosition,size),onPanDown:(e)=>dragOrigin=e.localPosition,onPanStart:(e){pick(dragOrigin??e.localPosition,size);dragging=selected!=null;},onPanUpdate:(e){if(dragging)update((e.localPosition.dx/size.width*255).round(),((1-e.localPosition.dy/size.height)*255).round());},onPanEnd:(_)=>dragging=false,onPanCancel:()=>dragging=false,child:CustomPaint(painter:_CurvePointsGraph411(List<int>.of(row),i,ink,highlight)));})))),
 Text(avsFormat822(context,'format.f0bdcf4894b493dd',{'v1': (row.length).toString()})),
 if(i!=null)...[Text(avsFormat822(context,'format.105dd1a6bee494b6',{'v1': (row[i] ~/ 256).toString()})),Slider(value:(row[i]~/256).toDouble(),min:0,max:255,divisions:255,onChanged:i==0||i==row.length-1?null:(v)=>update(v.round(),null)),Text(avsFormat822(context,'format.b090aba219b99caa',{'v1': (row[i] % 256).toString()})),Slider(value:(row[i]%256).toDouble(),min:0,max:255,divisions:255,onChanged:(v)=>update(null,v.round()))],
 Wrap(children:[TextButton(onPressed:i==null?null:remove,child: Text(avsMessage822(context,'gui.4a4b6f50a9b9761e'))),TextButton(onPressed:()=>setState((){points[channel]=[0,65535];selected=null;}),child: Text(avsMessage822(context,'gui.7809b95f5e8c803f'))),TextButton(onPressed:()=>setState((){for(var k=0;k<4;k++){points[k]=[0,65535];}selected=null;}),child: Text(avsMessage822(context,'gui.32962abc9c1c9470')))])
 ]))),actions:[TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),FilledButton(onPressed:()=>Navigator.pop(context,points),child:const Text('OK'))]);}
}
class _CurvePointsGraph411 extends CustomPainter{
 const _CurvePointsGraph411(this.points,this.selected,this.ink,this.highlight);final List<int> points;final int? selected;final Color ink,highlight;
 @override void paint(Canvas c,Size s){c.drawRect(Offset.zero&s,Paint()..color=ink.withAlpha(18));final grid=Paint()..color=ink.withAlpha(70);for(var i=0;i<=4;i++){final x=s.width*i/4,y=s.height*i/4;c.drawLine(Offset(x,0),Offset(x,s.height),grid);c.drawLine(Offset(0,y),Offset(s.width,y),grid);}c.drawLine(Offset(0,s.height),Offset(s.width,0),grid);final table=curveTable411(points),path=Path();for(var i=0;i<256;i++){final x=i*s.width/255,y=(1-table[i]/255)*s.height;if(i==0){path.moveTo(x,y);}else{path.lineTo(x,y);}}c.drawPath(path,Paint()..color=highlight..style=PaintingStyle.stroke..strokeWidth=2);for(var i=0;i<points.length;i++){final p=points[i],at=Offset((p~/256)*s.width/255,(1-(p%256)/255)*s.height);c.drawRect(Rect.fromCenter(center:at,width:9,height:9),Paint()..color=selected==i?highlight:ink);}}
 @override bool shouldRepaint(covariant _CurvePointsGraph411 old)=>true;
}

// Nine independent color ranges, four signed percentages each. No lossy packing.
ui.Image selectiveImage414(List<List<int>> rows){
 final table=List.generate(3,(_)=>List<int>.filled(256,0));
 for(var i=0;i<9;i++){for(var c=0;c<3;c++){table[c][i]=rows[i][c]+100;}table[0][i+9]=rows[i][3]+100;}
 return adjustmentTableImage412(table);
}
class _SelectiveDialog414 extends StatefulWidget{
 const _SelectiveDialog414({this.old,this.onPreview});final PhotoDocumentAdjustment? old;final ValueChanged<PhotoDocumentAdjustment>? onPreview;
 @override State<_SelectiveDialog414> createState()=>_SelectiveDialog414State();
}
class _SelectiveDialog414State extends State<_SelectiveDialog414>{
 late bool relative=widget.old==null||widget.old!.a==1;
 late final rows=List.generate(9,(i)=>List<int>.of(widget.old?.selective?[i]??[0,0,0,0]));
 int range=0;
 @override Widget build(BuildContext context){
 if(widget.onPreview!=null){final draft=PhotoDocumentAdjustment('selective_color',relative?1:0,0,selective:[for(final row in rows)List<int>.of(row)],mask:widget.old?.mask);WidgetsBinding.instance.addPostFrameCallback((_){if(mounted)widget.onPreview?.call(draft);});}
 return AlertDialog(title: Text(avsMessage822(context,'gui.da3a8a94a9237b86')),content:SizedBox(width:370,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
 if(widget.onPreview!=null) Text(avsMessage822(context,'gui.689bb79484251b60')),
 DropdownButton<int>(value:range,isExpanded:true,items:[for(var i=0;i<9;i++)DropdownMenuItem(value:i,child:Text(avsFormat822(context,'format.dafa240069a2044d',{'v1': (avsText822(context,const ['レッド','イエロー','グリーン','シアン','ブルー','マゼンタ','ホワイト','中間色','ブラック'][i])).toString()})))],onChanged:(v){if(v!=null)setState(()=>range=v);}),
 for(var i=0;i<4;i++)...[Text('${_selectiveColorLabelL10n(context,i)}: ${rows[range][i]}%'),Slider(min:-100,max:100,divisions:200,value:rows[range][i].toDouble(),onChanged:(v)=>setState(()=>rows[range][i]=v.round()))],
 RadioListTile<bool>(title: Text(avsMessage822(context,'gui.75646fff4f4780f8')),value:true,groupValue:relative,onChanged:(v)=>setState(()=>relative=v??true)),RadioListTile<bool>(title: Text(avsMessage822(context,'gui.dadad26db8be6562')),value:false,groupValue:relative,onChanged:(v)=>setState(()=>relative=v??false)),
 TextButton(onPressed:()=>setState(()=>rows[range].fillRange(0,4,0)),child: Text(avsMessage822(context,'gui.cee2edc87089b2aa'))),TextButton(onPressed:()=>setState((){for(final row in rows){row.fillRange(0,4,0);}relative=true;}),child: Text(avsMessage822(context,'gui.a8c36c9db7c19f44'))),
 ]))),actions:[TextButton(onPressed:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),FilledButton(onPressed:()=>Navigator.pop(context,(relative,rows)),child:const Text('OK'))]);}
}

String _selectiveColorLabelL10n(BuildContext context,int i)=>[avsText822(context,'シアン','Cyan'),avsText822(context,'マゼンタ','Magenta'),avsText822(context,'イエロー','Yellow'),avsText822(context,'ブラック','Black')][i];
