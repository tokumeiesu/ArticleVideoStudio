import 'package:flutter/material.dart';
import 'puppet_document.dart';

/// Resource panel projection only: never writes the authored hierarchy or z-order.
class PuppetNodeTree731 {
  static List<int> rows(PuppetDocument doc, Set<int> collapsed, String filter, {bool reverse = false}) {
    final parts = doc.parts;
    final children = <int?, List<int>>{};
    for (final p in parts) {
      (children[p.parent] ??= <int>[]).add(p.index);
    }
    final query = filter.trim().toLowerCase();
    final admitted = <int>{};
    // Parts are in preorder. A matching descendant admits its parent chain.
    if (query.isNotEmpty) {
      for (final p in parts.reversed) {
        if (p.name.toLowerCase().contains(query) || admitted.contains(p.index)) {
          admitted.add(p.index);
          if (p.parent != null) admitted.add(p.parent!);
        }
      }
    }
    final out = <int>[];
    void visit(int? parent) {
      final siblings = children[parent] ?? const <int>[];
      for (final i in reverse ? siblings.reversed : siblings) {
        if (query.isNotEmpty && !admitted.contains(i)) continue;
        out.add(i);
        if (query.isNotEmpty || !collapsed.contains(i)) visit(i);
      }
    }
    visit(null);
    return out;
  }
}

/// Follow Selection is panel-local, off by default. Fixed row extent permits
/// scrolling to a selected row even when it has not been built yet.
class NijiNodeList731 extends StatefulWidget {
  const NijiNodeList731({super.key, required this.rows, required this.selected,
    required this.follow, required this.rowBuilder});
  final List<int> rows;
  final int selected;
  final bool follow;
  final Widget Function(int) rowBuilder;
  static const double rowExtent = 35;
  @override State<NijiNodeList731> createState() => _NijiNodeList731State();
}
class _NijiNodeList731State extends State<NijiNodeList731> {
  final scroll = ScrollController();
  @override void initState() { super.initState(); schedule(); }
  @override void didUpdateWidget(covariant NijiNodeList731 oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selected != oldWidget.selected || !oldWidget.follow && widget.follow ||
        widget.rows.indexOf(widget.selected) != oldWidget.rows.indexOf(oldWidget.selected)) schedule();
  }
  void schedule() {
    if (!widget.follow) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.follow || !scroll.hasClients) return;
      final index = widget.rows.indexOf(widget.selected);
      if (index < 0) return;
      final p = scroll.position;
      if (!p.hasContentDimensions) return;
      final y = index * NijiNodeList731.rowExtent;
      final target = (y - p.viewportDimension * .25).clamp(p.minScrollExtent, p.maxScrollExtent).toDouble();
      if ((p.pixels - target).abs() > .5) scroll.jumpTo(target);
    });
  }
  @override void dispose() { scroll.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) => ListView.builder(
    controller: scroll, padding: EdgeInsets.zero, itemExtent: NijiNodeList731.rowExtent,
    itemCount: widget.rows.length,
    itemBuilder: (_, i) => widget.rowBuilder(widget.rows[i]));
}
