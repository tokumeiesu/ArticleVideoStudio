import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/deck_diagram564.dart';
import 'package:avs_next/deck_export565.dart';
import 'package:avs_next/deck_import560.dart';
import 'package:avs_next/deck_ai561.dart';
import 'package:xml/xml.dart';
void main(){
 final table={'kind':'table','rows':[['A','hidden'],['C','D']],'merges574':[{'row':0,'col':0,'rows':1,'cols':2}],'cellStyles574':{'0:0':{'bold':true,'align':'center','fill':0xffeeeeee}}};
 final chart={'kind':'chart','values':[1,-2],'labels564':['A & B','<C>'],'chartType564':'column','seriesName574':'One','series574':[{'name':'Two','values':[3,4]}]};
 test('table merge validation and split preserve data',(){expect(deckMergeAt574(deckMerges574(table),0,1)?.col,0);expect(deckTable564({...table,'merges574':[]})[0][1],'hidden');expect(()=>deckMerges574({...table,'merges574':[...(table['merges574'] as List),{'row':0,'col':1,'rows':2,'cols':1}]}),throwsFormatException);expect(()=>deckCellStyles574({...table,'cellStyles574':{'2:0':{'bold':true}}}),throwsFormatException);});
 test('native table export keeps span and style',(){final b=DeckBox565({'scale_x':.5,'scale_y':.5},960,540);final doc=XmlDocument.parse('<root xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main">${deckTableXml574(table,b)}</root>');final cells=deckDesc(doc,'tc').toList();expect(deckAttr(cells[0],'gridSpan'),'2');expect(deckAttr(cells[1],'hMerge'),'1');expect(deckText(cells[1]),'');expect(deckAttr(deckFirst(deckDesc(cells[0],'rPr')),'b'),'1');});
 test('multi series and native workbook package',(){expect(deckSeries574(chart).length,2);expect(()=>deckSeries574({...chart,'chartType564':'pie'}),throwsFormatException);expect(()=>deckSeries574({...chart,'series574':[{'name':'X','values':[1]}]}),throwsFormatException);final doc=XmlDocument.parse(deckChartXml574(chart));expect(deckDesc(doc,'ser').length,2);expect(deckDesc(doc,'f').map((v)=>v.innerText),contains('Sheet1!\$C\$2:\$C\$3'));final book=DeckZip560(deckChartWorkbook574(chart));final sheet=book.xml('xl/worksheets/sheet1.xml');expect(deckDesc(sheet,'t').map((v)=>v.innerText),contains('A & B'));expect(deckDesc(sheet,'v').map((v)=>v.innerText),contains('-2.0'));for(final path in book.entries.keys){XmlDocument.parse(utf8.decode(book.read(path)));}});
 test('AI validates complete graph and hierarchy',(){expect(deckDataPatch572(chart,{'series574':[{'name':'T','values':[7,8]}]})['series574'],isNotNull);expect(()=>deckDataPatch572(chart,{'values':[1]}),throwsFormatException);final tree={'kind':'smartart','nodes564':['A','B','C'],'diagramType564':'hierarchy','parents574':[-1,0,1]};expect(deckParents574(tree),[-1,0,1]);expect(()=>deckParents574({...tree,'parents574':[-1,2,1]}),throwsFormatException);});
}
