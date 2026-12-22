/// Filter registered snapshots only; ordinary pool and timeline remain unchanged.
List<Map<String,dynamic>> filterFolderAssets(List<Map<String,dynamic>> assets,String query,{String sort='name'}) {
  final terms=query.trim().toLowerCase().split(RegExp(r'\s+')).where((s)=>s.isNotEmpty);
  String text(Object? value)=>value is String?value.toLowerCase():'';
  final result=assets.where((asset){
    final fields=<String>[text(asset['name'])];
    for(final key in ['nodes','assets']) {
      final entries=asset[key];
      if(entries is List) {for(final item in entries) {if(item is Map)fields.add(text(item['name']));}}
    }
    return terms.every((term)=>fields.any((field)=>field.contains(term)));
  }).toList();
  if(sort!='original')result.sort((a,b){final cmp=text(a['name']).compareTo(text(b['name']));return cmp!=0?cmp:text(a['id']).compareTo(text(b['id']));});
  return result;
}

/// Match all whitespace-separated terms across names, not file paths.
bool poolNameMatches(String query, Iterable<Object?> names) {
  final fields=names.whereType<String>().map((s)=>s.toLowerCase()).toList();
  return query.trim().toLowerCase().split(RegExp(r'\s+')).where((s)=>s.isNotEmpty).every((term)=>fields.any((name)=>name.contains(term)));
}

/// Keep matching placements and their ancestors, without changing the project.
/// Null means no restriction. Walk upward once per retained node.
Set<String>? matchingHierarchyIds(List<Map<String,dynamic>> nodes,List<Map<String,dynamic>> assets,String kind,{String query=''}) {
  if(kind=='all'&&query.trim().isEmpty)return null;
  final byAsset={for(final a in assets)a['id']:a};
  final parents=<String,String?>{for(final n in nodes)n['id'] as String:n['parent'] as String?};
  final keep=<String>{};
  for(final n in nodes){
    final asset=byAsset[n['asset']];
    if(n['asset']==null){if(kind!='all'||query.trim().isEmpty||!poolNameMatches(query,[n['name']]))continue;}
    else if(asset==null||(kind!='all'&&asset['kind']!=kind)||!poolNameMatches(query,[n['name'],asset['name']]))continue;
    String? id=n['id'] as String;
    while(id!=null&&parents.containsKey(id)&&keep.add(id)){id=parents[id];}
  }
  return keep;
}

/// A reusable folder stays intact; kind filtering only determines visibility.
List<Map<String,dynamic>> filterFolderAssetsByKind(List<Map<String,dynamic>> assets,String query,String kind,{String sort='name'}){
  final matches=filterFolderAssets(assets,query,sort:sort);
  if(kind=='all')return matches;
  return matches.where((a){
    final entries=a['assets'];
    return entries is List&&entries.any((entry)=>entry is Map&&entry['kind']==kind);
  }).toList();
}

/// Presentation-only sibling order. Folder kind sorts first, with a stable ID tie-break.
Map<String?,List<Map<String,dynamic>>> hierarchyChildren(List<Map<String,dynamic>> nodes,List<Map<String,dynamic>> assets,String sort){
  final children=<String?,List<Map<String,dynamic>>>{};
  for(final n in nodes){children.putIfAbsent(n['parent'] as String?,()=> <Map<String,dynamic>>[]).add(n);}
  if(sort=='original')return children;
  final kinds={for(final a in assets)a['id']:a['kind']?.toString()??''};
  String kind(Map<String,dynamic> n)=>n['asset']==null?'':kinds[n['asset']]??'~';
  String text(Map<String,dynamic> n,String key)=>(n[key]?.toString()??'').toLowerCase();
  for(final siblings in children.values){siblings.sort((a,b){
    if(sort=='kind'){final c=kind(a).compareTo(kind(b));if(c!=0)return c;}
    final c=text(a,'name').compareTo(text(b,'name'));return c!=0?c:text(a,'id').compareTo(text(b,'id'));
  });}
  return children;
}
