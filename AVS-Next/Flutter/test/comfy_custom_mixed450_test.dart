import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/workflow_canvas435.dart';
void main(){
 test('imported custom ports are inferred and marked unverified',(){
  final g=parseGraph435('{"a":{"class_type":"EmptyImage","inputs":{}},"x":{"class_type":"CustomFilter","inputs":{"image":["a",0],"strength":0.5,"optional":null}},"r":{"class_type":"ImageScale","inputs":{"image":["x",2],"width":128}},"s":{"class_type":"SaveImage","inputs":{"images":["r",0]}}}');
  checkGraph435(g);
  expect(graphOutputs450(g,'x'),List.filled(3,unknownPort450));
  expect(graphInputType450(g['x'],'image'),unknownPort450);
  expect(graphInputType450(g['x'],'optional'),unknownPort450);
  expect(graphInputType450(g['x'],'strength'),isNull);
  expect(socketOptions435(g,'r','image'),contains(('x',2)));
  expect(socketOptions435(g,'x','image'),contains(('a',0)));
  expect(socketOptions435(g,'r','image'),isNot(contains(('s',0))));
  g['x']['inputs']['image']=['r',0];expect(()=>checkGraph435(g),throwsFormatException);
 });
 test('known incompatible sockets still reject',(){
  final g=parseGraph435('{"a":{"class_type":"CheckpointLoaderSimple","inputs":{}},"x":{"class_type":"CustomFilter","inputs":{}},"r":{"class_type":"ImageScale","inputs":{"image":null}}}');
  expect(socketOptions435(g,'r','image'),[('x',0)]);
  g['r']['inputs']['image']=['a',0];expect(()=>checkGraph435(g),throwsFormatException);
 });
}
