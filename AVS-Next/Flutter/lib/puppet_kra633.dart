import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:xml/xml.dart';
import 'deck_import560.dart' show DeckZip560;
import 'puppet_document.dart';

/// Krita v2 RGBA8 tiles. Raw payloads are interleaved BGRA; LZF payloads
/// contain separate B/G/R/A planes. No extraction or external process.
class PuppetKra633 {
  static const maxFile=128*1024*1024;
  static const _tilePixels=4096, _tileBytes=16384;
  static Never _bad(String message)=>throw FormatException('KRA: $message');
  static Uint8List lzf(Uint8List input,int size){
    if(size<0||size>_tileBytes)_bad('LZF output limit');final output=Uint8List(size);var i=0,o=0;
    while(i<input.length){final control=input[i++];
      if(control<32){final n=control+1;if(i+n>input.length||o+n>size)_bad('LZF literal');output.setRange(o,o+n,input,i);i+=n;o+=n;}
      else{var n=control>>5;final high=(control&31)<<8;if(n==7){if(i>=input.length)_bad('LZF length');n+=input[i++];}if(i>=input.length)_bad('LZF offset');final distance=high+input[i++]+1;n+=2;if(distance>o||o+n>size)_bad('LZF range');for(var j=0;j<n;j++){output[o]=output[o-distance];o++;}}
    }
    if(o!=size)_bad('LZF size');return output;
  }
  static ({int x,int y,int w,int h,Uint8List rgba}) decodeLayer(Uint8List data){
    var pos=0;String line(){final start=pos;while(pos<data.length&&data[pos]!=10&&pos-start<128){pos++;}if(pos>=data.length||data[pos]!=10)_bad('tile header');return ascii.decode(data.sublist(start,pos++)).trim();}
    int number(String s){final v=int.tryParse(s);if(v==null)_bad('integer');return v;}
    for(final expected in ['VERSION 2','TILEWIDTH 64','TILEHEIGHT 64','PIXELSIZE 4']){if(line()!=expected)_bad('unsupported tile format');}
    final header=line().split(' ');if(header.length!=2||header[0]!='DATA')_bad('tile count');final count=number(header[1]);if(count<0||count>4096||count>data.length~/10)_bad('tile count limit');
    final tiles=<({int x,int y,Uint8List rgba})>[],seen=<(int,int)>{};int left=1000000000,top=left,right=-left,bottom=-left;
    for(var t=0;t<count;t++){
      final h=line().split(',');if(h.length!=4||h[2]!='LZF')_bad('tile compression');final x=number(h[0]),y=number(h[1]),n=number(h[3]);
      if(x.abs()>1000000||y.abs()>1000000||x%64!=0||y%64!=0||!seen.add((x,y))||n<2||n>_tileBytes+1||pos+n>data.length)_bad('tile bounds');
      final flag=data[pos],payload=Uint8List.sublistView(data,pos+1,pos+n);pos+=n;
      if(flag!=0&&flag!=1||flag==0&&payload.length!=_tileBytes)_bad('tile flag/size');
      final src=flag==1?lzf(payload,_tileBytes):payload,rgba=Uint8List(_tileBytes);
      for(var p=0;p<_tilePixels;p++){
        final a=flag==1?src[3*_tilePixels+p]:src[4*p+3];if(a==0)continue;
        final k=4*p;rgba[k]=flag==1?src[2*_tilePixels+p]:src[k+2];rgba[k+1]=flag==1?src[_tilePixels+p]:src[k+1];rgba[k+2]=flag==1?src[p]:src[k];rgba[k+3]=a;
        final px=x+p%64,py=y+p~/64;left=math.min(left,px);top=math.min(top,py);right=math.max(right,px+1);bottom=math.max(bottom,py+1);
      }
      tiles.add((x:x,y:y,rgba:rgba));
    }
    if(pos!=data.length)_bad('trailing tile bytes');
    if(right<left)return (x:0,y:0,w:1,h:1,rgba:Uint8List(4));
    final w=right-left,h=bottom-top;if(w>4096||h>4096||w*h>16777216)_bad('layer dimensions');final out=Uint8List(w*h*4);
    for(final tile in tiles){for(var y=math.max(top,tile.y);y<math.min(bottom,tile.y+64);y++){
      final x=math.max(left,tile.x),end=math.min(right,tile.x+64);if(end<=x)continue;final dest=((y-top)*w+x-left)*4,src=((y-tile.y)*64+x-tile.x)*4;out.setRange(dest,dest+(end-x)*4,tile.rgba,src);
    }}return (x:left,y:top,w:w,h:h,rgba:out);
  }
  static Uint8List _word(int value)=>(ByteData(4)..setUint32(0,value)).buffer.asUint8List();
  static Uint8List png(Uint8List rgba,int w,int h){
    if(w<1||h<1||w>4096||h>4096||rgba.length!=w*h*4)_bad('PNG dimensions');final out=BytesBuilder(copy:false)..add([137,80,78,71,13,10,26,10]);
    void chunk(String name,List<int> data){final payload=Uint8List(data.length+4)..setRange(0,4,ascii.encode(name))..setRange(4,data.length+4,data);out..add(_word(data.length))..add(payload)..add(_word(DeckZip560.crc(payload)));}
    chunk('IHDR',[..._word(w),..._word(h),8,6,0,0,0]);final rows=Uint8List((w*4+1)*h);for(var y=0;y<h;y++){rows.setRange(y*(w*4+1)+1,(y+1)*(w*4+1),rgba,y*w*4);}chunk('IDAT',zlib.encode(rows));chunk('IEND',[]);return out.takeBytes();
  }
  static Uint8List convert(Uint8List bytes,String name){
    if(bytes.length>maxFile)_bad('128 MiB limit');final zip=DeckZip560(bytes);
    if(utf8.decode(zip.read('mimetype')).trim()!='application/x-krita')_bad('mimetype');
    final xmlEntry=zip.entries['maindoc.xml'];if(xmlEntry==null||xmlEntry.$3>4*1024*1024)_bad('XML size');var xml=utf8.decode(zip.read('maindoc.xml'));
    // Only Krita's fixed external declaration is admitted; never resolve it.
    xml=xml.replaceFirst(RegExp(r'''<!DOCTYPE\s+DOC\s+PUBLIC\s+["']-//KDE//DTD krita 2\.0//EN["']\s+["']http://www\.krita\.org/DTD/krita-2\.0\.dtd["']\s*>'''),'');
    if(RegExp(r'<!DOCTYPE|<!ENTITY',caseSensitive:false).hasMatch(xml))_bad('DTD/entity');
    final doc=XmlDocument.parse(xml);Iterable<XmlElement> children(XmlElement e,String tag)=>e.childElements.where((c)=>c.name.local==tag);
    if(doc.rootElement.name.local!='DOC')_bad('DOC');final image=children(doc.rootElement,'IMAGE').single;
    String attr(XmlElement e,String key,[String fallback=''])=>e.getAttribute(key)??fallback;
    int num(XmlElement e,String key,[int fallback=0]){final v=int.tryParse(attr(e,key,'$fallback'));if(v==null)_bad(key);return v;}
    void color(XmlElement e){if(attr(e,'colorspacename','RGBA')!='RGBA')_bad('RGBA8 only');final profile=attr(e,'profile');if(profile.isNotEmpty&&!{'sRGB-elle-V2-srgbtrc.icc','sRGB built-in','sRGB IEC61966-2.1'}.contains(profile))_bad('ICC profile unsupported: $profile');}
    color(image);final width=num(image,'width'),height=num(image,'height'),prefix=attr(image,'name');
    if(width<1||height<1||width>16384||height>16384||prefix.isEmpty||prefix.contains('/')||prefix.contains('\\')||prefix=='.'||prefix=='..')_bad('image bounds/name');
    final textureList=<Uint8List>[],used=<String>{};var uuid=2,z=0,total=0,decoded=0,nodes=0;
    Map<String,dynamic> transform([double x=0,double y=0])=>{'trans':[x,y,0.0],'rot':[0.0,0.0,0.0],'scale':[1.0,1.0]};
    List<Map<String,dynamic>> walk(XmlElement container,int depth){
      if(depth>32)_bad('group depth');final result=<Map<String,dynamic>>[];
      for(final layer in container.childElements.toList().reversed){
        if(layer.name.local!='layer'||++nodes>512)_bad('unsupported layer tree');color(layer);
        final label=attr(layer,'name','Layer'),type=attr(layer,'nodetype'),opacity=num(layer,'opacity',255),visible=num(layer,'visible',1);
        if(label.length>512||label.contains('\u0000')||opacity<0||opacity>255||!(visible==0||visible==1)||attr(layer,'compositeop','normal')!='normal'||attr(layer,'channelflags').isNotEmpty||attr(layer,'alphaDisabled','0')!='0'||attr(layer,'animated','0')!='0')_bad('unsupported layer settings: $label');
        final node=<String,dynamic>{'uuid':uuid++,'name':label,'enabled':visible==1,'zsort':0.0,'transform':transform(),'lockToRoot':false};
        if(type=='grouplayer'){
          if(opacity!=255||layer.childElements.any((e)=>e.name.local!='layers')||children(layer,'layers').length!=1)_bad('unsupported group: $label');
          node.addAll({'type':'Node','children':walk(children(layer,'layers').single,depth+1)});
        }else if(type=='paintlayer'){
          if(layer.childElements.isNotEmpty)_bad('mask/effect: $label');final file=attr(layer,'filename');if(!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(file)||!used.add(file))_bad('layer filename');
          final path='$prefix/layers/$file';if(zip.entries.keys.any((k)=>k.startsWith('$path.')&&!{'$path.defaultpixel','$path.icc'}.contains(k)))_bad('unsupported layer data: $label');
          if(zip.entries.containsKey('$path.defaultpixel')){final p=zip.read('$path.defaultpixel');if(p.length!=4||p[3]!=0)_bad('nontransparent default pixel');}
          final pixels=decodeLayer(zip.read(path));decoded+=pixels.rgba.length;if(decoded>256*1024*1024)_bad('decoded pixel budget');
          final pngBytes=png(pixels.rgba,pixels.w,pixels.h),index=textureList.length;total+=pngBytes.length;if(total>240*1024*1024)_bad('texture budget');textureList.add(pngBytes);
          final x=pixels.w/2,y=pixels.h/2,ox=num(layer,'x'),oy=num(layer,'y');if(ox.abs()>1000000||oy.abs()>1000000)_bad('layer offset');
          node.addAll({'type':'Part','zsort':(z++).toDouble(),'transform':transform(pixels.x+ox+x-width/2,pixels.y+oy+y-height/2),'mesh':{'verts':[-x,-y,-x,y,x,-y,x,y],'uvs':[0.0,0.0,0.0,1.0,1.0,0.0,1.0,1.0],'indices':[0,1,2,2,1,3],'origin':[0.0,0.0]},'textures':[index,4294967295,4294967295],'blend_mode':'Normal','tint':[1.0,1.0,1.0],'screenTint':[0.0,0.0,0.0],'emissionStrength':1.0,'mask_threshold':0.5,'opacity':opacity/255,'children':[]});
        }else{_bad('unsupported layer type: $type');}result.add(node);
      }return result;
    }
    final root=PuppetDocument.empty(name).root;(root['nodes'] as Map)['children']=walk(children(image,'layers').single,0);
    if(textureList.isEmpty)_bad('no paint layers');final json=utf8.encode(jsonEncode(root));final out=BytesBuilder(copy:false)..add(ascii.encode('TRNSRTS\u0000'))..add(_word(json.length))..add(json)..add(ascii.encode('TEX_SECT'))..add(_word(textureList.length));
    for(final t in textureList){out..add(_word(t.length))..addByte(0)..add(t);}final model=out.takeBytes();PuppetDocument.parse(model);return model;
  }
}
