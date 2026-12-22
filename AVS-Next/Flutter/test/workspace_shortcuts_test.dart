import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/workspace_shortcuts.dart';
void main(){
  test('legacy workspace shortcuts require exact modifiers',(){
    expect(workspaceShortcut(LogicalKeyboardKey.space),'play');
    expect(workspaceShortcut(LogicalKeyboardKey.arrowRight,alt:true),'moveRight');
    expect(workspaceShortcut(LogicalKeyboardKey.keyZ,control:true),'undo');
    expect(workspaceShortcut(LogicalKeyboardKey.keyZ,meta:true,shift:true),'redo');
    expect(workspaceShortcut(LogicalKeyboardKey.keyC,control:true),'copy');
    expect(workspaceShortcut(LogicalKeyboardKey.keyV,control:true),'paste');
    expect(workspaceShortcut(LogicalKeyboardKey.keyC,control:true,shift:true),isNull);
    expect(workspaceShortcut(LogicalKeyboardKey.space,control:true),isNull);
    expect(workspaceShortcut(LogicalKeyboardKey.keyG),isNull);
    expect(workspaceShortcut(LogicalKeyboardKey.keyS,alt:true),isNull);
  });
  testWidgets('IME composing input is protected from workspace shortcuts', (tester) async {
    final controller=TextEditingController();
    final focus=FocusNode();
    var handled=0;
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Focus(autofocus:true,onKeyEvent:(_,event){
      if(shortcutEventReservedForInput(event))return KeyEventResult.ignored;
      if(event is KeyDownEvent&&workspaceShortcut(event.logicalKey)!=null){handled++;return KeyEventResult.handled;}
      return KeyEventResult.ignored;
    },child:Column(children:[TextField(controller:controller,focusNode:focus),TextFormField()])))));
    await tester.showKeyboard(find.byType(TextField).first);
    await tester.pump();
    expect(shortcutInputFocused(),isTrue);
    tester.testTextInput.updateEditingValue(const TextEditingValue(text:'にほんご',selection:TextSelection.collapsed(offset:4),composing:TextRange(start:0,end:4)));
    await tester.pump();
    expect(controller.value.composing,const TextRange(start:0,end:4));
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(handled,0);
    tester.testTextInput.updateEditingValue(const TextEditingValue(text:'日本語',selection:TextSelection.collapsed(offset:3)));
    await tester.pump();
    expect(controller.text,'日本語');
    await tester.showKeyboard(find.byType(TextField).last);
    await tester.pump();
    expect(shortcutInputFocused(),isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    expect(handled,0);
    await tester.pumpWidget(const SizedBox.shrink());
    focus.dispose();controller.dispose();
  });
}
