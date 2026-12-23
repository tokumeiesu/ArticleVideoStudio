import 'avs_language822.dart';
import 'dart:convert';
import 'dart:ffi' hide Size;
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:ffi/ffi.dart';
import 'package:flutter/material.dart';
import 'platform/native_library.dart';

typedef PhotoSource935=({int w,int h,Uint8List rgba});
typedef PhotoResult935=({bool changed,Uint8List data});
Future<PhotoSource935> readPhoto935(String path) async {
  final f=File(path);
  if(await f.length()>64*1024*1024)throw StateError('画像が64 MiBを超えています');
  final b=await ui.ImmutableBuffer.fromUint8List(await f.readAsBytes());
  try {
    final d=await ui.ImageDescriptor.encoded(b);
    try {
      final w=d.width,h=d.height;
      if(w>8192||h>8192||w*h>16*1024*1024)throw StateError('画像は長辺8192ピクセル、最大16メガピクセルです');
      final c=await d.instantiateCodec();
      try{
        final i=(await c.getNextFrame()).image;
        try{final p=(await i.toByteData(format:ui.ImageByteFormat.rawStraightRgba))!;return (w:w,h:h,rgba:p.buffer.asUint8List(p.offsetInBytes,p.lengthInBytes));}
        finally{i.dispose();}
      }finally{c.dispose();}
    }finally{d.dispose();}
  }finally{b.dispose();}
}
Future<PhotoResult935> processPhoto935(PhotoSource935 src,Map<String,Object?> req,{Uint8List? mask,bool png=false}) {
  final (w,h,body,bytes,coverage)=(src.w,src.h,jsonEncode(req),TransferableTypedData.fromList([src.rgba]),mask==null?null:TransferableTypedData.fromList([mask]));
  return Isolate.run((){
    final lib=openNativeLibrary();
    final f=lib.lookupFunction<Pointer<Utf8> Function(Pointer<Utf8>,Uint32,Uint32,Pointer<Uint8>,Pointer<Uint8>,Pointer<Uint8>,Uint32),Pointer<Utf8> Function(Pointer<Utf8>,int,int,Pointer<Uint8>,Pointer<Uint8>,Pointer<Uint8>,int)>('avs_next_photocraft_advanced935');
    final free=lib.lookupFunction<Void Function(Pointer<Utf8>),void Function(Pointer<Utf8>)>('avs_next_free');
    final gray=body.contains('"op":"subject"');
    final n=w*h,len=gray?n:n*4;
    final source=calloc<Uint8>(n*4),out=calloc<Uint8>(len),m=coverage==null?nullptr:calloc<Uint8>(n);
    final q=body.toNativeUtf8();
    Pointer<Utf8> a=nullptr;
    try {
      source.asTypedList(n*4).setAll(0,bytes.materialize().asUint8List());
      if(coverage!=null){final mBytes=coverage.materialize().asUint8List();if(mBytes.length!=n)throw StateError('選択マスクの寸法が一致しません');m.asTypedList(n).setAll(0,mBytes);}
      a=f(q,w,h,source,m,out,len);
      if(a==nullptr)throw StateError('PhotoCraftが応答しませんでした');
      final status=jsonDecode(a.toDartString()) as Map;
      if(status['ok']!=true)throw StateError(status['error'] as String);
      final result=Uint8List.fromList(out.asTypedList(len));
      return (changed:status['changed']==true,data:png&&!gray?photoPng935(w,h,result):result);
    }finally{if(a!=nullptr)free(a);malloc.free(q);calloc.free(source);calloc.free(out);if(m!=nullptr)calloc.free(m);}
  });
}
/// Only the marching-ants display is reduced; editing uses the original per-pixel coverage.
class PhotoMask935{
  PhotoMask935(this.w,this.h,this.coverage);
  final int w,h;
  final Uint8List coverage;
  Path? _outline;
  Path path(Rect bounds){
    final shape=_outline??=_makeOutline();
    return shape.transform(Float64List.fromList([bounds.width,0,0,0,0,bounds.height,0,0,0,0,1,0,bounds.left,bounds.top,0,1]));
  }
  Path _makeOutline(){
    final dw=w.clamp(1,320),dh=h.clamp(1,320);
    final stride=dw+1;
    final small=Uint8List(dw*dh);
    for(var y=0;y<dh;y++){for(var x=0;x<dw;x++){
      small[y*dw+x]=coverage[((y+.5)*h/dh).floor()*w+((x+.5)*w/dw).floor()];
    }}
    bool on(int x,int y)=>x>=0&&x<dw&&y>=0&&y<dh&&small[y*dw+x]>=128;
    final edges=<int,List<int>>{};
    void edge(int a,int b)=>edges.putIfAbsent(a,()=>[]).add(b);
    for(var y=0;y<dh;y++){for(var x=0;x<dw;x++){
      if(!on(x,y))continue;
      final a=y*stride+x,b=a+1,c=b+stride,d=a+stride;
      if(!on(x,y-1))edge(a,b);if(!on(x+1,y))edge(b,c);if(!on(x,y+1))edge(c,d);if(!on(x-1,y))edge(d,a);
    }}
    final p=Path()..fillType=PathFillType.evenOdd;
    while(edges.isNotEmpty){
      final start=edges.keys.first;
      var cur=start;p.moveTo((cur%stride)/dw,(cur~/stride)/dh);
      do{final e=edges[cur];if(e==null)break;final next=e.removeLast();if(e.isEmpty)edges.remove(cur);cur=next;p.lineTo((cur%stride)/dw,(cur~/stride)/dh);}while(cur!=start);
      p.close();
    }
    return p;
  }
}

Future<Uint8List?> photoAdvancedDialog935(BuildContext context,String path,String operation,{Uint8List? coverage}) async {
  final source=await readPhoto935(path);
  if(!context.mounted)return null;
  return showDialog<Uint8List>(context:context,builder:(_)=>_PhotoAdvanced935(source,operation,coverage));
}
class _PhotoAdvanced935 extends StatefulWidget{
  const _PhotoAdvanced935(this.source,this.op,this.coverage);
  final PhotoSource935 source;final String op;final Uint8List? coverage;
  @override State<_PhotoAdvanced935> createState()=>_PhotoAdvanced935State();
}
class _PhotoAdvanced935State extends State<_PhotoAdvanced935>{
  static const filters={'gaussianBlur':'ぼかし（ガウス）','boxBlur':'ボックスぼかし','motionBlur':'ぼかし（移動）','median':'中央値','minimum':'最小値','maximum':'最大値','unsharpMask':'アンシャープマスク','addNoise':'ノイズを加える','highPass':'ハイパス','mosaic':'モザイク','average':'平均','findEdges':'輪郭検出','desaturate':'彩度を下げる'};
  static List<Offset> grid()=>[for(var y=0;y<4;y++)for(var x=0;x<4;x++)Offset(x/3,y/3)];
  var controls=grid();
  final pinSource=<Offset>[],pinDest=<Offset>[];
  int? drag; bool busy=false;
  String filter='gaussianBlur',error='';
  double radius=3;
  Uint8List? current;
  late final original=_encodeInitial(widget.source);
  void modify(void Function() f)=>setState((){f();current=null;error='';});
  Future<void> render() async{
    setState((){busy=true;error='';});
    List<double> pair(Offset v)=>[v.dx,v.dy];
    try{
      final result=await processPhoto935(widget.source,{'op':widget.op,if(widget.op=='mesh')'points':controls.map(pair).toList(),if(widget.op=='puppet')'pins':[for(var i=0;i<pinSource.length;i++){'src':pair(pinSource[i]),'dst':pair(pinDest[i])}],if(widget.op=='filter')...{'filter':filter,'radius':radius,'angle':45,'amount':100,'threshold':0}},mask:widget.coverage,png:true);
      if(mounted)setState((){current=result.changed?result.data:null;error=result.changed?'':'変更される画素はありません。';});
    }catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context){
    final op=widget.op;final isFilter=op=='filter';
    final w=widget.source.w,h=widget.source.h;
    return AlertDialog(title:Text(switch(op){'mesh'=>avsMessage822(context,'gui.48d3315671541bda'),'puppet'=>avsMessage822(context,'gui.bc54c0cf15930cef'),_=>avsMessage822(context,'gui.d53648017e0a8c8f')}),
      content:SizedBox(width:560,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        if(isFilter) ...[
          DropdownButton<String>(value:filter,items:[for(final v in filters.entries)DropdownMenuItem(value:v.key,child:Text(v.value))],onChanged:busy?null:(v)=>modify(()=>filter=v!)),
          if(!['findEdges','desaturate','average','addNoise'].contains(filter))
            Slider(value:radius,min:1,max:40,divisions:39,label:radius.round().toString(),onChanged:busy?null:(v)=>modify(()=>radius=v)),
          if(filter=='addNoise')  Text(avsMessage822(context,'gui.cca47a7979c40187')),
        ]else Text(op=='mesh'?avsMessage822(context,'gui.9aa1e9b61233b0b3'):avsMessage822(context,'gui.060adeec26b89589')),
        const SizedBox(height:8),
        ConstrainedBox(constraints:const BoxConstraints(maxHeight:290,maxWidth:520),child:AspectRatio(aspectRatio:w/h,child:LayoutBuilder(builder:(ctx,c){
          final size=Size(c.maxWidth,c.maxHeight);
          Offset norm(Offset p)=>Offset((p.dx/size.width).clamp(0,1),(p.dy/size.height).clamp(0,1));
          final points=op=='mesh'?controls:pinDest;
          int? nearest(Offset p){int? hit;double max=22;for(var i=0;i<points.length;i++){final q=points[i];final d=(Offset(q.dx*size.width,q.dy*size.height)-p).distance;if(d<=max){max=d;hit=i;}}return hit;}
          return GestureDetector(behavior:HitTestBehavior.opaque,
            onTapUp:!busy&&op=='puppet'?(e){if(pinSource.length<12&&nearest(e.localPosition)==null){final p=norm(e.localPosition);modify((){pinSource.add(p);pinDest.add(p);});}}:null,
            onPanStart:!busy&&!isFilter?(e)=>drag=nearest(e.localPosition):null,
            onPanUpdate:!busy&&!isFilter?(e){if(drag case final i?)modify(()=>points[i]=norm(e.localPosition));}:null,
            onPanEnd:!isFilter?(_)=>drag=null:null,
            child:Stack(fit:StackFit.expand,children:[
              const ColoredBox(color:Color(0xff404047)),
              FutureBuilder<Uint8List>(future:original,builder:(ctx,s)=>current!=null||s.hasData?Image.memory(current??s.data!,fit:BoxFit.fill,gaplessPlayback:true):const Center(child:CircularProgressIndicator())),
              if(!isFilter)CustomPaint(painter:_MeshGuide935(List.of(points),op=='mesh')),
            ]));
        }))),
        if(!isFilter)Text(avsMessage822(context,'gui.d0e878735114d49e'),style:Theme.of(context).textTheme.bodySmall),
        if(error.isNotEmpty)Text(error,style:TextStyle(color:Theme.of(context).colorScheme.error)),
      ]))),
      actions:[if(!isFilter)TextButton(onPressed:busy?null:()=>modify((){controls=grid();pinSource.clear();pinDest.clear();}),child: Text(avsMessage822(context,'gui.c6fcc13426833034'))),
        TextButton(onPressed:busy?null:()=>Navigator.pop(context),child: Text(avsMessage822(context,'gui.3672b0b92134a106'))),
        OutlinedButton(onPressed:busy||op=='puppet'&&pinDest.length<2?null:render,child:Text(busy?avsMessage822(context,'gui.af2adab5ae1645ca'):avsMessage822(context,'gui.17ad9a8e497528aa'))),
        FilledButton(onPressed:busy||current==null?null:()=>Navigator.pop(context,current),child: Text(avsMessage822(context,'gui.26f3161d96c7ddfc')))]);
  }
}
Future<Uint8List> _encodeInitial(PhotoSource935 source)=>Isolate.run(()=>_initialPng(source));
Uint8List _initialPng(PhotoSource935 source)=>photoPng935(source.w,source.h,source.rgba);
class _MeshGuide935 extends CustomPainter{
  _MeshGuide935(this.points,this.grid);
  final List<Offset> points;final bool grid;
  @override void paint(Canvas c,Size s){
    final p=Paint()..color=Colors.lightBlueAccent..strokeWidth=1.5, b=Paint()..color=Colors.black87;
    final pos=[for(final v in points)Offset(v.dx*s.width,v.dy*s.height)];
    if(grid){for(var i=0;i<16;i++){if(i%4!=3)c.drawLine(pos[i],pos[i+1],p);if(i<12)c.drawLine(pos[i],pos[i+4],p);}}
    for(final q in pos){c.drawCircle(q,6,b);c.drawCircle(q,4,p);}
  }
  @override bool shouldRepaint(_MeshGuide935 old)=>true;
}

/// Minimal lossless PNG transport for straight RGBA, avoiding display premultiplication.
Uint8List photoPng935(int w,int h,Uint8List data){
  final b=BytesBuilder(copy:false)..add(const [137,80,78,71,13,10,26,10]);
  final table=List.generate(256,(v){for(var i=0;i<8;i++){v=(v>>>1)^(v&1==0?0:0xedb88320);}return v;});
  Uint8List u32(int n)=>(ByteData(4)..setUint32(0,n)).buffer.asUint8List();
  void chunk(String name,List<int> bytes){
    final id=ascii.encode(name);
    var crc=0xffffffff;
    for(final buf in [id,bytes]){for(final x in buf){crc=table[(crc^x)&255]^(crc>>>8);}}
    b..add(u32(bytes.length))..add(id)..add(bytes)..add(u32(crc^0xffffffff));
  }
  chunk('IHDR',[...u32(w),...u32(h),8,6,0,0,0]);
  final rows=Uint8List(h*(w*4+1));
  for(var y=0;y<h;y++){rows.setRange(y*(w*4+1)+1,(y+1)*(w*4+1),data,y*w*4);}
  chunk('IDAT',ZLibEncoder(level:3).convert(rows));chunk('IEND',const []);
  return b.takeBytes();
}
