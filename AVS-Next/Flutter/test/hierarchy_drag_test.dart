import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/hierarchy_drag.dart';

void main() {
  testWidgets('shared handle only accepts valid drop and carries original revision', (tester) async {
    HierarchyDrag? moved;
    var allowed = false;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: Row(mainAxisSize: MainAxisSize.min, children: [
      const HierarchyDragHandle(data: HierarchyDrag('node-1', 7), name: 'Node'),
      const SizedBox(width: 120),
      HierarchyDropTarget(accepts: (d) => allowed && d.revision == 7, onMove: (d) => moved = d,
        child: const SizedBox(width: 120, height: 64, child: Center(child: Text('Folder')))),
    ])))));
    final from = tester.getCenter(find.byType(HierarchyDragHandle));
    final to = tester.getCenter(find.byType(HierarchyDropTarget));
    Future<void> drag() async {
      final gesture = await tester.startGesture(from);
      await gesture.moveBy(const Offset(30, 0)); await tester.pump();
      await gesture.moveTo(to); await tester.pump();
      await gesture.up(); await tester.pumpAndSettle();
    }
    await drag(); expect(moved, isNull);
    allowed = true;
    await drag(); expect(moved?.id, 'node-1'); expect(moved?.revision, 7);
    expect(tester.takeException(), isNull);
  });
}
