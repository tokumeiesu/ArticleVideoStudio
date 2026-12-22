import 'package:avs_next/puppet_frame647.dart';
import 'package:flutter_test/flutter_test.dart';
void main(){
 test('adaptive raster density preserves exact model aspect',(){
  expect(PuppetFrameCache647.rasterSize652(768,432,1),(768,432));
  expect(PuppetFrameCache647.rasterSize652(1920,1080,1),(1920,1080));
  expect(PuppetFrameCache647.rasterSize652(3840,2160,1),(1920,1080));
  expect(PuppetFrameCache647.rasterSize652(80,45,1),(320,180));
 });
 test('all valid layer counts fit the per-request memory budget',(){
  for(var n=1;n<=32;n++){
   final (w,h)=PuppetFrameCache647.rasterSize652(3840,2160,n);
   expect(w*9,h*16);expect(n*w*h*4,lessThanOrEqualTo(48*1024*1024));
  }
  expect(()=>PuppetFrameCache647.rasterSize652(0,1,1),throwsFormatException);
  expect(()=>PuppetFrameCache647.rasterSize652(768,432,33),throwsFormatException);
 });
}
