import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_skeleton636.dart';
import 'package:avs_next/puppet_path614.dart';
Uint8List alpha(int w,int h,bool Function(int,int) occupied){final b=Uint8List(w*h*4);for(var y=0;y<h;y++){for(var x=0;x<w;x++){if(occupied(x,y))b[(y*w+x)*4+3]=255;}}return b;}
PuppetDocument fixture()=>PuppetDocument.empty('skeleton').appendImage(0,'Part',Uint8List.fromList([137,80,78,71,13,10,26,10]),16,64);
void main(){
 test('single strip produces ordered normalized centerline',(){final uv=PuppetSkeleton636.extract(alpha(16,64,(x,y)=>x>=5&&x<11),16,64,5);expect(uv.length,inInclusiveRange(4,10));expect(uv.first,closeTo(.5,.15));expect(uv.last-uv[1],greaterThan(.7));});
 test('separate, branch, loop and empty rejected',(){for(final b in [alpha(32,32,(x,y)=>false),alpha(32,32,(x,y)=>x==2||x==20),alpha(32,32,(x,y)=>x==16||y==16),alpha(32,32,(x,y)=>x==0||y==0||x==31||y==31)]){expect(()=>PuppetSkeleton636.extract(b,32,32,5),throwsFormatException);}});
 test('path wrap keeps texture and original Part',(){final a=fixture(),uv=PuppetSkeleton636.extract(alpha(16,64,(x,y)=>x>=5&&x<11),16,64,5),b=PuppetDocument.parse(PuppetSkeleton636.create(a,1,uv).encode());expect(PuppetPath614.read(b.parts[1]).spline,true);expect(b.parts[2].raw['uuid'],a.parts[1].raw['uuid']);expect(b.parts[2].worldVertices,a.parts[1].worldVertices);expect(b.tail,a.tail);});
 test('optional optimum and wrapping preserve original texture',(){final a=fixture();final (uv,mesh)=PuppetSkeleton636.plan(alpha(16,64,(x,y)=>x>=5&&x<11),16,64,5,true,10000);final b=PuppetSkeleton636.create(a,1,uv,mesh:mesh);expect(b.parts[2].indices.length,greaterThan(6));expect(b.tail,a.tail);expect(b.parts[2].raw['uuid'],a.parts[1].raw['uuid']);});
}
