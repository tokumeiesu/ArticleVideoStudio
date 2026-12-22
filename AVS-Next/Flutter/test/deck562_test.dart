import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xml/xml.dart';
import 'package:avs_next/deck_rich562.dart';
import 'package:avs_next/deck_render560.dart';
import 'package:avs_next/deck_import560.dart';
import 'package:avs_next/vector_editor.dart';
void main(){
 test('range formatting and UTF16 replacement preserve unaffected spans',(){
  final r=deckFormatRange562({'text':'A😀BC','fontSize':30},1,3,{'bold':true});expect(deckStyleAt562(r,1)['bold'],true);expect(deckStyleAt562(r,3),isEmpty);
  final edited=deckReplaceText562(r,'ZA😀BC');expect(deckStyleAt562(edited,2)['bold'],true);expect(deckStyleAt562(edited,4),isEmpty);expect(deckRichSpan562(edited,deckTextStyle561).toPlainText(),'ZA😀BC');
  final whole=deckWholeFormat562(edited,{'bold':false});expect(deckRuns562(whole),isEmpty);
 });
 test('PPTX run colors and paragraph boundaries survive extraction',(){final doc=XmlDocument.parse('<txBody><p><r><rPr b="1" sz="2400"><solidFill><srgbClr val="FF0000"/></solidFill></rPr><t>A😀</t></r><r><rPr i="1"/><t>B</t></r></p><p><r><t>C</t></r></p></txBody>');final r=deckReadRich562(doc.rootElement,1/9525);expect(r['text'],'A😀B\nC');expect(deckStyleAt562(r,1)['bold'],true);expect(deckStyleAt562(r,1)['textColor'],0xffff0000);expect(deckStyleAt562(r,3)['italic'],true);});
 test('new polygons roundtrip through ordinary AVSV and SVG',(){for(final k in deckShapeKinds562.skip(3).take(6)){final d=VectorDocument.parse(nativeDeckVector561({'kind':'shape','shape':k,'fill':0xff112233}));expect(d.shapes.single.kind,k);expect(d.toSvg(),contains('<polygon'));expect(d.hit(const Offset(.5,.5)),0);}});
}
