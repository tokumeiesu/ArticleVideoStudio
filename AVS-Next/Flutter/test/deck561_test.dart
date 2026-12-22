import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/deck_render560.dart';
import 'package:avs_next/deck_ai561.dart';
import 'package:avs_next/deck_dock560.dart';
import 'package:avs_next/vector_editor.dart';
void main(){
 test('native vector metadata and fit',(){final r={'kind':'shape','shape':'ellipse','fill':0xff3278cf,'x':320.0,'y':180.0,'w':640.0,'h':360.0};final doc=VectorDocument.parse(nativeDeckVector561(r));expect(doc.shapes.single.kind,'ellipse');expect(doc.shapes.single.rgba,[50,120,207,255]);expect(deckTransform560(r,960,540)['scale_x'],.5);expect(()=>nativeDeckVector561({...r,'shape':'unknown'}),throwsFormatException);});
 test('paragraph and font styles share raster and inline style',(){final r={'kind':'text','text':'Hello','fontSize':48,'italic':true,'underline':true,'bold':true,'align':'center'};final style=deckTextStyle561(r);expect(style.fontWeight,FontWeight.bold);expect(style.fontStyle,FontStyle.italic);expect(style.decoration,TextDecoration.underline);expect(deckTextAlign561(r),TextAlign.center);});
 test('chat accepts JSON objects only',(){expect(parseDeckPlan561('{"action":"unsupported"}')['action'],'unsupported');expect(()=>parseDeckPlan561('not json'),throwsFormatException);expect(()=>parseDeckPlan561('[]'),throwsFormatException);});
 testWidgets('inline typing sends edits without Apply', (tester) async {final changes=<String>[];var closed=false;await tester.pumpWidget(MaterialApp(home:Scaffold(body:Center(child:SizedBox(width:640,height:360,child:DeckInlineText561(visual:{'transform':{'x':0.0,'y':0.0,'scale':1.0,'scale_x':.5,'scale_y':.5,'rotation':0.0,'opacity':1.0}},recipe:{'kind':'text','w':640,'h':360,'text':'before','fontSize':32},pending:false,onChanged:changes.add,onClose:(){closed=true;}))))));await tester.pump();await tester.enterText(find.byType(TextField),'after');expect(changes.last,'after');await tester.tap(find.byTooltip('直接編集を終了（自動反映）'));expect(closed,true);});
}
