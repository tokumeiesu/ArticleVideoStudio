part of 'mesh_editor.dart';

/// Sparse, indexed attributes. Only explicit logical polygon boundaries are
/// valid edge keys; a triangulation diagonal is never a crease rail.
class MeshWeights {
  const MeshWeights({this.edgeCrease=const {},this.vertexCrease=const {},this.edgeBevel=const {},this.vertexBevel=const {}});
  final Map<(int,int),double> edgeCrease,edgeBevel;
  final Map<int,double> vertexCrease,vertexBevel;
  bool get isEmpty=>edgeCrease.isEmpty&&vertexCrease.isEmpty&&edgeBevel.isEmpty&&vertexBevel.isEmpty;
  static (int,int) key(int a,int b)=>a<b?(a,b):(b,a);
  static Set<(int,int)> logicalEdges(List<List<int>> faces,List<List<int>> groups){
    final result=<(int,int)>{};
    for(final g in groups){final counts=<(int,int),int>{};for(final i in g){final f=faces[i];for(var j=0;j<3;j++){final k=key(f[j],f[(j+1)%3]);counts[k]=(counts[k]??0)+1;}}result.addAll(counts.keys.where((k)=>counts[k]==1));}return result;
  }
  static MeshWeights parse(Object? raw,List<List<int>> faces,int n,List<List<int>>? groups){
    const bad=FormatException('クリース・ベベルウェイトの形式または論理辺が不正です');
    if(raw is! Map||raw.length!=4||!['edge_crease','vertex_crease','edge_bevel','vertex_bevel'].every(raw.containsKey)||groups==null)throw bad;
    final edges=logicalEdges(faces,groups);
    double value(Object? v){if(v is! num||!v.isFinite||v<=0||v>1)throw bad;return v.toDouble();}
    Map<(int,int),double> edge(String name){final rows=raw[name];if(rows is! List||rows.length>edges.length)throw bad;final out=<(int,int),double>{};for(final row in rows){if(row is! List||row.length!=3||row[0] is! int||row[1] is! int)throw bad;final k=(row[0] as int,row[1] as int);if(!edges.contains(k)||out.containsKey(k))throw bad;out[k]=value(row[2]);}return Map.unmodifiable(out);}
    Map<int,double> vertex(String name){final rows=raw[name];if(rows is! List||rows.length>n)throw bad;final out=<int,double>{};for(final row in rows){if(row is! List||row.length!=2||row[0] is! int)throw bad;final k=row[0] as int;if(k<0||k>=n||out.containsKey(k))throw bad;out[k]=value(row[1]);}return Map.unmodifiable(out);}
    final w=MeshWeights(edgeCrease:edge('edge_crease'),vertexCrease:vertex('vertex_crease'),edgeBevel:edge('edge_bevel'),vertexBevel:vertex('vertex_bevel'));if(w.isEmpty)throw bad;return w;
  }
  Json toJson(){
    List<List<num>> e(Map<(int,int),double> m){final ks=m.keys.toList()..sort((a,b)=>a.$1==b.$1?a.$2.compareTo(b.$2):a.$1.compareTo(b.$1));return [for(final k in ks)[k.$1,k.$2,m[k]!]];}
    List<List<num>> v(Map<int,double> m){final ks=m.keys.toList()..sort();return [for(final k in ks)[k,m[k]!]];}
    return {'edge_crease':e(edgeCrease),'vertex_crease':v(vertexCrease),'edge_bevel':e(edgeBevel),'vertex_bevel':v(vertexBevel)};
  }
  MeshWeights edit(MeshDocument d,Set<int> selected,double value,{required bool edge,required bool bevel}){
    if(d.logicalFaces==null||selected.isEmpty||!value.isFinite||value<0||value>1)throw const FormatException('論理面を保存し、頂点または論理辺と0～1の値を選択してください');
    final ec=Map<(int,int),double>.of(edgeCrease),eb=Map<(int,int),double>.of(edgeBevel),vc=Map<int,double>.of(vertexCrease),vb=Map<int,double>.of(vertexBevel);
    if(edge){final valid=logicalEdges(d.faces,d.logicalFaces!),all=d.edges,m=bevel?eb:ec;for(final i in selected){if(i<0||i>=all.length)throw const FormatException('辺選択不正');final k=key(all[i][0],all[i][1]);if(!valid.contains(k))throw const FormatException('内部対角線は属性設定できません');if(value==0){m.remove(k);}else{m[k]=value;}}}
    else{final m=bevel?vb:vc;for(final i in selected){if(i<0||i>=d.vertices.length)throw const FormatException('頂点選択不正');if(value==0){m.remove(i);}else{m[i]=value;}}}
    return MeshWeights(edgeCrease:ec,vertexCrease:vc,edgeBevel:eb,vertexBevel:vb);
  }
  double at(MeshDocument d,int index,{required bool edge,required bool bevel}){
    if(!edge)return (bevel?vertexBevel:vertexCrease)[index]??0.0;
    final e=d.edges[index];return (bevel?edgeBevel:edgeCrease)[key(e[0],e[1])]??0.0;
  }
  Set<int> similar(MeshDocument d,int seed,{required bool edge,required bool bevel}){
    if(d.logicalFaces==null)throw const FormatException('論理面を保存してください');
    final valid=logicalEdges(d.faces,d.logicalFaces!),all=d.edges;
    final ids=edge?{for(var i=0;i<all.length;i++)if(valid.contains(key(all[i][0],all[i][1])))i}:{for(var i=0;i<d.vertices.length;i++)i};
    if(!ids.contains(seed))throw const FormatException('論理辺または頂点を選択してください');
    double value(int i)=>edge?((bevel?edgeBevel:edgeCrease)[key(all[i][0],all[i][1])]??0.0):((bevel?vertexBevel:vertexCrease)[i]??0.0);
    final target=value(seed);return ids.where((i)=>(value(i)-target).abs()<=1e-6).toSet();
  }
  MeshWeights split(Map<(int,int),int> ids){
    Map<(int,int),double> splitEdges(Map<(int,int),double> m)=>{for(final k in m.keys)...{key(k.$1,ids[k]!):m[k]!,key(k.$2,ids[k]!):m[k]!}};
    return MeshWeights(edgeCrease:splitEdges(edgeCrease),vertexCrease:vertexCrease,edgeBevel:splitEdges(edgeBevel),vertexBevel:vertexBevel);
  }
}
