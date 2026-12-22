import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_depth619.dart';
import 'package:avs_next/puppet_depth_view620.dart';

PuppetDocument fixture()=>PuppetDocument.empty('depth').appendImage(0,'Part',Uint8List.fromList([137,80,78,71,13,10,26,10]),64,64);
void main(){
  test('Depth projection recovers signed displacement along Z',(){
    final d=fixture().wrapGrid613(1,2),c=PuppetDepthCage620.read(d.parts[1]);
    for(final a in [-2.0,-.5,.4,1.5])for(final b in [-1.1,.0,.7]){
      final p=PuppetDepthProjection620(a,b,const Size(400,300),c,1.0);
      final xy=c.points[0],delta=p.screen(xy,12)-p.screen(xy,0);
      expect(p.depthDelta(delta),closeTo(12,1e-8));
    }
  });
  test('Grid point order and Path depth preservation',(){
    final a=fixture().wrapGrid613(1,2),c=PuppetDepthCage620.read(a.parts[1]);
    expect(c.points.length,9);expect(c.edges.length,12);
    expect(c.points[1].dy,c.points[0].dy);expect(c.points[3].dx,c.points[0].dx);
    final path=fixture().wrapPath616(1,3),d=PuppetDepth619.write(path,1,[0,2,-1]);
    final p=PuppetDepthCage620.read(d.parts[1]);expect(p.edges,[(0,1),(1,2)]);expect(p.depths,[0,2,-1]);
    final n=PuppetDepth619.write(d,1,PuppetDepthCage620.offset(p.depths,{0,2},4));
    expect(PuppetDepth619.read(PuppetDocument.parse(n.encode()).parts[1]),[4,2,3]);expect(n.tail,d.tail);expect(n.parts[2].worldVertices,d.parts[2].worldVertices);
  });
  test('Invalid delta and selection are rejected',(){
    expect(()=>PuppetDepthCage620.offset([0.0],{1},1),throwsFormatException);
    expect(()=>PuppetDepthCage620.offset([0.0],{0},double.nan),throwsFormatException);
    expect(()=>PuppetDepthCage620.offset([1e9],{0},1),throwsFormatException);
  });
  testWidgets('Depth edit widget shows camera and selection controls', (tester)async{
    final d=fixture().wrapGrid613(1,2),c=PuppetDepthCage620.read(d.parts[1]);
    final commits=<List<double>>[];
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:PuppetDepthView620(cage:c,revision:0,editable:true,onCommit:commits.add,onError:(e)=>throw e))));
    await tester.tap(find.byTooltip('全選択'));await tester.pump();expect(find.textContaining('9 / 9 points'),findsOneWidget);expect(commits,isEmpty);
    await tester.tap(find.byTooltip('選択解除'));await tester.pump();expect(find.textContaining('0 / 9 points'),findsOneWidget);
    expect(tester.takeException(),isNull);
  });
}
