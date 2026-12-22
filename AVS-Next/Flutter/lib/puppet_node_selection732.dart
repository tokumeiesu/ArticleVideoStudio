import 'puppet_document.dart';

/// View-only selection. Same-model document copies are rebased by stable UUID;
/// model switches, primary changes and missing IDs safely reset the group.
class PuppetNodeSelection732 {
  PuppetDocument? _document;
  Object? _identity;
  int _primary = -1, _anchor = -1;
  Set<int> _selected = {}, _rangeBase = {};
  Set<int> get selected => Set.unmodifiable(_selected);
  void clear() { _document = null; _identity = null; _primary = -1; _anchor = -1; _selected = {}; _rangeBase = {}; }
  int? _uuid(PuppetDocument doc, int index) {
    if (index < 0 || index >= doc.parts.length) return null;
    final value = doc.parts[index].raw['uuid'];
    return value is int ? value : null;
  }
  void sync(PuppetDocument doc, int primary, {Object? identity}) {
    if (identical(_document, doc) && _primary == primary && _identity == identity) return;
    final previous = _document;
    final canRebase = previous != null && (_identity != null || identical(previous, doc)) && _identity == identity &&
        _uuid(previous, _primary) != null && _uuid(previous, _primary) == _uuid(doc, primary);
    if (canRebase) {
      final byUuid = <int, int>{};
      var unique = true;
      for (final part in doc.parts) {
        final id = part.raw['uuid'];
        if (id is int && byUuid.containsKey(id)) { unique = false; break; }
        if (id is int) byUuid[id] = part.index;
      }
      final selectedIds = _selected.map((i) => _uuid(previous, i)).toList();
      final rangeIds = _rangeBase.map((i) => _uuid(previous, i)).toList();
      final anchorId = _uuid(previous, _anchor);
      if (unique && selectedIds.every((id) => id != null && byUuid.containsKey(id)) &&
          rangeIds.every((id) => id != null && byUuid.containsKey(id)) &&
          anchorId != null && byUuid.containsKey(anchorId)) {
        _selected = selectedIds.whereType<int>().map((id) => byUuid[id]!).toSet();
        _rangeBase = rangeIds.whereType<int>().map((id) => byUuid[id]!).toSet();
        _anchor = byUuid[anchorId]!;
        _primary = primary;
        _document = doc;
        _identity = identity;
        return;
      }
    }
    _document = doc; _identity = identity; _primary = primary; _anchor = primary;
    _selected = {primary}; _rangeBase = {primary};
  }
  int pick(List<int> rows, int index, {bool toggle = false, bool range = false}) {
    if (!rows.contains(index)) return _primary;
    final a = rows.indexOf(_anchor), b = rows.indexOf(index);
    if (range && a >= 0) {
      final lo = a < b ? a : b, hi = a < b ? b : a;
      // Repeated shift clicks replace the previous range, not unrelated picks.
      _selected = {..._rangeBase, ...rows.sublist(lo, hi + 1)};
      _primary = index;
    } else if (toggle) {
      if (_selected.contains(index)) {
        if (_selected.length > 1) _selected.remove(index);
      } else { _selected.add(index); }
      _primary = _selected.contains(index) ? index : _selected.last;
      _anchor = _primary; _rangeBase = {..._selected};
    } else {
      _selected = {index}; _primary = index; _anchor = index; _rangeBase = {index};
    }
    return _primary;
  }
}

/// One copy and one validation for the entire batch. No topology, UUID,
/// parameter binding, textures or extension payload is changed.
class PuppetNodeBatch732 {
  static PuppetDocument apply(PuppetDocument doc, Set<int> indices,
      {bool? visible, double? opacity, double? zsort,
      double? translationX, double? translationY, double? rotationZ, double? scaleX, double? scaleY,
      bool resetTransform = false}) {
    if (indices.isEmpty || indices.any((i) => i < 0 || i >= doc.parts.length)) {
      throw const FormatException('Invalid node selection');
    }
    if (opacity != null && (!opacity.isFinite || opacity < 0 || opacity > 1) ||
        zsort != null && (!zsort.isFinite || zsort.abs() > 1e9) ||
        translationX != null && (!translationX.isFinite || translationX.abs() > 1e9) ||
        translationY != null && (!translationY.isFinite || translationY.abs() > 1e9) ||
        rotationZ != null && (!rotationZ.isFinite || rotationZ.abs() > 1e6) ||
        scaleX != null && (!scaleX.isFinite || scaleX.abs() < 1e-6 || scaleX.abs() > 1e6) ||
        scaleY != null && (!scaleY.isFinite || scaleY.abs() < 1e-6 || scaleY.abs() > 1e6)) {
      throw const FormatException('Invalid node attribute');
    }
    final changesTransform = resetTransform || translationX != null || translationY != null || rotationZ != null || scaleX != null || scaleY != null;
    bool locked(int index) {
      int? current = index;
      while (current != null) {
        final raw = doc.parts[current].raw;
        if (raw['lockToRoot'] == true || raw['pinToMesh'] == true) return true;
        current = doc.parts[current].parent;
      }
      return false;
    }
    if (changesTransform && indices.any(locked)) {
      throw const FormatException('Locked node cannot be batch transformed');
    }
    if (visible == null && opacity == null && zsort == null && !changesTransform) return doc;
    final next = doc.editRoot((root) {
      var index = 0;
      void visit(Map<String, dynamic> raw) {
        if (indices.contains(index)) {
          if (visible != null) { raw['enabled'] = visible; raw.remove('avs_visible'); }
          if (opacity != null) raw['opacity'] = opacity;
          if (zsort != null) raw['zsort'] = zsort;
          if (changesTransform) {
            final tr = Map<String, dynamic>.from(raw['transform'] as Map? ?? const {});
            if (resetTransform) {
              tr['trans'] = [0.0, 0.0, 0.0];
              tr['rot'] = [0.0, 0.0, 0.0];
              tr['scale'] = [1.0, 1.0];
            } else {
              if (translationX != null || translationY != null) {
                final values = List<dynamic>.of(tr['trans'] as List? ?? [0.0, 0.0, 0.0]);
                while (values.length < 3) { values.add(0.0); }
                if (translationX != null) values[0] = translationX;
                if (translationY != null) values[1] = translationY;
                tr['trans'] = values;
              }
              if (rotationZ != null) {
                final values = List<dynamic>.of(tr['rot'] as List? ?? [0.0, 0.0, 0.0]);
                while (values.length < 3) { values.add(0.0); }
                values[2] = rotationZ; tr['rot'] = values;
              }
              if (scaleX != null || scaleY != null) {
                final values = List<dynamic>.of(tr['scale'] as List? ?? [1.0, 1.0]);
                while (values.length < 2) { values.add(1.0); }
                if (scaleX != null) values[0] = scaleX;
                if (scaleY != null) values[1] = scaleY;
                tr['scale'] = values;
              }
            }
            raw['transform'] = tr;
          }
        }
        index++;
        final children = raw['children'];
        if (children is List) { for (final c in children) { visit(c as Map<String, dynamic>); } }
      }
      visit(root['nodes'] as Map<String, dynamic>);
    });
    return PuppetDocument.parse(next.encode());
  }
}
