import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_node_tree731.dart';

PuppetDocument fixture() => PuppetDocument.empty('Tree')
    .addNode(0, 'Face').addNode(1, 'Eye Left').addNode(1, 'Eye Right')
    .addNode(0, 'Body').addNode(4, 'Arm');
void main() {
  test('filter retains ancestor paths, temporarily expands collapsed parents', () {
    final d = fixture();
    final collapsed = {1};
    expect(PuppetNodeTree731.rows(d, collapsed, ' EYE '), [0,1,2,3]);
    expect(PuppetNodeTree731.rows(d, collapsed, ''), [0,1,4,5]);
    expect(collapsed, {1});
    expect(PuppetNodeTree731.rows(d, {}, 'missing'), isEmpty);
    expect(PuppetNodeTree731.rows(d, {}, 'Face'), [0,1]);
  });
  test('reverse sibling order, not tree depth or canonical model bytes', () {
    final d = fixture(); final original = d.encode();
    expect(PuppetNodeTree731.rows(d, {}, '', reverse: true), [0,4,5,1,3,2]);
    expect(PuppetNodeTree731.rows(d, {}, 'eye', reverse: true), [0,1,3,2]);
    expect(PuppetNodeTree731.rows(d, {}, ''), [0,1,2,3,4,5]);
    expect(d.encode(), original);
  });
  testWidgets('Follow Selection scrolls to unbuilt row only when enabled', (tester) async {
    Widget panel(bool follow, int selected) => MaterialApp(home: Scaffold(body: Center(child:
      SizedBox(height: 140, width: 260, child: NijiNodeList731(rows: List.generate(100, (i)=>i),
        selected: selected, follow: follow, rowBuilder: (i)=>Text('Node $i'))))));
    await tester.pumpWidget(panel(false, 90)); await tester.pumpAndSettle();
    expect(find.text('Node 90'), findsNothing);
    await tester.pumpWidget(panel(true, 90)); await tester.pumpAndSettle();
    expect(find.text('Node 90'), findsOneWidget);
    await tester.pumpWidget(panel(true, 2)); await tester.pumpAndSettle();
    expect(find.text('Node 2'), findsOneWidget);
    await tester.pumpWidget(panel(false, 99)); await tester.pumpAndSettle();
    expect(find.text('Node 99'), findsNothing);
  });
}
