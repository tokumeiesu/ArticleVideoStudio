import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/play_view_dock.dart';
void main(){
 test('logical canvas fits portrait and landscape without changing aspect',(){
  expect(fitPreviewCanvas(const Size(1600,900)),const Size(1600,900));
  expect(fitPreviewCanvas(const Size(320,1000)),const Size(320,180));
  final wide=fitPreviewCanvas(const Size(1600,450));expect(wide,const Size(800,450));
  expect(fitPreviewCanvas(Size.zero),Size.zero);
 });
 test('zoom preserves the logical position under the pivot',(){
  const viewport=Size(640,360),pivot=Offset(540,120),pan=Offset(30,-20);
  final center=viewport.center(Offset.zero);
  final local=(pivot-center-pan)/1.5;
  final next=zoomPreviewPan(pan,pivot,viewport,1.5,3);
  expect(center+next+local*3,pivot);
 });
}
