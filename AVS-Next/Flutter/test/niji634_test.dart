import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_contour634.dart';
void main(){
  test('Rectangle and concave contour',(){
    final a=PuppetContour634.geometry(16,List.filled(256,true));expect(a.$2.length,6);expect(a.$1.length,8);expect(a.$3,false);
    final b=PuppetContour634.geometry(8,[for(var y=0;y<8;y++)for(var x=0;x<8;x++)x<3||y<3]);expect(b.$2.length,12);expect(b.$3,false);
  });
  test('Hole and corner contact use conservative fallback',(){
    final a=PuppetContour634.geometry(8,[for(var y=0;y<8;y++)for(var x=0;x<8;x++)!(x>=2&&x<6&&y>=2&&y<6)]);expect(a.$3,true);var area=0.0;
    for(var i=0;i<a.$2.length;i+=3){final p=a.$2[i]*2,q=a.$2[i+1]*2,r=a.$2[i+2]*2,u=a.$1;area-=((u[q]-u[p])*(u[r+1]-u[p+1])-(u[q+1]-u[p+1])*(u[r]-u[p]))/2;}
    expect(area,closeTo(.75,1e-9));expect(PuppetContour634.geometry(2,[true,false,false,true]).$3,true);
  });
  test('Alpha retention and empty rejection',(){
    final rgba=Uint8List(64*64*4);rgba[(32*64+32)*4+3]=1;final a=PuppetContour634.cells(rgba,64,64,64);expect(a.where((v)=>v).length,9);expect(()=>PuppetContour634.geometry(2,List.filled(4,false)),throwsFormatException);
  });
  test('Model payload and UUID preserved',(){
    final a=PuppetDocument.empty('test').appendImage(0,'Part',Uint8List.fromList([137,80,78,71,13,10,26,10]),64,64);final b=PuppetContour634.create(a,1,PuppetContour634.geometry(8,List.filled(64,true)));expect(b.parts[1].raw['uuid'],a.parts[1].raw['uuid']);expect(b.tail,a.tail);expect(PuppetDocument.parse(b.encode()).parts[1].indices.length,6);
  });
}
