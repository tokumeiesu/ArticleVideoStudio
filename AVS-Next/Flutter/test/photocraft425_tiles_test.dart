import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/photocraft_filters.dart';
import 'package:avs_next/photocraft_styles.dart';
import 'package:avs_next/photocraft_tiles425.dart';

void main(){
  test('halo tiles reproduce untiled convolution, styles and bevel across seams',(){
    const w=87,h=71;
    final raw=Uint8List(w*h*4),mask=Uint8List(w*h);
    for(var y=0;y<h;y++){for(var x=0;x<w;x++){
      final p=y*w+x,i=p*4;
      raw[i]=(x*7+y*3)%256;raw[i+1]=(x*5+y*11)%256;raw[i+2]=(x+y*13)%256;
      raw[i+3]=(x>10&&x<76&&y>6&&y<62)?((x+y)%7==0?128:255):0;
      mask[p]=(x*13+y*7)%256;
    }}
    final original=Uint8List.fromList(raw);
    void compare(PhotoTileRenderer425 render,int halo){
      final expected=render(raw,w,h,mask);
      final tiled=photoTiledPixels425(raw,w,h,mask,halo:halo,tileSide:19,render:render);
      expect(tiled.length,raw.length);
      for(var i=0;i<tiled.length;i++){expect((tiled[i]-expected[i]).abs(),lessThanOrEqualTo(1),reason:'seam byte $i');}
    }
    for(final mode in ['blur','sharpen']){
      compare((p,a,b,m)=>photoFilterPixels(p,a,b,m,mode:mode,radius:2.5,amount:80,threshold:0,strength:.7,mono:false,gaussian:false),8);
    }
    for(final mode in ['stroke','innerGlow','outerGlow','innerShadow','dropShadow','colorOverlay']){
      compare((p,a,b,m)=>photoStylePixels(p,a,b,m,mode:mode,color:0x336699,size:7,distance:5.5,angle:38,position:'center',strength:.8),17);
    }
    for(final style in ['inner','outer','emboss','pillow']){for(final technique in ['smooth','chiselHard','chiselSoft']){
      compare((p,a,b,m)=>photoInnerBevelPixels(p,a,b,m,size:7,angle:120,strength:.8,settings:PhotoBevelSettings(style:style,technique:technique,soften:3)),28);
    }}
    expect(raw,original);
  });
  test('actual style worker accepts more than 8388608 pixels at original resolution',(){
    const w=4097,h=2048;
    final raw=Uint8List(w*h*4),mask=Uint8List(w*h);
    for(final p in [0,1023,1024,2047*w+4096]){raw[p*4+3]=255;mask[p]=255;}
    final out=photoStylePixels(raw,w,h,mask,mode:'colorOverlay',color:0xff4020,size:0,distance:0,angle:0,position:'inside',strength:1);
    expect(out.length,w*h*4);
    for(final p in [0,1023,1024,2047*w+4096]){expect(out.sublist(p*4,p*4+4),[255,64,32,255]);}
    expect(raw[0],0);expect(out.sublist(4,8),[0,0,0,0]);
  },timeout:const Timeout(Duration(minutes:3)));
}
