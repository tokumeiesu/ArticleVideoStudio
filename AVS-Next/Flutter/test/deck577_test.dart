import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/deck_diagram564.dart';
import 'package:avs_next/deck_export565.dart';
import 'package:avs_next/deck_import560.dart';
import 'package:xml/xml.dart';
void main(){
 test('scatter data and editable chart roundtrip',(){final r=<String,dynamic>{'kind':'chart','chartType564':'scatter','values':[3,-4,0],'scatterX577':[-10,0,100],'series574':[{'name':'B','values':[7,6,0]}]};final xml=XmlDocument.parse(deckChartXml574(r));expect(deckDesc(xml,'scatterChart').length,1);expect(deckDesc(xml,'valAx').length,2);final out=<String,dynamic>{},warnings=<String>[];expect(deckReadScatter577(xml,out,warnings,'test'),true);expect(warnings,isEmpty);expect(deckScatterX577(out),[-10,0,100]);expect(deckSeries574(out)[1].values,[7,6,0]);final book=DeckZip560(deckChartWorkbook574(r));final sheet=book.xml('xl/worksheets/sheet1.xml');expect(deckDesc(sheet,'c').where((e)=>deckAttr(e,'r')=='A2').single.innerText,'-10.0');});
 test('scatter defaults and invalid X',(){expect(deckScatterX577({'values':[1,2]}),[1,2]);expect(()=>deckScatterX577({'values':[1,2],'scatterX577':[5]}),throwsFormatException);final r=deckScatterRange577([4,4]);expect(r.$1,lessThan(4));expect(r.$2,greaterThan(4));});
}
