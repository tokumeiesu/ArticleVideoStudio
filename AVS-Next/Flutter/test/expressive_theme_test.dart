import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/expressive_theme.dart';
import 'package:avs_next/workspace_contract.dart';

void main() {
  test('shared light and dark theme uses expressive palette and card tokens', () {
    for (final b in Brightness.values) {
      final theme = avsExpressiveTheme(b);
      expect(theme.useMaterial3, isTrue);
      expect(theme.colorScheme.brightness, b);
      expect(theme.cardTheme.elevation, 0);
      expect(theme.colorScheme, ColorScheme.fromSeed(seedColor: const Color(0xff7864ac),
        brightness: b, dynamicSchemeVariant: DynamicSchemeVariant.expressive)
        .copyWith(primary:const Color(0xff7864ac),onPrimary:Colors.white));
    }
    expect(workspaceIcons.keys, workspaceDefaults.keys);
  });
  testWidgets('single row uses picker on narrow displays and icons on wide displays', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final width in [320.0, 1100.0]) {
      await tester.binding.setSurfaceSize(Size(width,800));
      String selected='編集';
      await tester.pumpWidget(MaterialApp(theme:avsExpressiveTheme(Brightness.light),home:Scaffold(body:
        Align(alignment:Alignment.topCenter,child:StatefulBuilder(builder:(context,setState)=>
          ExpressiveWorkspaceTabs(key:const ValueKey('toolbar'),names:workspaceDefaults.keys.toList(),selected:selected,
            onSelected:(name)=>setState(()=>selected=name),addAction:IconButton(onPressed:(){},icon:const Icon(Icons.add)),actions:const [Icon(Icons.settings)]))))));
      expect(tester.getSize(find.byKey(const ValueKey('toolbar'))).height,lessThanOrEqualTo(56));
      if(width<500){await tester.tap(find.byKey(const ValueKey('workspace-picker')));await tester.pumpAndSettle();await tester.tap(find.text('3Dモデリング'));}
      else{await tester.tap(find.byKey(const ValueKey('3Dモデリング')));}
      await tester.pumpAndSettle();expect(selected,'3Dモデリング');expect(tester.takeException(),isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
  testWidgets('long press drag moves a workspace without selecting it', (tester) async {
    var names=['素材','編集','DAW'];
    String selected='編集';
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Align(alignment:Alignment.topCenter,
      child:StatefulBuilder(builder:(context,setState)=>ExpressiveWorkspaceTabs(
        names:names,selected:selected,actions:const [],onSelected:(name)=>setState(()=>selected=name),
        onReorder:(source,target)=>setState((){final next=List<String>.of(names);final to=next.indexOf(target);next.remove(source);next.insert(to,source);names=next;})))))));
    final a=find.byKey(const ValueKey('DAW')),b=find.byKey(const ValueKey('素材'));
    final start=tester.getCenter(a),end=tester.getCenter(b);
    final gesture=await tester.startGesture(start);await tester.pump();
    await tester.pump(const Duration(milliseconds:650));
    expect(find.byKey(const ValueKey(('workspace-drag-feedback','DAW'))),findsOneWidget);
    await gesture.moveTo(Offset.lerp(start,end,.25)!);await tester.pump();
    await gesture.moveTo(end);await tester.pump();await gesture.up();await tester.pumpAndSettle();
    expect(names,['DAW','素材','編集']);expect(selected,'編集');expect(tester.takeException(),isNull);
  });
}
