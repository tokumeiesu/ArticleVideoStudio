import 'avs_language822.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:file_selector/file_selector.dart';
import 'color_circle.dart';
import 'mesh_texture.dart';

/// Authoring graph. Spatial base color is baked into the existing RGB8 texture;
/// Metal/rough spatial outputs bake into ORM, or opt into procedural GPU evaluation (v4).
enum ShaderKind { rgb, value, mixRgb, colorRamp, multiply, add, invert, uvU, uvV, noise, checker, imageTexture, imageValue, clamp, mapRange, mathOp, hueSaturationValue, gamma, brightContrast, rgbToBw, combineColorRgb, separateColorRgb }
const shaderOutputNames=['ベースカラー','メタリック','ラフネス','自己発光（強度）','不透明度','AO'];
const shaderOutputColors=[true,false,false,false,false,false];
extension ShaderKindInfo on ShaderKind {
  String get wire=>switch(this){ShaderKind.mixRgb=>'mix_rgb',ShaderKind.colorRamp=>'color_ramp',ShaderKind.uvU=>'uv_u',ShaderKind.uvV=>'uv_v',ShaderKind.imageTexture=>'image_texture',ShaderKind.imageValue=>'image_value',ShaderKind.mapRange=>'map_range',ShaderKind.mathOp=>'math_op',ShaderKind.hueSaturationValue=>'hue_saturation_value',ShaderKind.brightContrast=>'bright_contrast',ShaderKind.rgbToBw=>'rgb_to_bw',ShaderKind.combineColorRgb=>'combine_color_rgb',ShaderKind.separateColorRgb=>'separate_color_rgb',_=>name};
  String get label=>switch(this){ShaderKind.rgb=>'RGB',ShaderKind.value=>'値',ShaderKind.mixRgb=>'色をミックス',ShaderKind.colorRamp=>'カラーランプ',ShaderKind.multiply=>'乗算',ShaderKind.add=>'加算',ShaderKind.invert=>'反転',ShaderKind.uvU=>'UV U',ShaderKind.uvV=>'UV V',ShaderKind.noise=>'ノイズ',ShaderKind.checker=>'市松模様',ShaderKind.imageTexture=>'画像テクスチャ',ShaderKind.imageValue=>'画像データ値',ShaderKind.clamp=>'クランプ (Clamp)',ShaderKind.mapRange=>'範囲マッピング (Map Range)',ShaderKind.mathOp=>'数式 (Math)',ShaderKind.hueSaturationValue=>'色相・彩度・明度 (HSV)',ShaderKind.gamma=>'ガンマ (Gamma)',ShaderKind.brightContrast=>'明るさ・コントラスト',ShaderKind.rgbToBw=>'RGB → 白黒',ShaderKind.combineColorRgb=>'カラー合成',ShaderKind.separateColorRgb=>'カラー分離'};
  bool get spatial=>this==ShaderKind.uvU||this==ShaderKind.uvV||this==ShaderKind.noise||this==ShaderKind.checker||isImage;
  bool get isImage=>this==ShaderKind.imageTexture||this==ShaderKind.imageValue;
  bool get hasValue=>this==ShaderKind.value||this==ShaderKind.noise||this==ShaderKind.checker;
  bool get isColor=>this==ShaderKind.rgb||this==ShaderKind.mixRgb||this==ShaderKind.colorRamp||this==ShaderKind.imageTexture||this==ShaderKind.hueSaturationValue||hasTone876||this==ShaderKind.combineColorRgb;
  bool get usesColorMode880=>this==ShaderKind.combineColorRgb||this==ShaderKind.separateColorRgb;
  bool get hasTone876=>this==ShaderKind.gamma||this==ShaderKind.brightContrast;
  List<bool> get inputTypes=>switch(this){ShaderKind.mixRgb||ShaderKind.colorRamp=>[true,true,false],ShaderKind.multiply||ShaderKind.add=>[false,false],ShaderKind.invert=>[false],ShaderKind.clamp=>[false,false,false],ShaderKind.mapRange=>[false,false,false,false,false],ShaderKind.mathOp=>[false,false,false],ShaderKind.hueSaturationValue=>[false,false,false,false,true],ShaderKind.gamma=>[true,false],ShaderKind.brightContrast=>[true,false,false],ShaderKind.rgbToBw||ShaderKind.separateColorRgb=>[true],ShaderKind.combineColorRgb=>[false,false,false],_=>[]};
  List<String> get inputLabels=>switch(this){ShaderKind.mixRgb||ShaderKind.colorRamp=>['色 A','色 B','係数'],ShaderKind.multiply||ShaderKind.add=>['A','B'],ShaderKind.invert=>['値'],ShaderKind.clamp=>['値 (Value)','最小 (Min)','最大 (Max)'],ShaderKind.mapRange=>['値','変換元の最小','変換元の最大','変換先の最小','変換先の最大'],ShaderKind.mathOp=>['値 A','値 B','値 C'],ShaderKind.hueSaturationValue=>['色相','彩度','明度','係数','カラー'],ShaderKind.gamma=>['カラー','ガンマ'],ShaderKind.brightContrast=>['カラー','明るさ','コントラスト'],ShaderKind.rgbToBw||ShaderKind.separateColorRgb=>['カラー'],ShaderKind.combineColorRgb=>['赤 (R)','緑 (G)','青 (B)'],_=>[]};
}
const _mathLabels874=['加算 (Add)','減算 (Subtract)','乗算 (Multiply)','除算 (Divide)','乗算して加算','最小 (Minimum)','最大 (Maximum)','絶対値 (Absolute)','未満 (Less Than)','超過 (Greater Than)'];
int _mathArity874(int op)=>op==7?1:op==4?3:2;
bool _mathMode874(double v)=>v.isFinite&&v==v.truncateToDouble()&&v>=0&&v<=25&&(v.toInt()&15)<10;
bool validChannels877(List v)=>v.length==3&&v.every((x)=>x is num&&x.isFinite&&x>=0&&x<=1);
// 0..31 are historical one-output refs; 64..159 encode RGB output and node.
int shaderRefNode879(int ref)=>ref<64?ref:ref&31;
int shaderRefChannel879(int ref)=>ref<64?-1:(ref>>5)-2;
int shaderChannelRef879(int node,int channel)=>64+(channel<<5)+node;
const _rgbSockets879=['赤 (R)','緑 (G)','青 (B)'];
bool _validShaderRef879(int ref)=>ref>=0&&(ref<32||ref>=64&&ref<160);
String _shaderRefLabel879(int ref,List<ShaderNode> nodes){
  if(ref<0)return '未接続';
  final id=shaderRefNode879(ref),channel=shaderRefChannel879(ref);
  if(channel<0||channel>2||id>=nodes.length)return '#${id+1}';
  final mode=nodes[id].combineMode878;
  return '#${id+1}/${(mode==1?'HSV':mode==2?'HSL':'RGB')[channel]}';
}
double toneMin876(ShaderKind kind)=>kind==ShaderKind.gamma ? 0.001 : -100;
double toneMax876(ShaderKind kind)=>kind==ShaderKind.gamma?10:100;
bool validTone876(ShaderKind kind,List values)=>values.length==kind.inputTypes.length-1&&values.every((v)=>v is num&&v.isFinite&&v>=toneMin876(kind)&&v<=toneMax876(kind));
double hsvMax875(int i)=>i==1||i==2?2.0:1.0;
class ShaderNode {
  ShaderNode(this.kind,{List<int> rgb=const [255,255,255],this.value=.5,this.image,List<int>? inputs,this.x=20,this.y=20,List<double>? clampDefaults872,List<double>? mapDefaults873,List<double>? mathDefaults874,List<double>? hsvDefaults875,List<double>? tone876,List<double>? channels877,this.combineMode878=0}):channels877=List.unmodifiable(channels877??const [0.0,0.0,0.0]),tone876=List.unmodifiable(tone876??(kind==ShaderKind.gamma?const [1.0]:const [0.0,0.0])),hsvDefaults875=List.unmodifiable(hsvDefaults875??const [.5,1.0,1.0,1.0]),mathDefaults874=List.unmodifiable(mathDefaults874??const [.5,.5,0.0]),mapDefaults873=List.unmodifiable(mapDefaults873??const [1.0,0.0,1.0,0.0,1.0]),clampDefaults872=List.unmodifiable(clampDefaults872??const [1.0,0.0,1.0]),rgb=List.unmodifiable(rgb),inputs=List.unmodifiable(inputs??List.filled(kind.inputTypes.length,-1));
  final ShaderKind kind;
  final List<int> rgb,inputs;
  final double value,x,y;
  final MeshTexture? image;
  // Shared Blender RGB/HSV/HSL selector; retain .878 serialized field for compatibility.
  final int combineMode878;
  String get cardTitle880=>kind==ShaderKind.separateColorRgb?'${kind.label} (${combineMode878==1?'HSV':combineMode878==2?'HSL':'RGB'})':kind.label;
  String splitLabel880(int j)=>combineMode878==0?_rgbSockets879[j]:['色相 (H)','彩度 (S)',combineMode878==1?'明度 (V)':'輝度 (L)'][j];
  String inputLabel878(int j)=>kind==ShaderKind.combineColorRgb&&combineMode878!=0?['色相 (H)','彩度 (S)',combineMode878==1?'明度 (V)':'輝度 (L)'][j]:kind.inputLabels[j];
  final List<double> clampDefaults872,mapDefaults873,mathDefaults874,hsvDefaults875,tone876,channels877;
  bool get hasColorEditor875=>kind==ShaderKind.rgb||kind==ShaderKind.hueSaturationValue&&inputs[4]==-1||(kind.hasTone876||kind==ShaderKind.rgbToBw||kind==ShaderKind.separateColorRgb)&&inputs[0]==-1;
  int get activeInputs874=>kind==ShaderKind.mathOp?_mathArity874(value.toInt()&15):inputs.length;
  bool get usesDefaults873=>kind==ShaderKind.clamp||kind==ShaderKind.mapRange||kind==ShaderKind.mathOp||kind==ShaderKind.hueSaturationValue||kind.hasTone876||kind==ShaderKind.combineColorRgb||kind==ShaderKind.rgbToBw||kind==ShaderKind.separateColorRgb;
  ShaderNode edit({List<int>? rgb,double? value,List<int>? inputs,double? x,double? y,MeshTexture? image,List<double>? clampDefaults872,List<double>? mapDefaults873,List<double>? mathDefaults874,List<double>? hsvDefaults875,List<double>? tone876,List<double>? channels877,int? combineMode878})=>ShaderNode(kind,rgb:rgb??this.rgb,value:value??this.value,inputs:inputs??this.inputs,x:x??this.x,y:y??this.y,image:image??this.image,clampDefaults872:clampDefaults872??this.clampDefaults872,mapDefaults873:mapDefaults873??this.mapDefaults873,mathDefaults874:mathDefaults874??this.mathDefaults874,hsvDefaults875:hsvDefaults875??this.hsvDefaults875,tone876:tone876??this.tone876,channels877:channels877??this.channels877,combineMode878:combineMode878??this.combineMode878);
  Map<String,dynamic> toJson()=>{'kind':kind.wire,'rgb':rgb,'value':value,'inputs':inputs,'x':x,'y':y,if(image!=null)'image':image!.toJson(),if(kind==ShaderKind.clamp)'clamp_defaults872':clampDefaults872,if(kind==ShaderKind.mapRange)'map_defaults873':mapDefaults873,if(kind==ShaderKind.mathOp)'math_defaults874':mathDefaults874,if(kind==ShaderKind.hueSaturationValue)'hsv_defaults875':hsvDefaults875,if(kind.hasTone876)'tone876':tone876,if(kind==ShaderKind.combineColorRgb)'channels877':channels877,if(kind.usesColorMode880&&combineMode878!=0)'combine_mode878':combineMode878};
  factory ShaderNode.parse(Object? raw){
    if(raw is! Map||raw.length!=6+(raw.containsKey('image')?1:0)+(raw.containsKey('clamp_defaults872')?1:0)+(raw.containsKey('map_defaults873')?1:0)+(raw.containsKey('math_defaults874')?1:0)+(raw.containsKey('hsv_defaults875')?1:0)+(raw.containsKey('tone876')?1:0)+(raw.containsKey('channels877')?1:0)+(raw.containsKey('combine_mode878')?1:0)||!['kind','rgb','value','inputs','x','y'].every(raw.containsKey))throw const FormatException('ノード項目不正');
    ShaderKind? kind;for(final k in ShaderKind.values){if(k.wire==raw['kind']){kind=k;break;}}
    final rgb=raw['rgb'],inputs=raw['inputs'],defaults=raw['clamp_defaults872'],range=raw['map_defaults873'],mathDefaults=raw['math_defaults874'],hsv=raw['hsv_defaults875'],tone=raw['tone876'],channels=raw['channels877'],mode=raw['combine_mode878'];
    if(raw.containsKey('combine_mode878')&&(kind?.usesColorMode880!=true||mode is! int||mode<0||mode>2))throw const FormatException('カラー合成モードが不正です');
    if(kind==ShaderKind.combineColorRgb ? channels is! List||!validChannels877(channels) : raw.containsKey('channels877'))throw const FormatException('RGB入力値が不正です');
    if(kind != null && kind.hasTone876 ? tone is! List||!validTone876(kind,tone) : raw.containsKey('tone876'))throw const FormatException('色調ソケットの初期値が不正です');
    if(kind==ShaderKind.hueSaturationValue ? hsv is! List||hsv.length!=4||hsv.indexed.any((e)=>e.$2 is! num||!(e.$2 as num).isFinite||(e.$2 as num)<0||(e.$2 as num)>hsvMax875(e.$1)) : raw.containsKey('hsv_defaults875'))throw const FormatException('HSV: ソケットの既定値が不正です');
    if(kind==ShaderKind.mathOp ? mathDefaults is! List||mathDefaults.length!=3||mathDefaults.any((v)=>v is! num||!v.isFinite||v<0||v>1) : raw.containsKey('math_defaults874'))throw const FormatException('Math: ソケットの既定値が不正です');
    if(kind==ShaderKind.mapRange ? range is! List||range.length!=5||range.any((v)=>v is! num||!v.isFinite||v<0||v>1) : raw.containsKey('map_defaults873'))throw const FormatException('Map Range: ソケットの既定値が不正です');
    if(kind==ShaderKind.clamp ? defaults is! List||defaults.length!=3||defaults.any((v)=>v is! num||!v.isFinite||v<0||v>1) : raw.containsKey('clamp_defaults872')){
      throw const FormatException('Clamp: ソケットの既定値が不正です');
    }
    double number(String key,double max){final v=raw[key];if(v is! num||!v.isFinite||v<0||v>max)throw const FormatException('ノード数値不正');return v.toDouble();}
    if(kind==null||rgb is! List||rgb.length!=3||rgb.any((v)=>v is! int||v<0||v>255)||inputs is! List||inputs.length!=kind.inputTypes.length||inputs.any((v)=>v is! int))throw const FormatException('ノード型不正');
    return ShaderNode(kind,rgb:rgb.cast<int>(),value:number('value',kind==ShaderKind.mathOp?25:kind==ShaderKind.mapRange?3:1),inputs:inputs.cast<int>(),x:number('x',1000),y:number('y',800),image:raw.containsKey('image')?MeshTexture.parse(raw['image']):null,clampDefaults872:defaults is List?defaults.map((v)=>(v as num).toDouble()).toList():null,mapDefaults873:range is List?range.map((v)=>(v as num).toDouble()).toList():null,mathDefaults874:mathDefaults is List?mathDefaults.map((v)=>(v as num).toDouble()).toList():null,hsvDefaults875:hsv is List?hsv.map((v)=>(v as num).toDouble()).toList():null,tone876:tone is List?tone.map((v)=>(v as num).toDouble()).toList():null,channels877:channels is List?channels.map((v)=>(v as num).toDouble()).toList():null,combineMode878:mode is int?mode:0);
  }
}
class ShaderSurface {
  const ShaderSurface(this.rgb,this.metallic,this.roughness,this.emission,this.opacity,{this.occlusion=1});
  final List<int> rgb;
  final double metallic,roughness,emission,opacity,occlusion;
}
class MeshShaderGraph {
  MeshShaderGraph(List<ShaderNode> nodes,List<int> outputs,{this.live=false}):nodes=List.unmodifiable(nodes),outputs=List.unmodifiable(outputs);
  static const maxNodes=32,maxImageDimension=256,maxImageNodes=4;
  int get imagePixels=>nodes.fold<int>(0,(sum,n)=>sum+(n.image==null?0:n.image!.width*n.image!.height));
  final bool live;
  final List<ShaderNode> nodes;
  final List<int> outputs;
  factory MeshShaderGraph.fromSurface(ShaderSurface s)=>MeshShaderGraph([
    ShaderNode(ShaderKind.rgb,rgb:s.rgb,x:30,y:20),
    for(final (i,v) in [s.metallic,s.roughness,s.emission,s.opacity].indexed)ShaderNode(ShaderKind.value,value:v,x:30+(i%2)*230.0,y:160+(i~/2)*130.0),
  ],[0,1,2,3,4]);
  factory MeshShaderGraph.parse(Object? raw){
    if(raw is! Map||raw.length!=3||![1,2,3,4,5,6].contains(raw['version'])||raw['version'] is! int||raw['nodes'] is! List||raw['outputs'] is! List)throw const FormatException('シェーダーグラフ形式不正');
    final ns=raw['nodes'] as List,os=raw['outputs'] as List;
    if(ns.isEmpty||ns.length>maxNodes||(os.length!=5&&!(raw['version']==6&&os.length==6))||os.any((v)=>v is! int))throw const FormatException('グラフ上限・出力不正');
    final g=MeshShaderGraph(ns.map(ShaderNode.parse).toList(),os.cast<int>(),live:raw['version']==4||raw['version']==5||raw['version']==6);g.order();if(raw['version']!=g.version)throw const FormatException('グラフバージョン不正');return g;
  }
  int get version{final spatial=_spatial(order());if(live)return outputs.length==6||outputs.skip(3).any((i)=>spatial[shaderRefNode879(i)])?6:nodes.any((n)=>n.kind.isImage)?5:4;return nodes.any((n)=>n.kind.isImage)||spatial[shaderRefNode879(outputs[1])]||spatial[shaderRefNode879(outputs[2])]?3:nodes.any((n)=>n.kind.spatial)?2:1;}
  Map<String,dynamic> toJson()=>{'version':version,'nodes':nodes.map((n)=>n.toJson()).toList(),'outputs':outputs};
  /// Type and cycle checking includes disconnected nodes; -1 is draft-only.
  List<int> order({bool complete=true,bool draft=false}){
    if(nodes.isEmpty||nodes.length>maxNodes||(outputs.length!=5&&outputs.length!=6))throw const FormatException('グラフ上限・出力不正');
    final marks=List<int>.filled(nodes.length,0),ordered=<int>[];
    for(final n in nodes){if((n.kind.usesColorMode880?(n.combineMode878<0||n.combineMode878>2):n.combineMode878!=0)||(n.kind==ShaderKind.combineColorRgb&&!validChannels877(n.channels877))||(n.kind.hasTone876&&!validTone876(n.kind,n.tone876))||n.rgb.length!=3||n.rgb.any((v)=>v<0||v>255)||!n.value.isFinite||n.value<0||n.value>(n.kind==ShaderKind.mathOp?25:n.kind==ShaderKind.mapRange?3:1)||(n.kind==ShaderKind.mathOp&&(!_mathMode874(n.value)||n.mathDefaults874.length!=3||n.mathDefaults874.any((v)=>!v.isFinite||v<0||v>1)||n.inputs.skip(n.activeInputs874).any((v)=>v!=-1)))||(n.kind==ShaderKind.hueSaturationValue&&(n.hsvDefaults875.length!=4||n.hsvDefaults875.indexed.any((e)=>!e.$2.isFinite||e.$2<0||e.$2>hsvMax875(e.$1))))||(n.kind==ShaderKind.mapRange&&(n.value!=n.value.truncateToDouble()||n.mapDefaults873.length!=5||n.mapDefaults873.any((v)=>!v.isFinite||v<0||v>1)))||!n.x.isFinite||n.x<0||n.x>1000||!n.y.isFinite||n.y<0||n.y>800||n.inputs.length!=n.kind.inputTypes.length||(n.kind==ShaderKind.clamp&&(n.clampDefaults872.length!=3||n.clampDefaults872.any((v)=>!v.isFinite||v<0||v>1)||(n.value!=0&&n.value!=1))))throw const FormatException('ノード設定不正');}
    if(nodes.where((n)=>n.kind.isImage).length>maxImageNodes)throw const FormatException('画像ノードは4個まで');
    for(final n in nodes){final t=n.image;if(t!=null&&(!n.kind.isImage||t.width>maxImageDimension||t.height>maxImageDimension)||complete&&n.kind.isImage&&t==null)throw const FormatException('画像ノードの画像設定不正（最大256px）');}
    late void Function(int) visit;
    void check(int ref,bool color){if(ref==-1&&!complete)return;final id=shaderRefNode879(ref);if(!_validShaderRef879(ref)||id>=nodes.length)throw const FormatException('未接続ソケットがあります');final split=nodes[id].kind==ShaderKind.separateColorRgb;if(split!=(shaderRefChannel879(ref)>=0)||nodes[id].kind.isColor!=color)throw const FormatException('色と数値のソケット型が異なります');visit(id);}
    visit=(i){if(marks[i]==1)throw const FormatException('循環接続はできません');if(marks[i]==2)return;marks[i]=1;final n=nodes[i];for(var j=0;j<n.inputs.length;j++){if(n.usesDefaults873&&n.inputs[j]==-1)continue;check(n.inputs[j],n.kind.inputTypes[j]);}marks[i]=2;ordered.add(i);};
    for(var i=0;i<nodes.length;i++){visit(i);}for(var i=0;i<outputs.length;i++){check(outputs[i],shaderOutputColors[i]);}
    if(complete){final spatial=_spatial(ordered);if(!draft&&!live&&(outputs.length==6||outputs.skip(3).any((i)=>spatial[shaderRefNode879(i)])))throw const FormatException('空間発光・アルファ・AO出力はGPUライブ専用です');if(!draft&&live&&!outputs.any((i)=>spatial[shaderRefNode879(i)]))throw const FormatException('GPU評価には空間出力が必要です');}
    return ordered;
  }
  MeshShaderGraph replace(int i,ShaderNode node){final n=List<ShaderNode>.of(nodes);n[i]=node;return MeshShaderGraph(n,outputs);}
  MeshShaderGraph connect(int target,int socket,int source){
    final MeshShaderGraph next;
    if(target==-1){final o=List<int>.of(outputs);o[socket]=source;next=MeshShaderGraph(nodes,o);}else{final n=nodes[target],a=List<int>.of(n.inputs);a[socket]=source;next=replace(target,n.edit(inputs:a));}
    next.order(complete:false);return next;
  }
  MeshShaderGraph remove(int i){int remap(int ref){final id=shaderRefNode879(ref);return id==i?-1:id>i?ref-1:ref;}return MeshShaderGraph([for(var j=0;j<nodes.length;j++)if(j!=i)nodes[j].edit(inputs:nodes[j].inputs.map(remap).toList())],outputs.map(remap).toList());}
  static double linear(int v){final x=v/255;return x<=.04045?x/12.92:math.pow((x+.055)/1.055,2.4).toDouble();}
  static int srgb(double v){final x=v.clamp(0.0,1.0);return (255*(x<=.0031308?12.92*x:1.055*math.pow(x,1/2.4)-.055)).round().clamp(0,255).toInt();}
  List<bool> _spatial(List<int> ordered){final spatial=List<bool>.filled(nodes.length,false);for(final i in ordered){final n=nodes[i];spatial[i]=n.kind.spatial||n.inputs.any((j)=>j>=0&&spatial[shaderRefNode879(j)]);}return spatial;}
  bool get spatialColor=>_spatial(order(draft:true))[shaderRefNode879(outputs[0])];
  bool get spatialMetallic=>_spatial(order(draft:true))[shaderRefNode879(outputs[1])];
  bool get spatialRoughness=>_spatial(order(draft:true))[shaderRefNode879(outputs[2])];
  bool get spatialOrm=>spatialMetallic||spatialRoughness;
  bool get spatialEmission=>_spatial(order(draft:true))[shaderRefNode879(outputs[3])];
  bool get spatialOpacity=>_spatial(order(draft:true))[shaderRefNode879(outputs[4])];
  bool get spatialOcclusion=>outputs.length==6&&_spatial(order(draft:true))[shaderRefNode879(outputs[5])];
  bool get requiresLive=>outputs.length==6||spatialEmission||spatialOpacity;
  bool get spatialOutputs=>spatialColor||spatialOrm||spatialEmission||spatialOpacity||spatialOcclusion;
  bool get needsBake=>!live&&spatialOutputs&&!requiresLive;
  bool get canLive=>spatialOutputs;
  MeshShaderGraph withLive(bool enabled){final g=MeshShaderGraph(nodes,outputs,live:enabled);g.order();return g;}
  static double _smooth(double x)=>x*x*(3-2*x);
  // Port of StudioShaderEvaluation464: bounded unsigned 32-bit lattice hash.
  static double _hash(int x,int y){var h=(x*374761393+y*668265263)&0xffffffff;h=((h^(h>>13))*1274126177)&0xffffffff;return (h^(h>>16))/4294967295.0;}
  static double noiseAt(Offset uv,double value){final p=uv*(1+63*value),x=p.dx.floor(),y=p.dy.floor();final u=_smooth(p.dx-x),v=_smooth(p.dy-y),a=_hash(x,y),b=_hash(x+1,y),c=_hash(x,y+1),d=_hash(x+1,y+1);final ab=a+(b-a)*u,cd=c+(d-c)*u;return (ab+(cd-ab)*v).clamp(0.0,1.0).toDouble();}
  ShaderSurface evaluate({Offset uv=const Offset(.5,.5)})=>_evaluate(order(),uv);
  ShaderSurface _evaluate(List<int> ordered,Offset uv){
    final values=List<List<double>>.generate(nodes.length,(_)=>[0]);
    final coord=Offset(uv.dx.clamp(0.0,1.0).toDouble(),uv.dy.clamp(0.0,1.0).toDouble());
    List<double> read(int ref){final r=values[shaderRefNode879(ref)],channel=shaderRefChannel879(ref);return channel<0?r:[r[channel]];}
    for(final i in ordered){
      final n=nodes[i];double scalar(int k)=>n.usesDefaults873&&n.inputs[k]==-1?(n.kind==ShaderKind.clamp?n.clampDefaults872[k]:n.kind==ShaderKind.mapRange?n.mapDefaults873[k]:n.kind==ShaderKind.mathOp?n.mathDefaults874[k]:n.hsvDefaults875[k]):read(n.inputs[k])[0];
      List<double> mix(bool ramp){final f=scalar(2),t=ramp?f*f*(3-2*f):f;return List.generate(3,(j)=>read(n.inputs[0])[j]*(1-t)+read(n.inputs[1])[j]*t);}
      double clamp872(){
        final lo=scalar(1),hi=scalar(2),value=scalar(0);
        // Blender Min Max deliberately differs from Range when limits cross.
        return n.value==0?math.min(math.max(value,lo),hi):math.min(math.max(value,math.min(lo,hi)),math.max(lo,hi));
      }
      double range873(){
        final fromMin=scalar(1),fromMax=scalar(2),toMin=scalar(3),toMax=scalar(4);
        final width=fromMax-fromMin;
        var t=width==0?0.0:((scalar(0)-fromMin)/width).clamp(-1e6,1e6).toDouble();
        if(n.value!=1)t=t.clamp(0.0,1.0).toDouble();
        if(n.value==2)t=t*t*(3-2*t);
        if(n.value==3)t=t*t*t*(t*(t*6-15)+10);
        return (toMin+t*(toMax-toMin)).clamp(-1e6,1e6).toDouble();
      }
      double math874(){
        final mode=n.value.toInt(),a=scalar(0),b=scalar(1),c=scalar(2);
        final v=switch(mode&15){
          0=>a+b,1=>a-b,2=>a*b,3=>b==0?0.0:a/b,4=>a*b+c,
          5=>math.min(a,b),6=>math.max(a,b),7=>a.abs(),8=>a<b?1.0:0.0,_=>a>b?1.0:0.0,
        };
        return (mode&16)==0?v:v.clamp(0.0,1.0).toDouble();
      }
      List<double> hsv875(){
        final rgb=n.inputs[4]==-1?n.rgb.map(linear).toList():read(n.inputs[4]);
        final hi=rgb.reduce(math.max),lo=rgb.reduce(math.min),d=hi-lo;
        final h=d==0?0.0:hi==rgb[0]?(rgb[1]-rgb[2])/d:hi==rgb[1]?2+(rgb[2]-rgb[0])/d:4+(rgb[0]-rgb[1])/d;
        final hue=((h/6+scalar(0)+.5)%1)*6;
        final saturation=(hi==0?0.0:d/hi*scalar(1)).clamp(0.0,1.0);
        final value=hi*scalar(2),fac=scalar(3);
        return List.generate(3,(k){
          final phase=(hue+[5,3,1][k])%6;
          final chroma=(math.min(phase,4-phase)).clamp(0.0,1.0);
          final corrected=value*(1-saturation*chroma);
          return math.max(0.0,rgb[k]+fac*(corrected-rgb[k]));
        });
      }
      List<double> tone(){
        final rgb=n.inputs[0]<0?n.rgb.map(linear).toList():read(n.inputs[0]);
        double at(int k)=>n.inputs[k]<0?n.tone876[k-1]:read(n.inputs[k])[0];
        final a=at(1);
        if(n.kind==ShaderKind.gamma)return rgb.map((v)=>v>0?math.pow(v,a).toDouble():v).toList();
        final b=at(2);
        return rgb.map((v)=>math.max(0.0,a+v*(1+b)-.5*b)).toList();
      }
      double luminance877(){
        final rgb=n.inputs[0]<0?n.rgb.map(linear).toList():read(n.inputs[0]);
        return .2126*rgb[0]+.7152*rgb[1]+.0722*rgb[2];
      }
      List<double> combine878(){
        final c=[for(var j=0;j<3;j++)n.inputs[j]<0?n.channels877[j]:read(n.inputs[j])[0]];
        if(n.combineMode878==0)return c;
        final h=c[0]%1*6;
        final pure=[(h-3).abs()-1,2-(h-2).abs(),2-(h-4).abs()];
        final level=c[2];
        final chroma=n.combineMode878==1?level*c[1]:(1-(2*level-1).abs())*c[1];
        final min=n.combineMode878==1?level-chroma:level-chroma*.5;
        return [for(final p in pure)min+p.clamp(0.0,1.0)*chroma];
      }
      List<double> separate880(){
        final rgb=n.inputs[0]<0?n.rgb.map(linear).toList():read(n.inputs[0]);
        if(n.combineMode878==0)return rgb;
        final hi=math.max(rgb[0],math.max(rgb[1],rgb[2])),lo=math.min(rgb[0],math.min(rgb[1],rgb[2]));
        final delta=hi-lo,sum=hi+lo,level=n.combineMode878==1?hi:math.min(1.0,sum*.5);
        if(delta==0||(n.combineMode878==1&&hi==0))return [0,0,level];
        final denominator=n.combineMode878==1?hi:level>.5?2-sum:sum;
        final sector=hi==rgb[0]?(rgb[1]-rgb[2])/delta:hi==rgb[1]?2+(rgb[2]-rgb[0])/delta:4+(rgb[0]-rgb[1])/delta;
        return [(sector/6)%1,denominator==0?0:delta/denominator,level];
      }
      values[i]=switch(n.kind){ShaderKind.rgb=>n.rgb.map(linear).toList(),ShaderKind.value=>[n.value],ShaderKind.mixRgb=>mix(false),ShaderKind.colorRamp=>mix(true),ShaderKind.multiply=>[scalar(0)*scalar(1)],ShaderKind.add=>[(scalar(0)+scalar(1)).clamp(0.0,1.0).toDouble()],ShaderKind.invert=>[1-scalar(0)],ShaderKind.uvU=>[coord.dx],ShaderKind.uvV=>[coord.dy],ShaderKind.noise=>[noiseAt(coord,n.value)],ShaderKind.checker=>[(((coord.dx*(2+30*n.value)).floor()+(coord.dy*(2+30*n.value)).floor())&1).toDouble()],ShaderKind.imageTexture=>n.image!.sample(coord).map(linear).toList(),ShaderKind.imageValue=>[n.image!.sample(coord).reduce((a,b)=>a+b)/765.0],ShaderKind.clamp=>[clamp872()],ShaderKind.mapRange=>[range873()],ShaderKind.mathOp=>[math874()],ShaderKind.hueSaturationValue=>hsv875(),ShaderKind.gamma||ShaderKind.brightContrast=>tone(),ShaderKind.rgbToBw=>[luminance877()],ShaderKind.combineColorRgb=>combine878(),ShaderKind.separateColorRgb=>separate880()}.map((v)=>v.clamp(-1e6,1e6).toDouble()).toList();
    }
    double normalized(int output)=>read(outputs[output])[0].clamp(0.0,1.0).toDouble();
    return ShaderSurface(read(outputs[0]).map(srgb).toList(),normalized(1),normalized(2),normalized(3),normalized(4),occlusion:outputs.length==6?normalized(5):1);
  }
  static const bakeSize=256;
  /// Spatial scalar sockets replace their ORM channels. Existing AO and any
  /// constant-driven channel are retained. Preserve higher-resolution maps.
  MeshTexture bakeOrm(MeshTexture? existing,{int size=bakeSize}){
    final ordered=order(),spatial=_spatial(ordered),metal=spatial[shaderRefNode879(outputs[1])],rough=spatial[shaderRefNode879(outputs[2])];
    if((!metal&&!rough)||size<2||size>bakeSize)throw const FormatException('ORMベイク設定不正');
    final w=math.max(size,existing?.width??0),h=math.max(size,existing?.height??0);
    final hex=StringBuffer(),bytes=List.generate(256,(i)=>i.toRadixString(16).padLeft(2,'0'));
    int quantize(double x)=>(x.clamp(0.0,1.0)*255).round();
    for(var y=0;y<h;y++){for(var x=0;x<w;x++){
      final uv=Offset((x+.5)/w,1-(y+.5)/h),surface=_evaluate(ordered,uv),prior=existing?.sample(uv)??[255,255,255];
      // ORM is linear data, not sRGB color. Runtime factors are normalized to 1
      // for replaced channels by MeshDocument.withShaderGraph.
      hex.write(bytes[prior[0]]);hex.write(bytes[rough?quantize(surface.roughness):prior[1]]);hex.write(bytes[metal?quantize(surface.metallic):prior[2]]);
    }}
    return MeshTexture.parse({'width':w,'height':h,'rgb_hex':hex.toString()});
  }
  MeshTexture bakeBaseColor({int size=bakeSize}){
    final ordered=order();if(!_spatial(ordered)[shaderRefNode879(outputs[0])]||size<2||size>bakeSize)throw const FormatException('UVベイク設定不正');
    final hex=StringBuffer();final bytes=List.generate(256,(i)=>i.toRadixString(16).padLeft(2,'0'));
    for(var y=0;y<size;y++){for(var x=0;x<size;x++){
      // Texture row zero is the top; sample pixel centers in AVSM UV space.
      final surface=_evaluate(ordered,Offset((x+.5)/size,1-(y+.5)/size));
      for(final c in surface.rgb){hex.write(bytes[c]);}
    }}
    return MeshTexture.parse({'width':size,'height':size,'rgb_hex':hex.toString()});
  }
}

Future<MeshShaderGraph?> showMeshShaderGraph(BuildContext context,MeshShaderGraph graph,ShaderSurface current)=>showDialog<MeshShaderGraph>(context:context,builder:(_)=>_ShaderGraphDialog(graph,current));
class _ShaderGraphDialog extends StatefulWidget {
  const _ShaderGraphDialog(this.initial,this.current);
  final MeshShaderGraph initial;final ShaderSurface current;
  @override State<_ShaderGraphDialog> createState()=>_ShaderGraphDialogState();
}
const _nodeWidth=184.0,_header=34.0,_socketHeight=32.0;
const _outPos=Offset(810,30);
const _canvas=Size(1200,1000);
Color _socketColor(bool color)=>color?Colors.amber:Colors.blueGrey;
class _ShaderGraphDialogState extends State<_ShaderGraphDialog>{
  late MeshShaderGraph graph=MeshShaderGraph(widget.initial.nodes,widget.initial.outputs);
  int? source;int? selected;String error='';
  final controller=TransformationController();bool fitted=false;
  @override void dispose(){controller.dispose();super.dispose();}
  void connect(int target,int socket){if(source==null){setState(()=>error='先に出力ソケットをタップしてください。長押しで接続解除。');return;}try{final next=graph.connect(target,socket,source!);setState((){graph=next;source=null;error='';});}on FormatException catch(e){setState(()=>error=e.message);}}
  void unlink(int target,int socket)=>setState((){graph=graph.connect(target,socket,-1);error='';});
  void add(ShaderKind kind){if(graph.nodes.length>=MeshShaderGraph.maxNodes)return;final i=graph.nodes.length;setState((){graph=MeshShaderGraph([...graph.nodes,ShaderNode(kind,rgb:kind==ShaderKind.hueSaturationValue?const [231,231,231]:kind==ShaderKind.separateColorRgb?const [231,231,231]:kind==ShaderKind.rgbToBw?const [188,188,188]:const [255,255,255],value:kind==ShaderKind.clamp||kind==ShaderKind.mapRange||kind==ShaderKind.mathOp?0:.5,x:260+(i%2)*230.0,y:30+(i%5)*150.0)],graph.outputs);selected=i;error='';});}
  Future<void> chooseImage(int index) async {
    final before=graph,node=graph.nodes[index];
    try{final file=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'画像',extensions:['png','jpg','jpeg','webp','bmp'],mimeTypes:['image/png','image/jpeg','image/webp','image/bmp'],uniformTypeIdentifiers:['public.image'])]);
      if(file==null||!mounted||!identical(graph,before))return;
      if(await file.length()>MeshTexture.maxInputBytes)throw const FormatException('画像は16 MiB以下');
      final image=await MeshTexture.fromEncoded(await file.readAsBytes(),dataMap:node.kind==ShaderKind.imageValue,dimensionLimit:MeshShaderGraph.maxImageDimension);
      if(!mounted||!identical(graph,before))return;
      setState((){graph=graph.replace(index,node.edit(image:image));error='';});
    }catch(e){if(mounted&&identical(graph,before))setState(()=>error='画像ノード: $e');}
  }
  void move(int i,Offset d){final n=graph.nodes[i];setState(()=>graph=graph.replace(i,n.edit(x:(n.x+d.dx).clamp(0.0,1000.0).toDouble(),y:(n.y+d.dy).clamp(0.0,800.0).toDouble())));}
  Widget socket(bool color,String label,{required VoidCallback onTap,VoidCallback? onLongPress,bool active=false})=>InkWell(onTap:onTap,onLongPress:onLongPress,child:Container(height:_socketHeight,padding:const EdgeInsets.symmetric(horizontal:6),color:active?Theme.of(context).colorScheme.primaryContainer:null,child:Row(children:[Icon(Icons.circle,size:12,color:_socketColor(color)),const SizedBox(width:5),Expanded(child:Text(label,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:11)))])));
  Widget nodeCard(int i){final n=graph.nodes[i],scheme=Theme.of(context).colorScheme;return Positioned(left:n.x,top:n.y,width:_nodeWidth,child:Material(elevation:selected==i?5:2,color:scheme.surface,shape:RoundedRectangleBorder(side:BorderSide(color:selected==i?scheme.primary:scheme.outlineVariant),borderRadius:BorderRadius.circular(5)),clipBehavior:Clip.antiAlias,child:Column(mainAxisSize:MainAxisSize.min,children:[
    SizedBox(height:_header,child:Row(children:[Expanded(child:GestureDetector(behavior:HitTestBehavior.opaque,onTap:()=>setState(()=>selected=i),onPanStart:(_)=>setState(()=>selected=i),onPanUpdate:(d)=>move(i,d.delta),child:Container(height:_header,color:scheme.secondaryContainer,alignment:Alignment.centerLeft,padding:const EdgeInsets.only(left:6),child:Text('${i+1}  ${n.kind==ShaderKind.separateColorRgb?'${avsText822(context,n.kind.label)} (${n.combineMode878==1?'HSV':n.combineMode878==2?'HSL':'RGB'})':avsText822(context,n.kind.label)}',style:const TextStyle(fontSize:12))))),if(n.kind!=ShaderKind.separateColorRgb)InkWell(onTap:()=>setState((){source=source==i?null:i;error='';}),child:Container(width:32,height:_header,color:source==i?scheme.primaryContainer:scheme.secondaryContainer,child:Icon(Icons.circle,size:14,color:_socketColor(n.kind.isColor))))])),
    if(n.kind==ShaderKind.separateColorRgb)
      for(var channel=0;channel<3;channel++)InkWell(
        key:ValueKey('split879-$i-$channel'),
        onTap:()=>setState((){final ref=shaderChannelRef879(i,channel);source=source==ref?null:ref;error='';}),
        child:Container(height:_socketHeight,padding:const EdgeInsets.only(right:10),
          color:source==shaderChannelRef879(i,channel)?scheme.primaryContainer:null,
          child:Row(mainAxisAlignment:MainAxisAlignment.end,children:[
            Text(avsText822(context,n.splitLabel880(channel)),style:const TextStyle(fontSize:11)),
            const SizedBox(width:5),Icon(Icons.circle,size:12,color:_socketColor(false))]))),
    for(var j=0;j<n.activeInputs874;j++)socket(n.kind.inputTypes[j],'${avsText822(context,n.inputLabel878(j))}  ${_shaderRefLabel879(n.inputs[j],graph.nodes)=='未接続'?avsText822(context,'未接続'):_shaderRefLabel879(n.inputs[j],graph.nodes)}', onTap:()=>connect(i,j),onLongPress:()=>unlink(i,j)),
    if(n.kind==ShaderKind.clamp)DropdownButton<int>(
      value:n.value.toInt(),items: [DropdownMenuItem(value:0,child:Text(avsMessage822(context,'gui.6bbd72b93fb75605'))),DropdownMenuItem(value:1,child:Text(avsMessage822(context,'gui.20818f0ccaf4021e')))],
      onChanged:(v){if(v!=null)setState(()=>graph=graph.replace(i,n.edit(value:v.toDouble())));}),
    if(n.kind==ShaderKind.mapRange)DropdownButton<int>(
      value:n.value.toInt(),items: [DropdownMenuItem(value:0,child:Text(avsMessage822(context,'gui.0e650bec7ea040a5'))),DropdownMenuItem(value:1,child:Text(avsMessage822(context,'gui.fa8002063de95897'))),DropdownMenuItem(value:2,child:Text(avsMessage822(context,'gui.004a942735e92fd0'))),DropdownMenuItem(value:3,child:Text(avsMessage822(context,'gui.cf077ad0e2ed7271')))],
      onChanged:(v){if(v!=null)setState(()=>graph=graph.replace(i,n.edit(value:v.toDouble())));}),
    if(n.kind==ShaderKind.mathOp)DropdownButton<int>(
      isExpanded:true,menuWidth:272,value:n.value.toInt()&15,items:[for(var k=0;k<_mathLabels874.length;k++)DropdownMenuItem(value:k,child:Text(avsText822(context,_mathLabels874[k]),maxLines:1,overflow:TextOverflow.ellipsis))],
      onChanged:(v){if(v!=null)setState(()=>graph=graph.replace(i,n.edit(value:((n.value.toInt()&16)|v).toDouble(),inputs:[for(var j=0;j<3;j++)j<_mathArity874(v)?n.inputs[j]:-1])));}),
    if(n.kind==ShaderKind.mathOp)CheckboxListTile(
      title: Text(avsMessage822(context,'gui.5efc087ceb50086f')),dense:true,visualDensity:VisualDensity.compact,
      value:(n.value.toInt()&16)!=0,onChanged:(v)=>setState(()=>graph=graph.replace(i,n.edit(value:((n.value.toInt()&15)|(v==true?16:0)).toDouble())))),
    if(n.usesDefaults873&&!n.kind.hasTone876&&n.kind!=ShaderKind.hueSaturationValue&&n.kind!=ShaderKind.combineColorRgb&&n.kind!=ShaderKind.rgbToBw&&n.kind!=ShaderKind.separateColorRgb)
      for(var j=0;j<n.activeInputs874;j++)if(n.inputs[j]==-1)SizedBox(height:38,child:Row(children:[
        Padding(padding:const EdgeInsets.only(left:4),child:Text(n.kind==ShaderKind.clamp?_shaderInputLabelsL10n0(context)[j]:n.kind==ShaderKind.mapRange?_shaderInputLabelsL10n1(context)[j]:_shaderInputLabelsL10n2(context)[j])),
        Expanded(child:Slider(value:(n.kind==ShaderKind.clamp?n.clampDefaults872:n.kind==ShaderKind.mapRange?n.mapDefaults873:n.mathDefaults874)[j],semanticFormatterCallback:(v)=>v.toStringAsFixed(2),onChanged:(v){
          final clamp=n.kind==ShaderKind.clamp,r=n.kind==ShaderKind.mapRange;final defaults=[...(clamp?n.clampDefaults872:r?n.mapDefaults873:n.mathDefaults874)];defaults[j]=v;setState(()=>graph=graph.replace(i,clamp?n.edit(clampDefaults872:defaults):r?n.edit(mapDefaults873:defaults):n.edit(mathDefaults874:defaults)));
        })),
        Text((n.kind==ShaderKind.clamp?n.clampDefaults872:n.kind==ShaderKind.mapRange?n.mapDefaults873:n.mathDefaults874)[j].toStringAsFixed(2)),const SizedBox(width:4)])),
    if(n.kind==ShaderKind.hueSaturationValue)
      for(var j=0;j<4;j++)if(n.inputs[j]==-1)SizedBox(height:38,child:Row(children:[
        Padding(padding:const EdgeInsets.only(left:4),child:Text(avsText822(context,n.kind.inputLabels[j]))),
        Expanded(child:Slider(value:n.hsvDefaults875[j],max:hsvMax875(j),onChanged:(v){
          final defaults=[...n.hsvDefaults875];defaults[j]=v;setState(()=>graph=graph.replace(i,n.edit(hsvDefaults875:defaults)));
        })),
        Text(n.hsvDefaults875[j].toStringAsFixed(2)),const SizedBox(width:4)])),
    if(n.kind.hasTone876)
      for(var j=1;j<n.inputs.length;j++)if(n.inputs[j]==-1)Padding(
        padding:const EdgeInsets.symmetric(horizontal:8,vertical:4),
        child:TextFormField(key:ValueKey('tone876-$i-$j'),initialValue:n.tone876[j-1].toString(),
          decoration:InputDecoration(labelText:avsText822(context,n.kind.inputLabels[j]),isDense:true),
          keyboardType:const TextInputType.numberWithOptions(decimal:true,signed:true),
          onChanged:(text){final v=double.tryParse(text);if(v==null||!v.isFinite||v<toneMin876(n.kind)||v>toneMax876(n.kind))return;
            final current=graph.nodes[i];final values=[...current.tone876];values[j-1]=v;
            setState(()=>graph=graph.replace(i,current.edit(tone876:values)));})),
    if(n.kind.usesColorMode880)DropdownButton<int>(
      key:ValueKey('colorMode878-$i'),isExpanded:true,value:n.combineMode878,
      items:const [
        DropdownMenuItem(value:0,child:Text('RGB')),
        DropdownMenuItem(value:1,child:Text('HSV')),
        DropdownMenuItem(value:2,child:Text('HSL')),
      ],
      onChanged:(v){if(v!=null)setState(()=>graph=graph.replace(i,n.edit(combineMode878:v)));}),
    if(n.kind==ShaderKind.combineColorRgb)
      for(var j=0;j<3;j++)if(n.inputs[j]==-1)SizedBox(height:38,child:Row(children:[
        Padding(padding:const EdgeInsets.only(left:4),child:Text(avsText822(context,n.inputLabel878(j)))),
        Expanded(child:Slider(key:ValueKey('combine877-$i-$j'),value:n.channels877[j],onChanged:(v){
          final channels=[...n.channels877];channels[j]=v;setState(()=>graph=graph.replace(i,n.edit(channels877:channels)));
        })),
        Text(n.channels877[j].toStringAsFixed(2)),const SizedBox(width:4)])),
    if(n.hasColorEditor875)SizedBox(height:34,child:TextButton.icon(onPressed:()=>setState(()=>selected=i),icon:Container(width:18,height:18,color:Color.fromARGB(255,n.rgb[0],n.rgb[1],n.rgb[2])),label: Text(avsMessage822(context,'gui.cc57343181fbd88b')))),
    if(n.kind.isImage)SizedBox(height:34,child:TextButton(onPressed:()=>chooseImage(i),child:Text(n.image==null?avsMessage822(context,'gui.20dd860f3fe323be'):avsFormat822(context,'format.7c3531e2bf10b57b',{'v1': (n.image!.width).toString(), 'v2': (n.image!.height).toString()})))),
    if(n.kind.hasValue)SizedBox(height:34,child:TextButton(onPressed:()=>setState(()=>selected=i),child:Text(n.value.toStringAsFixed(3))))
  ])));}
  Widget outputCard()=>Positioned(left:_outPos.dx,top:_outPos.dy,width:_nodeWidth,child:Material(elevation:2,shape:RoundedRectangleBorder(side:BorderSide(color:Theme.of(context).colorScheme.outlineVariant),borderRadius:BorderRadius.circular(5)),clipBehavior:Clip.antiAlias,child:Column(mainAxisSize:MainAxisSize.min,children:[Container(height:_header,color:Theme.of(context).colorScheme.primaryContainer,alignment:Alignment.centerLeft,padding:const EdgeInsets.only(left:6),child:Row(children:[ Expanded(child:Text(avsMessage822(context,'gui.993353e7fbc492ee'),style:TextStyle(fontSize:12))),IconButton(padding:EdgeInsets.zero,tooltip:graph.outputs.length==5?avsMessage822(context,'gui.1edd52acbb57ac29'):avsMessage822(context,'gui.0d39126a929e76de'),onPressed:()=>setState((){graph=MeshShaderGraph(graph.nodes,graph.outputs.length==5?[...graph.outputs,-1]:graph.outputs.take(5).toList());}),icon:Icon(graph.outputs.length==5?Icons.add:Icons.remove,size:16))])),for(var i=0;i<graph.outputs.length;i++)socket(shaderOutputColors[i],'${avsText822(context,shaderOutputNames[i])} ${_shaderRefLabel879(graph.outputs[i],graph.nodes)=='未接続'?avsText822(context,'未接続'):_shaderRefLabel879(graph.outputs[i],graph.nodes)}',onTap:()=>connect(-1,i),onLongPress:()=>unlink(-1,i))])));
  void fit(Size viewport){final scale=math.min(viewport.width/_canvas.width,viewport.height/_canvas.height).clamp(.2,1.0).toDouble();controller.value=Matrix4.identity()..scale(scale,scale,1.0);}
  @override Widget build(BuildContext context){ShaderSurface? surface;String status='';try{surface=(graph.requiresLive?graph.withLive(true):graph).evaluate();}on FormatException catch(e){status=e.message;}
    final active=selected==null?null:graph.nodes[selected!];
    return Dialog.fullscreen(child:SafeArea(child:Column(children:[
      Row(children:[IconButton(tooltip:avsMessage822(context,'gui.68f563da140e772e'),onPressed:()=>Navigator.pop(context),icon:const Icon(Icons.close)), Expanded(child:Text(avsMessage822(context,'gui.65a373a36eebe2ce'),maxLines:1,overflow:TextOverflow.ellipsis)),PopupMenuButton<ShaderKind>(tooltip:avsMessage822(context,'gui.1eb411c20b2dd334'),enabled:graph.nodes.length<MeshShaderGraph.maxNodes,onSelected:add,itemBuilder:(_)=>[for(final k in ShaderKind.values)PopupMenuItem(value:k,enabled:!k.isImage||graph.nodes.where((n)=>n.kind.isImage).length<MeshShaderGraph.maxImageNodes,child:Text(avsText822(context,k.label)))],icon:const Icon(Icons.add)),IconButton(tooltip:avsMessage822(context,'gui.bdef20bf803402d1'),onPressed:()=>setState((){graph=MeshShaderGraph.fromSurface(widget.current);selected=null;source=null;error='';}),icon:const Icon(Icons.restart_alt)),PopupMenuButton<bool>(tooltip:avsMessage822(context,'gui.c445889c56c9555e'),enabled:surface!=null,onSelected:(live)=>Navigator.pop(context,graph.withLive(live)),itemBuilder:(_)=>[if(surface!=null&&!graph.requiresLive)PopupMenuItem(value:false,child:Text(graph.needsBake?avsMessage822(context,'gui.1d7c58834a1e6175'):avsMessage822(context,'gui.6e33607790b1bd5d'))),if(surface!=null&&graph.canLive) PopupMenuItem(value:true,child:Text(avsMessage822(context,'gui.8c7d8227a661a9a9')))],child: Padding(padding:EdgeInsets.all(8),child:Text(avsMessage822(context,'gui.1b7c158d21451dd0'))))]),
      Padding(padding:const EdgeInsets.symmetric(horizontal:8),child:Text(source==null?avsMessage822(context,'gui.6d665ab044690c78'):avsFormat822(context,'format.0c6a361c3b57f859',{'v1': _shaderRefLabel879(source!,graph.nodes)=='未接続'?avsText822(context,'未接続'):_shaderRefLabel879(source!,graph.nodes)}),style:Theme.of(context).textTheme.bodySmall)),
      Expanded(child:LayoutBuilder(builder:(context,c){final viewport=Size(c.maxWidth,c.maxHeight);if(!fitted){fitted=true;WidgetsBinding.instance.addPostFrameCallback((_) {if(mounted)fit(viewport);});}return Stack(children:[Positioned.fill(child:InteractiveViewer(transformationController:controller,constrained:false,minScale:.2,maxScale:2.5,boundaryMargin:const EdgeInsets.all(400),child:SizedBox(width:_canvas.width,height:_canvas.height,child:Stack(children:[Positioned.fill(child:CustomPaint(painter:_ShaderWires(graph,Theme.of(context).colorScheme.outlineVariant))),for(var i=0;i<graph.nodes.length;i++)nodeCard(i),outputCard()])))),Positioned(right:4,bottom:4,child:IconButton.filledTonal(tooltip:avsMessage822(context,'gui.14b69b65c2d63b4b'),onPressed:()=>fit(viewport),icon:const Icon(Icons.fit_screen)))]);})),
      if(active!=null)Row(children:[Padding(padding:const EdgeInsets.all(8),child:Text('#${selected!+1} ${avsText822(context,active.kind.label)}')),if(active.kind.hasValue)Expanded(child:Slider(value:active.value,onChanged:(v)=>setState(()=>graph=graph.replace(selected!,active.edit(value:v))))),if(active.hasColorEditor875)Expanded(child:TextButton(onPressed:()async{final before=graph,index=selected!;final c=await showColorCircle(context,Color.fromARGB(255,active.rgb[0],active.rgb[1],active.rgb[2]));if(!mounted||c==null||!identical(graph,before))return;final n=c.toARGB32();setState(()=>graph=graph.replace(index,active.edit(rgb:[(n>>16)&255,(n>>8)&255,n&255])));},child: Text(avsMessage822(context,'gui.987c254d1b6b3907')))),const Spacer(),IconButton(tooltip:avsMessage822(context,'gui.a283adeaaf6ffc8b'),onPressed:graph.nodes.length==1?null:()=>setState((){graph=graph.remove(selected!);selected=null;source=null;error='';}),icon:const Icon(Icons.delete_outline))]),
      Padding(padding:const EdgeInsets.all(8),child:surface==null?Text(avsDiagnostic822(context,error.isNotEmpty?error:status),style:TextStyle(color:Theme.of(context).colorScheme.error)):Column(crossAxisAlignment:CrossAxisAlignment.start,children:[if(error.isNotEmpty)Text(avsDiagnostic822(context,error),style:TextStyle(color:Theme.of(context).colorScheme.error)),if(graph.needsBake) Text(avsMessage822(context,'gui.d8a8a2e6c1eafa1e')),Row(children:[Container(width:24,height:24,color:Color.fromARGB(255,surface.rgb[0],surface.rgb[1],surface.rgb[2])),const SizedBox(width:8),Expanded(child:Text(avsFormat822(context,'format.e4b1688238047e98',{'v1': (surface.metallic.toStringAsFixed(2)).toString(), 'v2': (surface.roughness.toStringAsFixed(2)).toString(), 'v3': (surface.emission.toStringAsFixed(2)).toString(), 'v4': (surface.opacity.toStringAsFixed(2)).toString(), 'v5': (graph.outputs.length == 6 ? ' / AO ${surface.occlusion.toStringAsFixed(2)}' : '').toString()})))])])),
    ])));
  }
}
class _ShaderWires extends CustomPainter {
  _ShaderWires(this.graph,this.grid);final MeshShaderGraph graph;final Color grid;
  @override void paint(Canvas canvas,Size size){final dots=Paint()..color=grid.withValues(alpha:.45);for(var x=0.0;x<size.width;x+=24){for(var y=0.0;y<size.height;y+=24){canvas.drawCircle(Offset(x,y),1,dots);}}
    void wire(int source,Offset end,bool color){final id=shaderRefNode879(source);if(!_validShaderRef879(source)||id>=graph.nodes.length)return;final n=graph.nodes[id],channel=shaderRefChannel879(source);final start=Offset(n.x+_nodeWidth-16,n.y+(channel<0?_header/2:_header+(channel+.5)*_socketHeight)),bend=math.max(40.0,(end.dx-start.dx).abs()*.5);final path=Path()..moveTo(start.dx,start.dy)..cubicTo(start.dx+bend,start.dy,end.dx-bend,end.dy,end.dx,end.dy);canvas.drawPath(path,Paint()..color=_socketColor(color)..style=PaintingStyle.stroke..strokeWidth=2);}
    for(final n in graph.nodes){for(var j=0;j<n.inputs.length;j++){wire(n.inputs[j],Offset(n.x+12,n.y+_header+(j+.5+(n.kind==ShaderKind.separateColorRgb?3:0))*_socketHeight),n.kind.inputTypes[j]);}}
    for(var j=0;j<graph.outputs.length;j++){wire(graph.outputs[j],_outPos+Offset(12,_header+(j+.5)*_socketHeight),shaderOutputColors[j]);}
  }
  @override bool shouldRepaint(covariant _ShaderWires old)=>old.graph!=graph||old.grid!=grid;
}

List<String> _shaderInputLabelsL10n0(BuildContext context)=>[avsText822(context,'値','Value'),avsText822(context,'最小','Min'),avsText822(context,'最大','Max')];

List<String> _shaderInputLabelsL10n1(BuildContext context)=>[avsText822(context,'値','Value'),avsText822(context,'元 最小','From Min'),avsText822(context,'元 最大','From Max'),avsText822(context,'先 最小','To Min'),avsText822(context,'先 最大','To Max')];

List<String> _shaderInputLabelsL10n2(BuildContext context)=>[avsText822(context,'値 A','Value A'),avsText822(context,'値 B','Value B'),avsText822(context,'値 C','Value C')];
