import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/deck_diagram564.dart';
import 'package:avs_next/deck_export565.dart';
import 'package:avs_next/deck_import560.dart';
import 'package:xml/xml.dart';
void main(){
 test('shared axis combo chart keeps three series and workbook values',(){
  final r=<String,dynamic>{'kind':'chart','chartType564':'combo','values':[3,-4,0],'labels564':['A','B','C'],'seriesName574':'Bar','series574':[{'name':'Line 1','values':[7,6,0]},{'name':'Line 2','values':[2,3,-5]}]};
  final xml=XmlDocument.parse(deckChartXml574(r));expect(deckIsCombo579(xml),true);
  expect(deckChildren(deckDesc(xml,'barChart').single,'ser').length,1);expect(deckChildren(deckDesc(xml,'lineChart').single,'ser').length,2);
  final out=<String,dynamic>{'kind':'chart','chartType564':'combo','values':[3,-4,0]},warnings=<String>[];deckReadSeries574(xml,out,['A','B','C'],warnings,'test');expect(warnings,isEmpty);expect(deckSeries574(out)[2].values,[2,3,-5]);
  final book=DeckZip560(deckChartWorkbook574(r));expect(deckDesc(book.xml('xl/worksheets/sheet1.xml'),'c').where((e)=>deckAttr(e,'r')=='D4').single.innerText,'-5.0');
 });
 test('normalized regression and linear trend OOXML',(){
  final fit=deckLinearTrend579([0,.5,1],[.2,.5,.8])!;expect(fit.$1,closeTo(.2,1e-12));expect(fit.$2,closeTo(.8,1e-12));expect(deckLinearTrend579([.5,.5],[0,1]),isNull);
  final r=<String,dynamic>{'kind':'chart','chartType564':'scatter','values':[3,5,7],'scatterX577':[1,2,3],'trendLinear579':true};final xml=XmlDocument.parse(deckChartXml574(r));expect(deckDesc(xml,'trendlineType').length,1);final out=<String,dynamic>{},warnings=<String>[];expect(deckReadScatter577(xml,out,warnings,'test'),true);expect(out['trendLinear579'],true);expect(warnings,isEmpty);
  expect(deckDesc(XmlDocument.parse(deckChartXml574({...r,'scatterX577':[1,1,1]})),'trendline').isEmpty,true);
 });
}
