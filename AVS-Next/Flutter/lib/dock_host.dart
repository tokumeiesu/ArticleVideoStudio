import 'package:flutter/widgets.dart';
import 'dock_registry.dart';

typedef DockViewBuilder = Widget Function(String placement);
/// A role factory is supplied once by the shell or migrated module. Dock
/// placement names are compatibility IDs, not widget implementation names.
class DockHost {
  DockHost(Map<DockRole,DockViewBuilder> builders):_builders=Map.unmodifiable(builders){
    final missing=DockRole.values.where((role)=>role!=DockRole.module&&!_builders.containsKey(role)).toList();
    if(missing.isNotEmpty)throw StateError('Missing dock factories: $missing');
  }
  final Map<DockRole,DockViewBuilder> _builders;
  Widget build(String placement,Iterable<String> external){
    final registration=dockRegistration(placement,external);
    if(registration==null)return const Center(child:Text('未登録ドック'));
    final buildView=registration.builder??_builders[registration.role];
    if(buildView==null)throw StateError('Missing factory for $placement');
    return buildView(placement);
  }
}
