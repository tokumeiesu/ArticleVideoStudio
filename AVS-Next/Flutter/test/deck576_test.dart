import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/deck_diagram564.dart';
import 'package:avs_next/deck_table_handles576.dart';
import 'package:avs_next/deck_export565.dart';
import 'package:avs_next/deck_import560.dart';
import 'package:xml/xml.dart';
void main(){
 test('adjacent boundary drag preserves other cells and overall size',(){expect(deckDragBoundary576([1,1,2],1,.125),[1.5,.5,2]);final v=deckDragBoundary576([1,1,2],1,1);expect(v[0],closeTo(1.99,1e-9));expect(v[1],closeTo(.01,1e-9));expect(v[2],2);expect(v.reduce((a,b)=>a+b),closeTo(4,1e-9));});
 test('percentage chart keeps signed raw values in Office',(){final r=<String,dynamic>{'kind':'chart','chartType564':'percentBar','values':[3,-4,0],'series574':[{'name':'B','values':[7,6,0]}]};final s=deckSeries574(r);final normalized=deckPercentSeries576(s);expect(normalized[0].values,[.3,-.4,0]);expect(normalized[1].values,[.7,.6,0]);final xml=XmlDocument.parse(deckChartXml574(r));expect(deckAttr(deckDesc(xml,'grouping').first,'val'),'percentStacked');expect(deckAttr(deckDesc(xml,'barDir').first,'val'),'bar');expect(s[0].values,[3,-4,0]);expect(deckAttr(deckDesc(xml,'numFmt').first,'formatCode'),'0%');});
}
