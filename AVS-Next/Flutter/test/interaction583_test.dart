import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/midi_docks.dart';
import 'package:avs_next/preview_geometry.dart';
import 'package:avs_next/deck_labels583.dart';
import 'package:avs_next/deck_dock560.dart';
import 'package:avs_next/raster_preview.dart';
void main(){
 test('quarter, eighth, sixteenth, thirty-second grid',(){for(final d in [4,8,16,32]){expect(midiGrid583(480,d),1920~/d);expect(midiSnap(1920~/d+1,480,division:d),1920~/d);}});
 test('marquee selects visible transformed objects only',(){Map<String,dynamic> v(String id,double x,double opacity)=>{'id':id,'path':id,'transform':{'x':x,'y':0.0,'scale':.2,'rotation':0.0,'opacity':opacity}};final visuals=[v('a',-.25,1),v('b',.25,1),v('hidden',-.25,0)];final sizes={for(final x in visuals)x['path'] as String:const Size(160,90)};expect(previewRange583(visuals,sizes,const Size(160,90),const Rect.fromLTWH(15,20,50,50)),['a']);expect(previewRange583(visuals,sizes,const Size(160,90),const Rect.fromLTWH(0,0,160,90)),['a','b']);});
 test('localized labels retain stable keys',(){expect(deckLabel583('Home'),'ホーム');expect(deckLabel583('DeckCraft'),'標準');expect(deckLabel583('scatter'),'散布図');});
 testWidgets('typing retains shared inline transform frame during pending save',(tester)async{final changes=<String>[];Widget view(bool pending)=>MaterialApp(home:Scaffold(body:Center(child:SizedBox(width:640,height:360,child:DeckInlineText561(key:const ValueKey('text'),visual:{'transform':{'x':0.0,'y':0.0,'scale':1.0,'scale_x':.5,'scale_y':.5,'rotation':0.0,'opacity':1.0}},recipe:{'kind':'text','w':640,'h':360,'text':'before','fontSize':32},pending:pending,onChanged:changes.add,onClose:(){})))));await tester.pumpWidget(view(false));await tester.enterText(find.byType(TextField),'こんにちは');expect(changes.last,'こんにちは');await tester.pumpWidget(view(true));expect(find.byType(InlineTransformFrame583),findsOneWidget);expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,'こんにちは');});
}
