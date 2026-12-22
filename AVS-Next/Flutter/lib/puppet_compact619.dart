import 'dart:math' as math;
import 'core.dart';
import 'puppet_document.dart';
import 'puppet_grid611.dart';
import 'puppet_automesh618.dart';

/// Conservative alternative to Alpha Grid. Merge fully occupied rectangles,
/// then split shared edges at every rectangle corner to avoid T-junctions.
/// Not the upstream Optimum/Contours algorithm. No alpha cell is discarded.
class PuppetCompact619 {
  static (List<double>,List<int>) geometry(int cols,int rows,List<bool> used){
    if(cols<2||rows<2||cols>32||rows>32||used.length!=cols*rows||!used.contains(true))throw const FormatException('Compact Grid dimensions');
    final taken=List<bool>.filled(used.length,false),rects=<(int,int,int,int)>[];
    bool free(int x,int y)=>used[y*cols+x]&&!taken[y*cols+x];
    for(var y=0;y<rows;y++){for(var x=0;x<cols;x++){
      if(!free(x,y))continue;
      var right=x+1,bottom=y+1;
      while(right<math.min(cols,x+4)&&free(right,y)){right++;}
      while(bottom<math.min(rows,y+4)&&List.generate(right-x,(i)=>free(x+i,bottom)).every((v)=>v)){bottom++;}
      for(var j=y;j<bottom;j++){for(var i=x;i<right;i++){taken[j*cols+i]=true;}}
      rects.add((x,y,right,bottom));
    }}
    // Coordinates in half-cell units, so centers are exact integers too.
    final corners=<(int,int)>{for(final (l,t,r,b) in rects)...[(2*l,2*t),(2*l,2*b),(2*r,2*b),(2*r,2*t)]};
    final vertices=<double>[],indices=<int>[],ids=<(int,int),int>{};
    int vertex((int,int) p)=>ids.putIfAbsent(p,(){final i=vertices.length~/2;vertices.addAll([p.$1/(2*cols),p.$2/(2*rows)]);return i;});
    for(final (l0,t0,r0,b0) in rects){
      final l=l0*2,t=t0*2,r=r0*2,b=b0*2;
      final left=corners.where((p)=>p.$1==l&&p.$2>=t&&p.$2<b).toList()..sort((a,b)=>a.$2.compareTo(b.$2));
      final bottom=corners.where((p)=>p.$2==b&&p.$1>=l&&p.$1<r).toList()..sort((a,b)=>a.$1.compareTo(b.$1));
      final right=corners.where((p)=>p.$1==r&&p.$2>t&&p.$2<=b).toList()..sort((a,b)=>b.$2.compareTo(a.$2));
      final top=corners.where((p)=>p.$2==t&&p.$1>l&&p.$1<=r).toList()..sort((a,b)=>b.$1.compareTo(a.$1));
      final boundary=[...left,...bottom,...right,...top].map(vertex).toList();
      if(boundary.length==4){indices.addAll([boundary[0],boundary[1],boundary[3],boundary[3],boundary[1],boundary[2]]);}
      else{final center=vertex(((l+r)~/2,(t+b)~/2));for(var i=0;i<boundary.length;i++){indices.addAll([boundary[i],boundary[(i+1)%boundary.length],center]);}}
    }
    return (vertices,indices);
  }
  static PuppetDocument create(PuppetDocument doc,int part,int cols,int rows,List<bool> used){
    if(!PuppetGrid611.allowed(doc,part))throw const FormatException('Compact Grid requires unrigged rectangle');
    final (uv,indices)=geometry(cols,rows,used);
    if(indices.length>=used.where((v)=>v).length*6)return PuppetAutoMesh618.create(doc,part,cols,rows,used);
    final v=doc.parts[part].vertices,xy=<double>[];
    for(var i=0;i<uv.length;i+=2){xy.addAll([v[0]+(v[4]-v[0])*uv[i],v[1]+(v[3]-v[1])*uv[i+1]]);}
    return doc.changed(part,(r){final m=r['mesh'] as Json;m['verts']=xy;m['uvs']=uv;m['indices']=indices;});
  }
}
