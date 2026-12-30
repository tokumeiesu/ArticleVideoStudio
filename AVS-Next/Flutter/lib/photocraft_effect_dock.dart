import 'avs_language822.dart';
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'photocraft_effect.dart';
import 'photocraft_styles.dart';
import 'photocraft_live_gradient.dart';
import 'photocraft_gradient_stops.dart';
import 'photocraft_tone.dart';
import 'image_canvas.dart';

/// An ordered stack of re-editable effects attached to the selected real AVS image layer.
/// The host owns revision checks and image files. No separate document/clock.
class PhotoCraftEffectEditor extends StatefulWidget {
  const PhotoCraftEffectEditor({super.key,required this.path,required this.record,required this.enabled,required this.onSave,required this.onState,this.canvasSelection,this.initialMode,this.onCanvasPreview});
  final String? initialMode;
  final String path;
  final PhotoCanvasSelection? canvasSelection;
  final Map<String,dynamic>? record;
  final bool enabled;
  final Future<void> Function(Uint8List,Map<String,dynamic>) onSave;
  final ValueChanged<String> onState;
  final void Function(Object owner,Uint8List? png)? onCanvasPreview;
  @override State<PhotoCraftEffectEditor> createState()=>_PhotoCraftEffectEditorState();
}
class _PhotoCraftEffectEditorState extends State<PhotoCraftEffectEditor>{
  String shape='all',mode='tone';
  List<Offset> points=[];
  double feather=0,brightness=0,contrast=1,strength=1,radius=2,amount=50;
  bool mono=false,gaussian=false;
  int styleColor=0,brushStart=0,gradientTo=0xffffff;
  String gradientShape='linear';
  double gradientScale=1,gradientX=0,gradientY=0,gradientEndOpacity=1;
  bool gradientReverse=false;
  List<List<double>> gradientColorStops=[],gradientOpacityStops=[];
  double styleSize=8,styleDistance=5,styleAngle=120,maskRadius=.015,maskOpacity=1;
  String stylePosition='inside';
  PhotoBevelSettings bevel=const PhotoBevelSettings();
  bool maskPainting=false,maskWhite=false;
  List<List<double>> maskDabs=[];
  Offset? brushLast;
  final stages=<PhotoEffectRecipe>[];
  int selected=0,threshold=0;
  static const labels={'average':'平均','boxBlur':'ぼかし（ボックス）','motionBlur':'ぼかし（移動）','median':'明るさの中間値','minimum':'最小値','maximum':'最大値','tone':'明るさ・コントラスト','mask':'マスク','blur':'ぼかし（ガウス）','sharpen':'アンシャープマスク','noise':'ノイズを加える','stroke':'境界線','innerGlow':'光彩（内側）','outerGlow':'光彩（外側）','dropShadow':'ドロップシャドウ','colorOverlay':'カラーオーバーレイ','innerShadow':'シャドウ（内側）','bevel':'ベベルとエンボス','gradientOverlay':'グラデーションオーバーレイ','gradientFill':'グラデーション塗りつぶし'};
  bool invert=false,saving=false,drawing=false;
  String? error;
  PhotoToneImage? preview;
  Timer? debounce;
  int generation=0,previewBarrier=0;
  bool previewBusy=false,previewPending=false,showEffectPreview=true;
  final identity=List.generate(3,(_)=>List.generate(256,(v)=>v));
  PhotoEffectRecipe get current=>PhotoEffectRecipe(shape:shape,mode:mode,points:points.map((p)=>[p.dx,p.dy]).toList(),feather:feather,brightness:brightness,contrast:contrast,strength:strength,invert:invert,radius:radius,amount:amount,threshold:threshold,mono:mono,gaussian:gaussian,styleColor:styleColor,gradientTo:gradientTo,gradientShape:gradientShape,gradientScale:gradientScale,gradientReverse:gradientReverse,gradientX:gradientX,gradientY:gradientY,gradientEndOpacity:gradientEndOpacity,gradientColorStops:gradientColorStops,gradientOpacityStops:gradientOpacityStops,styleSize:styleSize,styleDistance:styleDistance,styleAngle:styleAngle,stylePosition:stylePosition,bevel:bevel,maskDabs:List.of(maskDabs));
  PhotoEffectRecipe get recipe=>PhotoEffectRecipe(mode:'stack',stages:[for(var i=0;i<stages.length;i++)i==selected?current:stages[i]]);
  void load(PhotoEffectRecipe r){shape=r.shape;mode=r.mode;points=r.points.map((p)=>Offset(p[0],p[1])).toList();feather=r.feather;brightness=r.brightness;contrast=r.contrast;strength=r.strength;invert=r.invert;radius=r.radius;amount=r.amount;threshold=r.threshold;mono=r.mono;gaussian=r.gaussian;styleColor=r.styleColor;gradientTo=r.gradientTo;gradientShape=r.gradientShape;gradientScale=r.gradientScale;gradientReverse=r.gradientReverse;gradientX=r.gradientX;gradientY=r.gradientY;gradientEndOpacity=r.gradientEndOpacity;gradientColorStops=List.of(r.gradientColorStops);gradientOpacityStops=List.of(r.gradientOpacityStops);styleSize=r.styleSize;styleDistance=r.styleDistance;styleAngle=r.styleAngle;stylePosition=r.stylePosition;bevel=r.bevel;maskDabs=List.of(r.maskDabs);maskPainting=false;}
  void switchStage(int i){if(!current.valid)return;change((){stages[selected]=current;selected=i;load(stages[i]);});}
  PhotoEffectRecipe newStage(String type)=>switch(type){
    'bevel'=>const PhotoEffectRecipe(mode:'bevel',styleSize:5,styleAngle:120),
    'stroke'=>const PhotoEffectRecipe(mode:'stroke',styleSize:1),
    'innerGlow'||'outerGlow'=>PhotoEffectRecipe(mode:type,styleColor:0xffffff,styleSize:7,strength:.35),
    'dropShadow'||'innerShadow'=>PhotoEffectRecipe(mode:type,styleSize:5,strength:.75),
    'gradientFill'||'gradientOverlay'=>PhotoEffectRecipe(mode:type,styleAngle:90),
    'colorOverlay'=>const PhotoEffectRecipe(mode:'colorOverlay',styleColor:0xff0000),
    _=>PhotoEffectRecipe(mode:type),
  };
  void addStage(String type){if(stages.length>=8||!current.valid)return;change((){stages[selected]=current;stages.add(newStage(type));selected=stages.length-1;load(stages[selected]);});}
  void moveStage(int delta){final to=selected+delta;if(to<0||to>=stages.length||!current.valid)return;change((){stages[selected]=current;final item=stages.removeAt(selected);stages.insert(to,item);selected=to;load(item);});}
  void removeStage(){if(stages.length<2)return;change((){stages.removeAt(selected);selected=selected.clamp(0,stages.length-1).toInt();load(stages[selected]);});}
  @override void initState(){super.initState();final saved=widget.record?['recipe'];if(saved is Map){final r=PhotoEffectRecipe.fromJson(Map<String,dynamic>.from(saved));stages.addAll(r.mode=='stack'?r.stages:[r]);}else{stages.add(newStage(widget.initialMode??'tone'));}if(stages.isEmpty)stages.add(const PhotoEffectRecipe());
    var added=saved is! Map;
    if(saved is Map&&widget.initialMode!=null){final type=widget.initialMode!,i=stages.indexWhere((r)=>r.mode==type);if(i>=0&&(type=='mask'||photoStyleModes.contains(type)||photoGradientModes.contains(type))){selected=i;}else if(stages.length<8){stages.add(newStage(type));selected=stages.length-1;added=true;}else if(i>=0){selected=i;}}
    load(stages[selected]);final sel=widget.canvasSelection;if(added&&widget.initialMode!=null&&sel!=null){shape=sel.shape;points=List.of(sel.points);invert=sel.invert;}if(widget.initialMode=='mask'&&mode=='mask')maskPainting=true;refresh();}
  void clearCanvasPreview()=>widget.onCanvasPreview?.call(this,null);
  PhotoEffectRecipe get committedRecipe {
    final raw=widget.record?['recipe'];
    return widget.record?['enabled']==true&&raw is Map?PhotoEffectRecipe.fromJson(Map<String,dynamic>.from(raw)):const PhotoEffectRecipe();
  }
  @override void didUpdateWidget(covariant PhotoCraftEffectEditor oldWidget){
    super.didUpdateWidget(oldWidget);
    if(oldWidget.enabled&&!widget.enabled){
      invalidatePreview(clearCanvas:false);refresh();
      final callback=oldWidget.onCanvasPreview;WidgetsBinding.instance.addPostFrameCallback((_)=>callback?.call(this,null));
    }else if(!oldWidget.enabled&&widget.enabled){refresh();}
  }
  @override void dispose(){generation++;debounce?.cancel();final callback=widget.onCanvasPreview;WidgetsBinding.instance.addPostFrameCallback((_)=>callback?.call(this,null));super.dispose();}
  // Coalesce slider changes, but do not restart the timer on every event.
  // Only one preview worker is active. Intermediate completed frames can be
  // displayed while more recent settings are queued; never across cancel/save.
  void refresh(){generation++;previewPending=true;schedulePreview();}
  void schedulePreview(){
    if(!mounted||saving||drawing||previewBusy||!previewPending||debounce?.isActive==true)return;
    debounce=Timer(const Duration(milliseconds:90),()async{
      debounce=null;if(!mounted||saving||drawing)return;
      previewPending=false;previewBusy=true;final token=generation,r=recipe;
      final value=widget.enabled&&showEffectPreview&&r.valid?r:committedRecipe;
      if(!widget.enabled||!showEffectPreview||!r.valid)clearCanvasPreview();
      try{final next=await photoTonePng(widget.path,identity,previewSide:480,effect:value.toJson());
        if(mounted&&!saving&&!drawing&&token>=previewBarrier){
          setState((){preview=next;error=null;});
          if(widget.enabled&&showEffectPreview&&r.valid)widget.onCanvasPreview?.call(this,next.png);
        }
      }catch(e){if(mounted&&!saving&&!drawing&&token==generation){clearCanvasPreview();setState(()=>error=e.toString());}}
      finally{previewBusy=false;if(mounted)schedulePreview();}
    });
  }
  void invalidatePreview({bool clearCanvas=true}){generation++;previewBarrier=generation;previewPending=false;debounce?.cancel();debounce=null;if(clearCanvas)clearCanvasPreview();}
  void change(VoidCallback f){setState(f);if(!recipe.valid)invalidatePreview();refresh();}
  Offset normalized(Offset p,Size s)=>Offset((p.dx/s.width).clamp(0.0,1.0).toDouble(),(p.dy/s.height).clamp(0.0,1.0).toDouble());
  void start(Offset p){invalidatePreview();setState((){drawing=true;points=shape=='lasso'?[p]:[p,p];});}
  void move(Offset p){if(!drawing)return;setState((){if(shape=='lasso'){if(points.length<256&&(p-points.last).distance>.003){points.add(p);}else if(points.length==256){points[255]=p;}}else{points[1]=p;}});}
  void end(){setState((){drawing=false;brushLast=null;});refresh();}
  bool get paintingMask=>mode=='mask'&&maskPainting;
  void maskStamp(Offset p){if(maskDabs.length>=2048)return;maskDabs.add([p.dx,p.dy,maskRadius,maskOpacity,maskWhite?1.0:0.0]);}
  void maskStart(Offset p,Size size){invalidatePreview();setState((){drawing=true;brushStart=maskDabs.length;brushLast=p;maskStamp(p);});}
  void maskMove(Offset p,Size size){if(!drawing||brushLast==null)return;final from=brushLast!,dx=(p.dx-from.dx)*size.width,dy=(p.dy-from.dy)*size.height;final distance=math.sqrt(dx*dx+dy*dy),step=math.max(1.0,maskRadius*math.min(size.width,size.height)*.4);if(distance<step)return;final count=math.min(2048-maskDabs.length,(distance/step).ceil());setState((){for(var i=1;i<=count;i++){maskStamp(Offset.lerp(from,p,i/count)!);}brushLast=p;});}
  void cancelStroke(){if(paintingMask&&drawing){setState(()=>maskDabs.removeRange(brushStart,maskDabs.length));}end();}
  void setMode(String v){change((){mode=v;if(!photoGradientModes.contains(v)){gradientColorStops=[];gradientOpacityStops=[];}if(v!='mask'){maskDabs=[];maskPainting=false;}});}
  void rgb(int channel,double value){change((){final shift=(2-channel)*8;styleColor=(styleColor&~(255<<shift))|(value.round()<<shift);});}
  Future<void> save()async{final r=recipe;if(!widget.enabled||saving||drawing||!r.valid)return;invalidatePreview();setState(()=>saving=true);try{final result=await photoTonePng(widget.path,identity,effect:r.toJson());if(!mounted)return;await widget.onSave(result.png,r.toJson());}catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>saving=false);}}
  void cancelEdits(){
    if(saving||drawing||!widget.enabled)return;invalidatePreview();
    setState((){final raw=widget.record?['recipe'];stages.clear();if(raw is Map){final saved=PhotoEffectRecipe.fromJson(Map<String,dynamic>.from(raw));stages.addAll(saved.mode=='stack'?saved.stages:[saved]);}if(stages.isEmpty)stages.add(newStage(widget.initialMode??'tone'));selected=0;load(stages.first);showEffectPreview=false;error=null;});refresh();
  }
  void state(String action){if(saving||drawing||!widget.enabled)return;invalidatePreview();try{widget.onState(action);}catch(e){if(mounted)setState(()=>error=e.toString());}}
  @override Widget build(BuildContext context){final enabled=widget.enabled&&!saving;final valid=recipe.valid;final canChange=enabled&&!drawing;
    Widget slider(String title,double value,double min,double max,ValueChanged<double> onChange)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('${avsText822(context,title)} ${(value*100).round()}%'),Slider(value:value,min:min,max:max,onChanged:enabled?(v)=>change(()=>onChange(v)):null)]);
    return ListView(padding:const EdgeInsets.all(8),children:[
      Text(widget.record==null?avsMessage822(context,'gui.04f5845122a616be'):widget.record!['enabled']==true?avsMessage822(context,'gui.125b4ea6b84b9010'):avsMessage822(context,'gui.8318086821ad46a5'),style:Theme.of(context).textTheme.titleSmall),
      for(var i=0;i<stages.length;i++)ListTile(dense:true,selected:i==selected,leading:const Icon(Icons.layers_outlined,size:16),title:Text('${i+1}. ${avsText822(context,labels[i==selected?mode:stages[i].mode]??(i==selected?mode:stages[i].mode))}'),onTap:canChange&&i!=selected?()=>switchStage(i):null),
      Wrap(spacing:2,children:[PopupMenuButton<String>(tooltip:avsMessage822(context,'gui.09267fed68784793'),enabled:canChange&&valid&&stages.length<8,onSelected:addStage,itemBuilder:(_)=>[for(final entry in labels.entries)PopupMenuItem(value:entry.key,child:Text(avsText822(context,entry.value)))],icon:const Icon(Icons.add)),IconButton(tooltip:avsMessage822(context,'gui.14e7ac588a34577e'),onPressed:canChange&&valid&&selected>0?()=>moveStage(-1):null,icon:const Icon(Icons.arrow_upward)),IconButton(tooltip:avsMessage822(context,'gui.57b8d65f35b1b95b'),onPressed:canChange&&valid&&selected<stages.length-1?()=>moveStage(1):null,icon:const Icon(Icons.arrow_downward)),IconButton(tooltip:avsMessage822(context,'gui.22c01909205d633c'),onPressed:canChange&&stages.length>1?removeStage:null,icon:const Icon(Icons.delete_outline))]),
      if(widget.canvasSelection!=null)OutlinedButton(onPressed:enabled&&!drawing?(){final selected=widget.canvasSelection!;change((){shape=selected.shape;points=List.of(selected.points);invert=selected.invert;});}:null,child: Text(avsMessage822(context,'gui.9267e83855d0df51'))),
      Wrap(spacing:2,children:[for(final tool in [('all','全体',Icons.select_all),('rect','矩形',Icons.crop_square),('ellipse','楕円',Icons.circle_outlined),('lasso','投げ縄',Icons.gesture)])IconButton(tooltip:avsText822(context,tool.$2,tool.$1=='all'?'All':null),isSelected:shape==tool.$1,onPressed:enabled&&!drawing?()=>change((){shape=tool.$1;points=[];}):null,icon:Icon(tool.$3))]),
      if(preview!=null)AspectRatio(aspectRatio:preview!.width/preview!.height,child:LayoutBuilder(builder:(context,b){final size=Size(b.maxWidth,b.maxHeight);return GestureDetector(behavior:HitTestBehavior.opaque,onTapUp:enabled&&paintingMask?(d){maskStart(normalized(d.localPosition,size),size);end();}:null,onPanStart:enabled&&(paintingMask||shape!='all')?(d){final p=normalized(d.localPosition,size);if(paintingMask){maskStart(p,size);}else{start(p);}}:null,onPanUpdate:enabled&&(paintingMask||shape!='all')?(d){final p=normalized(d.localPosition,size);if(paintingMask){maskMove(p,size);}else{move(p);}}:null,onPanEnd:(_)=>end(),onPanCancel:cancelStroke,child:Stack(fit:StackFit.expand,children:[CustomPaint(painter:_Checker()),Image.memory(preview!.png,fit:BoxFit.fill,gaplessPlayback:true),if(points.isNotEmpty)CustomPaint(painter:_Selection(points.toList(),shape)),if(paintingMask&&brushLast!=null)CustomPaint(painter:_MaskCursor(brushLast!,maskRadius,maskWhite))]));})),
      if(preview==null&&error==null)const LinearProgressIndicator(),
      SwitchListTile(dense:true,title: Text(avsMessage822(context,'gui.fca72c57682da885')),value:showEffectPreview,onChanged:canChange?(v){invalidatePreview();change(()=>showEffectPreview=v);}:null),
      DropdownButton<String>(isExpanded:true,value:mode,items:[for(final entry in labels.entries)DropdownMenuItem(value:entry.key,child:Text(avsText822(context,entry.value)))],onChanged:canChange?(v){if(v!=null)setMode(v);}:null),
      SwitchListTile(dense:true,title: Text(avsMessage822(context,'gui.915d5b4eb1a6728b')),value:invert,onChanged:enabled?(v)=>change(()=>invert=v):null),
      slider('境界ぼかし（短辺比）',feather,0,.1,(v)=>feather=v),slider('効果の強さ',strength,0,1,(v)=>strength=v),
      if(mode=='mask')...[SwitchListTile(dense:true,title: Text(avsMessage822(context,'gui.1c477f35c5e57d0e')),value:maskPainting,onChanged:canChange?(v)=>setState(()=>maskPainting=v):null),if(maskPainting)...[
        SegmentedButton<bool>(segments: [ButtonSegment(value:false,label:Text(avsMessage822(context,'gui.c8e8a826565b3ccb'))),ButtonSegment(value:true,label:Text(avsMessage822(context,'gui.bf77839c7f52acdf')))],selected:{maskWhite},onSelectionChanged:canChange?(v)=>setState(()=>maskWhite=v.first):null),
        slider('ブラシ半径（短辺比）',maskRadius,.001,.05,(v)=>maskRadius=v),slider('ブラシ不透明度',maskOpacity,0,1,(v)=>maskOpacity=v),
        Row(children:[Expanded(child:Text(avsFormat822(context,'format.a4e0fff5d8c60400',{'v1': (maskDabs.length).toString()}))),TextButton(onPressed:canChange&&maskDabs.isNotEmpty?()=>change(()=>maskDabs=[]):null,child: Text(avsMessage822(context,'gui.e29c4692ecbb70f1')))]),
         Text(avsMessage822(context,'gui.66297aed4caafb36'),style:TextStyle(fontSize:11)),
      ]],
      if(photoGradientModes.contains(mode))...[
        DropdownButton<String>(isExpanded:true,value:gradientShape,items:[for(final entry in const {'linear':'線形','radial':'円形','angle':'角度','reflected':'反射','diamond':'菱形'}.entries)DropdownMenuItem(value:entry.key,child:Text(avsText822(context,entry.value)))],onChanged:canChange?(v)=>change(()=>gradientShape=v!):null),
        PhotoGradientStopsEditor(key:ValueKey('gradient-stops-$selected-$mode'),ramp:PhotoGradientRamp(styleColor,gradientTo,gradientEndOpacity,gradientColorStops,gradientOpacityStops),enabled:canChange,onChanged:(colors,opacities)=>change((){gradientColorStops=colors;gradientOpacityStops=opacities;})),
        SwitchListTile(dense:true,title: Text(avsMessage822(context,'gui.9f5e2bd93cc9fad6')),value:gradientReverse,onChanged:canChange?(v)=>change(()=>gradientReverse=v):null),
        Text(avsFormat822(context,'format.97843f3a235acf05',{'v1': (styleAngle.round()).toString()})),Slider(min:0,max:360,divisions:360,value:styleAngle,onChanged:canChange?(v)=>change(()=>styleAngle=v):null),
        slider('比率',gradientScale,.01,10,(v)=>gradientScale=v),slider('中心 X',gradientX,-1,1,(v)=>gradientX=v),slider('中心 Y',gradientY,-1,1,(v)=>gradientY=v),
      ],
      if(mode=='bevel')...[
        DropdownButton<String>(isExpanded:true,value:bevel.style,items:[for(final entry in const {'inner':'ベベル（内側）','outer':'ベベル（外側）','emboss':'エンボス','pillow':'ピローエンボス'}.entries)DropdownMenuItem(value:entry.key,child:Text(avsText822(context,entry.value)))],onChanged:canChange?(v)=>change(()=>bevel=bevel.copyWith(style:v!)):null),
        DropdownButton<String>(isExpanded:true,value:bevel.technique,items:[for(final entry in const {'smooth':'滑らかに','chiselHard':'シゼルハード','chiselSoft':'シゼルソフト'}.entries)DropdownMenuItem(value:entry.key,child:Text(avsText822(context,entry.value)))],onChanged:canChange?(v)=>change(()=>bevel=bevel.copyWith(technique:v!)):null),
        slider('深さ',bevel.depth,0,10,(v)=>bevel=bevel.copyWith(depth:v)),
        SegmentedButton<bool>(segments: [ButtonSegment(value:true,label:Text(avsMessage822(context,'gui.5fbcf081f9f49a51'))),ButtonSegment(value:false,label:Text(avsMessage822(context,'gui.a0dfbaae598722b4')))],selected:{bevel.up},onSelectionChanged:canChange?(v)=>change(()=>bevel=bevel.copyWith(up:v.first)):null),
        Text(avsFormat822(context,'format.8e7bfb761a14602b',{'v1': (styleSize.round()).toString()})),Slider(min:1,max:64,divisions:63,value:styleSize,onChanged:canChange?(v)=>change(()=>styleSize=v):null),
        Text(avsFormat822(context,'format.fe833af81325a78a',{'v1': (bevel.soften.round()).toString()})),Slider(min:0,max:16,divisions:16,value:bevel.soften,onChanged:canChange?(v)=>change(()=>bevel=bevel.copyWith(soften:v)):null),
        Text(avsFormat822(context,'format.97843f3a235acf05',{'v1': (styleAngle.round()).toString()})),Slider(min:0,max:360,divisions:360,value:styleAngle,onChanged:canChange?(v)=>change(()=>styleAngle=v):null),
        Text(avsFormat822(context,'format.e384549cbf522cb0',{'v1': (bevel.altitude.round()).toString()})),Slider(min:0,max:90,divisions:90,value:bevel.altitude,onChanged:canChange?(v)=>change(()=>bevel=bevel.copyWith(altitude:v)):null),
        for(final hi in [true,false])...[
          Row(children:[Container(width:24,height:20,color:Color(0xff000000|(hi?bevel.highlightColor:bevel.shadowColor))),const SizedBox(width:8),Text(hi?avsMessage822(context,'gui.133804cd9b39f429'):avsMessage822(context,'gui.21cfba89cc44df63'))]),
          for(var c=0;c<3;c++)Row(children:[Text(['R','G','B'][c]),Expanded(child:Slider(min:0,max:255,divisions:255,value:(((hi?bevel.highlightColor:bevel.shadowColor)>>((2-c)*8))&255).toDouble(),onChanged:canChange?(v)=>change((){final shift=(2-c)*8,old=hi?bevel.highlightColor:bevel.shadowColor,color=(old&~(255<<shift))|(v.round()<<shift);bevel=hi?bevel.copyWith(highlightColor:color):bevel.copyWith(shadowColor:color);}):null))]),
          slider('不透明度',hi?bevel.highlightOpacity:bevel.shadowOpacity,0,1,(v)=>bevel=hi?bevel.copyWith(highlightOpacity:v):bevel.copyWith(shadowOpacity:v)),
        ],
        OutlinedButton(onPressed:canChange?()=>change((){bevel=const PhotoBevelSettings();styleSize=5;styleAngle=120;}):null,child: Text(avsMessage822(context,'gui.ca686f673f3320a3'))),
         Text(avsMessage822(context,'gui.d10b4d10b16e3952'),style:TextStyle(fontSize:11)),
      ],
      if(photoStyleModes.contains(mode)&&mode!='bevel')...[
        Row(children:[Container(width:28,height:22,color:Color(0xff000000|styleColor)),const SizedBox(width:8),Text('#${styleColor.toRadixString(16).padLeft(6,'0').toUpperCase()}')]),
        for(var c=0;c<3;c++) Row(children:[Text(['R','G','B'][c]),Expanded(child:Slider(min:0,max:255,divisions:255,value:((styleColor>>((2-c)*8))&255).toDouble(),onChanged:canChange?(v)=>rgb(c,v):null))]),
        if(mode!='colorOverlay')...[Text(avsFormat822(context,'format.8e7bfb761a14602b',{'v1': (styleSize.round()).toString()})),Slider(min:1,max:64,divisions:63,value:styleSize,onChanged:canChange?(v)=>change(()=>styleSize=v):null)],
        if(mode=='stroke')DropdownButton<String>(value:stylePosition,items: [DropdownMenuItem(value:'inside',child:Text(avsMessage822(context,'gui.6d6d7c4a8d724dff'))),DropdownMenuItem(value:'outside',child:Text(avsMessage822(context,'gui.180debd44276a199'))),DropdownMenuItem(value:'center',child:Text(avsMessage822(context,'gui.f80edaae1bcce256')))],onChanged:canChange?(v)=>change(()=>stylePosition=v!):null),
        if(mode=='dropShadow'||mode=='innerShadow')...[Text(avsFormat822(context,'format.97843f3a235acf05',{'v1': (styleAngle.round()).toString()})),Slider(min:0,max:360,divisions:360,value:styleAngle,onChanged:canChange?(v)=>change(()=>styleAngle=v):null),Text(avsFormat822(context,'format.acb3b067fa77c2bb',{'v1': (styleDistance.round()).toString()})),Slider(min:0,max:64,divisions:64,value:styleDistance,onChanged:canChange?(v)=>change(()=>styleDistance=v):null)],
         Text(avsMessage822(context,'gui.0441cbe0df611d86'),style:TextStyle(fontSize:11)),
      ],
      if(mode=='tone')...[slider('明るさ',brightness,-1,1,(v)=>brightness=v),slider('コントラスト',contrast,0,2,(v)=>contrast=v)],
      if(['blur','sharpen','boxBlur','motionBlur','median','minimum','maximum'].contains(mode))...[Text(avsFormat822(context,'format.4ff70f5ad35928d9',{'v1': (radius.toStringAsFixed(1)).toString()})),Slider(min:.5,max:10,divisions:95,value:radius,onChanged:canChange?(v)=>change(()=>radius=v):null)],
      if(mode=='motionBlur')...[Text(avsFormat822(context,'format.97843f3a235acf05',{'v1': (styleAngle.round()).toString()})),Slider(min:0,max:360,divisions:360,value:styleAngle,onChanged:canChange?(v)=>change(()=>styleAngle=v):null)],
      if(mode=='sharpen'||mode=='noise')...[Text(avsFormat822(context,'format.cd7520b9436051f6',{'v1': (amount.round()).toString()})),Slider(min:0,max:100,value:amount,onChanged:canChange?(v)=>change(()=>amount=v):null)],
      if(mode=='sharpen')...[Text(avsFormat822(context,'format.ffde546dd84346d0',{'v1': (threshold).toString()})),Slider(min:0,max:255,divisions:255,value:threshold.toDouble(),onChanged:canChange?(v)=>change(()=>threshold=v.round()):null)],
      if(mode=='noise')...[DropdownButton<bool>(value:gaussian,items: [DropdownMenuItem(value:false,child:Text(avsMessage822(context,'gui.f4cadd701bb122bf'))),DropdownMenuItem(value:true,child:Text(avsMessage822(context,'gui.cbf0cd59f44f34d7')))],onChanged:canChange?(v)=>change(()=>gaussian=v!):null),SwitchListTile(dense:true,title: Text(avsMessage822(context,'gui.efacf3f2808070cc')),value:mono,onChanged:canChange?(v)=>change(()=>mono=v):null)],
      if(!valid) Text(avsMessage822(context,'gui.c2b91aa9bdb5639c')),
      Wrap(spacing:4,children:[FilledButton.tonal(onPressed:enabled&&valid&&!drawing?save:null,child:Text(widget.record==null?avsMessage822(context,'gui.8b69f421b39c0a0a'):avsMessage822(context,'gui.b8d142be7c7c63a1'))),TextButton(onPressed:canChange?cancelEdits:null,child: Text(avsMessage822(context,'gui.9a7b58607f9f658d'))),if(widget.record!=null)...[TextButton(onPressed:enabled&&!drawing?()=>state('toggle'):null,child:Text(widget.record!['enabled']==true?avsMessage822(context,'gui.e409e2fb5d75e058'):avsMessage822(context,'gui.b8de5985df4f8890'))),TextButton(onPressed:enabled&&!drawing?()=>state('remove'):null,child: Text(avsMessage822(context,'gui.21c014e6bc9d26ad'))),TextButton(onPressed:enabled&&!drawing?()=>state('flatten'):null,child: Text(avsMessage822(context,'gui.e5934fe493c795c2')))]]),
      if(saving)const LinearProgressIndicator(),if(error!=null)Text(avsDiagnostic822(context,error!),style:TextStyle(color:Theme.of(context).colorScheme.error)),
       Text(avsMessage822(context,'gui.f201d295a2dcbce8'),style:TextStyle(fontSize:11)),
    ]);
  }
}
class _Checker extends CustomPainter{
  @override void paint(Canvas c,Size s){for(var y=0;y<s.height;y+=12){for(var x=0;x<s.width;x+=12){c.drawRect(Rect.fromLTWH(x.toDouble(),y.toDouble(),12,12),Paint()..color=((x~/12+y~/12)%2==0)?Colors.grey.shade400:Colors.grey.shade600);}}}
  @override bool shouldRepaint(covariant _Checker old)=>false;
}
class _Selection extends CustomPainter{
  _Selection(this.points,this.shape);final List<Offset> points;final String shape;
  @override void paint(Canvas c,Size s){if(points.isEmpty)return;Offset at(Offset p)=>Offset(p.dx*s.width,p.dy*s.height);final path=Path();if(shape=='lasso'){path.moveTo(at(points.first).dx,at(points.first).dy);for(final p in points.skip(1)){final v=at(p);path.lineTo(v.dx,v.dy);}path.close();}else if(points.length==2){final r=Rect.fromPoints(at(points[0]),at(points[1]));if(shape=='ellipse'){path.addOval(r);}else{path.addRect(r);}}c.drawPath(path,Paint()..color=Colors.black..strokeWidth=3..style=PaintingStyle.stroke);c.drawPath(path,Paint()..color=Colors.white..strokeWidth=1.5..style=PaintingStyle.stroke);}
  @override bool shouldRepaint(covariant _Selection old)=>true;
}

class _MaskCursor extends CustomPainter{
  const _MaskCursor(this.point,this.radius,this.white);final Offset point;final double radius;final bool white;
  @override void paint(Canvas c,Size s){final p=Offset(point.dx*s.width,point.dy*s.height),r=radius*math.min(s.width,s.height);c.drawCircle(p,r,Paint()..color=(white?Colors.black:Colors.white)..style=PaintingStyle.stroke..strokeWidth=2);c.drawCircle(p,r,Paint()..color=(white?Colors.white:Colors.black)..style=PaintingStyle.stroke..strokeWidth=1);}
  @override bool shouldRepaint(covariant _MaskCursor old)=>old.point!=point||old.radius!=radius||old.white!=white;
}
