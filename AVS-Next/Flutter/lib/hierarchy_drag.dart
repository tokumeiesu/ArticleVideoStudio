import 'avs_language822.dart';
import 'package:flutter/material.dart';

import 'dock_transfer.dart';
export 'dock_transfer.dart' show HierarchyDrag;

class HierarchyDropTarget extends StatelessWidget {
  const HierarchyDropTarget({super.key, required this.child, required this.accepts, required this.onMove});
  final Widget child;
  final bool Function(HierarchyDrag) accepts;
  final ValueChanged<HierarchyDrag> onMove;
  @override
  Widget build(BuildContext context) => DragTarget<HierarchyDrag>(
    onWillAcceptWithDetails: (d) => accepts(d.data),
    onAcceptWithDetails: (d) { if (accepts(d.data)) onMove(d.data); },
    builder: (context, candidates, rejected) {
      final colors = Theme.of(context).colorScheme;
      return AnimatedContainer(duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 160),
        decoration: BoxDecoration(color: candidates.isNotEmpty ? colors.tertiaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(10)), child: child);
    });
}

class HierarchyDragHandle extends StatelessWidget {
  const HierarchyDragHandle({super.key, required this.data, required this.name});
  final HierarchyDrag data;
  final String name;
  @override
  Widget build(BuildContext context) => Draggable<HierarchyDrag>(data: data, maxSimultaneousDrags: 1, dragAnchorStrategy: pointerDragAnchorStrategy,
    feedback: Material(color: Theme.of(context).colorScheme.primaryContainer, borderRadius: BorderRadius.circular(12),
      child: Padding(padding: const EdgeInsets.all(10), child: Text(name, style: TextStyle(color: Theme.of(context).colorScheme.onPrimaryContainer)))),
    child:  Tooltip(message: avsMessage822(context,'gui.29061941ec873b0d'), child: SizedBox(width: 40, height: 44, child: Icon(Icons.drag_indicator, size: 18))));
}
