import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/deck_diagram564.dart';
import 'package:avs_next/deck_render560.dart';
import 'package:avs_next/deck_shapes564.dart';
import 'package:avs_next/vector_editor.dart';
void main(){
 test('every gallery entry is an ordinary AVSV with SVG output',(){final all=deckShapeGroups564.values.expand((v)=>v).toList();expect(all.toSet().length,108);expect(all.toSet(),deckShapeKinds562.toSet());for(final k in all){final d=VectorDocument.parse(nativeDeckVector561({'kind':'shape','shape':k}));expect(d.shapes.single.kind,k);expect(d.toSvg(),contains('<svg'));expect(VectorDocument.parse(d.toJson()).shapes.single.kind,k);}});
 test('adjustable connector keeps shape width through AVSV and hit tests',(){final d=VectorDocument.parse(nativeDeckVector561({'kind':'shape','shape':'line_connector','adjust564':.3}));expect(d.shapes.single.adjust,.3);expect(d.hit(const Offset(.5,.6)),0);expect(d.hit(const Offset(.5,.8)),isNull);expect(d.toSvg(),contains('<polygon'));expect(()=>VectorDocument.parse(nativeDeckVector561({'kind':'shape','shape':'line_connector','adjust564':2})),throwsFormatException);});
 test('table growth preserves old cells and does not mutate source',(){final r={'rows':[['A','B'],['C']]};expect(deckResizeTable564(r,3,3),[['A','B',''],['C','',''],['','','']]);expect(r['rows'],[['A','B'],['C']]);expect(()=>deckResizeTable564(r,65,1),throwsFormatException);});
 test('all diagram layouts stay in bounds',(){for(final type in deckDiagramTypes564){for(var n=1;n<=12;n++){final a=deckDiagramRects564(const Size(480,240),n,type);expect(a.length,n);for(final r in a){expect(r.left,greaterThanOrEqualTo(0));expect(r.top,greaterThanOrEqualTo(0));expect(r.right,lessThanOrEqualTo(480));expect(r.bottom,lessThanOrEqualTo(240));}}}});
 testWidgets('chart and SmartArt backing is generated as PNG, invalid pie rejected',(tester)async{await tester.runAsync(()async{for(final type in deckChartTypes564){final png=await renderDeckObject560({'kind':'chart','w':480,'h':240,'values':[1,2,3],'chartType564':type});expect(png.take(8).toList(),[137,80,78,71,13,10,26,10]);}for(final type in deckDiagramTypes564){final png=await renderDeckObject560({'kind':'smartart','w':480,'h':240,'nodes564':['A','B','C'],'diagramType564':type});expect(png.length,greaterThan(100));}await expectLater(renderDeckObject560({'kind':'chart','w':480,'h':240,'values':[-1,2],'chartType564':'pie'}),throwsFormatException);});});
}
