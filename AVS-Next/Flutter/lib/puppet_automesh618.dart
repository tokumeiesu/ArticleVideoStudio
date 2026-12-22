import 'dart:typed_data';
import 'dart:math' as math;
import 'puppet_document.dart';
import 'puppet_grid611.dart';
import 'core.dart';

/// Alpha-aware grid (not upstream contour/optimum triangulation). Keep every
/// cell touching nonzero alpha, including one texel of filtering margin.
class PuppetAutoMesh618 {
  static List<bool> cells(Uint8List rgba,int w,int h,int cols,int rows){
    if(w<1||h<1||w>4096||h>4096||rgba.length!=w*h*4||cols<2||rows<2||cols>32||rows>32)throw const FormatException('AutoMesh image/grid dimensions');
    final used=List<bool>.filled(cols*rows,false);
    for(var y=0;y<rows;y++){for(var x=0;x<cols;x++){
      final l=math.max(0,(x*w/cols).floor()-1),r=math.min(w,((x+1)*w/cols).ceil()+1);
      final t=math.max(0,(y*h/rows).floor()-1),b=math.min(h,((y+1)*h/rows).ceil()+1);
      for(var py=t;py<b&&!used[y*cols+x];py++){for(var px=l;px<r;px++){if(rgba[(py*w+px)*4+3]!=0){used[y*cols+x]=true;break;}}}
    }}return used;
  }
  static PuppetDocument create(PuppetDocument doc,int part,int cols,int rows,List<bool> used){
    if(!PuppetGrid611.allowed(doc,part)||cols<2||rows<2||cols>32||rows>32||used.length!=cols*rows||!used.contains(true))throw const FormatException('AutoMesh requires unrigged rectangle with visible pixels');
    final v=doc.parts[part].vertices,xy=<double>[],uv=<double>[],indices=<int>[],map=<int,int>{};
    int vertex(int x,int y)=>map.putIfAbsent(y*(cols+1)+x,(){final u=x/cols,t=y/rows;final i=xy.length~/2;xy.addAll([v[0]+(v[4]-v[0])*u,v[1]+(v[3]-v[1])*t]);uv.addAll([u,t]);return i;});
    for(var y=0;y<rows;y++){for(var x=0;x<cols;x++){if(!used[y*cols+x])continue;final a=vertex(x,y),b=vertex(x,y+1),c=vertex(x+1,y),d=vertex(x+1,y+1);indices.addAll([a,b,c,c,b,d]);}}
    return doc.changed(part,(r){final m=r['mesh'] as Json;m['verts']=xy;m['uvs']=uv;m['indices']=indices;});
  }
}
