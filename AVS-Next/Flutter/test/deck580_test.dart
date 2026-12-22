import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/deck_export565.dart';
import 'package:avs_next/deck_import560.dart';
import 'package:xml/xml.dart';
void main(){
 test('native horizontal connector retains source ids and zero-height geometry',(){
  final b=DeckBox565({'x':0.0,'y':0.0,'scale_x':.5,'scale_y':.1,'rotation':0.0},960,540);
  final xml=XmlDocument.parse('<root xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main" xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main">${deckConnectorXml580(9,'Line',b,0xff123456,.06,false,sites:(2,3,3,1))}</root>');
  final shape=deckDesc(xml,'cxnSp').single,warnings=<String>[];expect(deckAttr(deckDesc(shape,'ext').single,'cy'),'0');
  final e=deckReadConnector580(shape,1/9525,0,0,null,warnings)!;expect(e['w'],closeTo(640,1e-5));expect(e['rotation'],closeTo(0,1e-5));expect(e['pptLink580'],{'from':2,'to':3});expect(e['fill'],0xff123456);expect(warnings,isEmpty);
 });
 test('reversed diagonal arrow preserves orientation',(){
  final b=DeckBox565({'x':0.0,'y':0.0,'scale_x':.5,'scale_y':.1,'rotation':225.0},960,540);
  final xml=XmlDocument.parse('<root xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main" xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main">${deckConnectorXml580(2,'Arrow',b,0xff123456,.1,true)}</root>');
  final e=deckReadConnector580(deckDesc(xml,'cxnSp').single,1/9525,0,0,null,[])!;expect(e['shape'],'arrow_connector');expect(e['rotation'],closeTo(225,1e-4));expect(e['w'],closeTo(640,.001));
 });
}
