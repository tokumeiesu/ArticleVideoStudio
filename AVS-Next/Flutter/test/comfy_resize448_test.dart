import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/workflow_canvas435.dart';
void main(){
 test('resize nodes have typed IMAGE ports and compatible input names',(){
  expect(workflowTemplates435['ImageScale']!.keys.toSet(),{'image','width','height','crop','upscale_method'});
  expect(workflowTemplates435['ImageScaleBy']!.keys.toSet(),{'image','scale_by','upscale_method'});
  final g=parseGraph435('{"a":{"class_type":"AVSLoadImage","inputs":{}},"b":{"class_type":"ImageScale","inputs":{"image":["a",0],"width":512,"height":0,"crop":"disabled","upscale_method":"nearest-exact"}},"c":{"class_type":"ImageScaleBy","inputs":{"image":["b",0],"scale_by":0.5,"upscale_method":"bilinear"}},"s":{"class_type":"SaveImage","inputs":{"images":["c",0],"filename_prefix":"AVS"}}}');
  checkGraph435(g);expect(socketOptions435(g,'c','image'),contains(('b',0)));
  g['c']['inputs']['image']=['b',1];expect(()=>checkGraph435(g),throwsFormatException);
 });
}
