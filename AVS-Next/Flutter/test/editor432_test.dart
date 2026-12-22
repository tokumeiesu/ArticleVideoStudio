import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/workspace_shortcuts.dart';
import 'package:avs_next/timeline_media430.dart';
import 'package:avs_next/speech_production.dart';
import 'package:avs_next/dock_registry.dart';
import 'package:avs_next/dock_identity.dart';
void main(){
 test('wave resolution and removed dock catalog',(){expect(stripBins(500),512);expect(stripBins(3000),3072);expect(stripBins(10000),4096);expect(sharedDockNames.any(retiredDocks.contains),false);});
 test('utterance edit and reorder preserve audio settings',(){final p=SpeechProduction();p.addTurn(0);p.addTurn(0);final id=p.turns.first.id;p.setTurnAudio(id,1.5,.4);p.editTurn(0,'日本語');p.reorderTurn(id,1);expect(p.turns.last.id,id);expect(p.turns.last.speed,1.5);expect(p.turns.last.volume,.4);expect(p.turns.last.text,'日本語');p.dispose();});
 testWidgets('editable focus protects composing text', (tester)async{final c=TextEditingController();await tester.pumpWidget(MaterialApp(home:Scaffold(body:TextField(controller:c))));await tester.tap(find.byType(TextField));await tester.pump();expect(shortcutInputFocused(),true);tester.testTextInput.updateEditingValue(const TextEditingValue(text:'にほん',selection:TextSelection.collapsed(offset:3),composing:TextRange(start:0,end:3)));await tester.pump();expect(c.text,'にほん');expect(c.value.composing,const TextRange(start:0,end:3));await tester.pumpWidget(const SizedBox());c.dispose();});
}
