import 'dart:math' as math;
import 'dart:typed_data';
import 'puppet_contour634.dart';

typedef _Edge = (int,int);
typedef _Tri = (int,int,int);

/// Shape-aware conservative refinement of the 634 contour mesh. This is
/// NOT the upstream Optimum skeleton/contour-scale algorithm. It preserves
/// coverage, including holes in the grid fallback, and splits shared edges
/// consistently to avoid T-junctions when adding deformation vertices.
class PuppetOptimum635 {
  static _Edge _edge(int a,int b)=>a<b?(a,b):(b,a);
  static List<_Edge> _edges(_Tri t)=>[_edge(t.$1,t.$2),_edge(t.$2,t.$3),_edge(t.$3,t.$1)];
  static ContourGeometry634 generate(Uint8List rgba,int w,int h,int divisions,{int budget=10000}){
    final used=PuppetContour634.cells(rgba,w,h,64);
    return refine(PuppetContour634.geometry(64,used),w,h,divisions,budget:budget);
  }
  static ContourGeometry634 refine(ContourGeometry634 base,int w,int h,int divisions,{int budget=10000}){
    if(w<1||h<1||divisions<4||divisions>32||budget<1||budget>10000)throw const FormatException('Optimum settings');
    final (src,faces,fallback)=base;
    if(src.length<6||src.length.isOdd||faces.isEmpty||faces.length%3!=0||faces.length~/3>budget||src.any((v)=>!v.isFinite||v<0||v>1)||faces.any((i)=>i<0||i>=src.length~/2))throw const FormatException('Optimum geometry');
    final uv=List<double>.of(src);var tris=<_Tri>[for(var i=0;i<faces.length;i+=3)(faces[i],faces[i+1],faces[i+2])];
    var minX=1.0,maxX=0.0,minY=1.0,maxY=0.0;
    for(var i=0;i<uv.length;i+=2){minX=math.min(minX,uv[i]);maxX=math.max(maxX,uv[i]);minY=math.min(minY,uv[i+1]);maxY=math.max(maxY,uv[i+1]);}
    final dx=(maxX-minX)*w,dy=(maxY-minY)*h,major=math.max(dx,dy),minor=math.min(dx,dy);
    if(minor<=0)throw const FormatException('Optimum empty bounds');
    // Bound the extra density for slender parts. Physical pixel distance
    // accounts for non-square textures; UV distance alone would not.
    final slender=minor/major<0.2;
    final spacing=math.max(1.0,slender?math.min(major/divisions,math.max(minor/2,major/(2*divisions))):major/divisions);
    final threshold=spacing*spacing;
    double length2(_Edge e){final a=e.$1*2,b=e.$2*2,x=(uv[a]-uv[b])*w,y=(uv[a+1]-uv[b+1])*h;return x*x+y*y;}
    for(var round=0;round<16;round++){
      final marked=<_Edge>{};
      for(final t in tris){final es=_edges(t);var longest=es.first;for(final e in es.skip(1)){if(length2(e)>length2(longest))longest=e;}if(length2(longest)>threshold)marked.add(longest);}
      if(marked.isEmpty)break;
      // Every marked edge adds one triangle for EACH incident face.
      // Stop before a whole pass would exceed the budget, never half-split.
      var extra=0;for(final t in tris){extra+=_edges(t).where(marked.contains).length;}
      if(tris.length+extra>budget||uv.length~/2+marked.length>65535)break;
      final mids=<_Edge,int>{};
      for(final e in marked){final a=e.$1*2,b=e.$2*2;mids[e]=uv.length~/2;uv.addAll([(uv[a]+uv[b])/2,(uv[a+1]+uv[b+1])/2]);}
      final next=<_Tri>[];
      for(final t in tris){var pieces=<_Tri>[t];
        for(final e in _edges(t)){final mid=mids[e];if(mid==null)continue;final split=<_Tri>[];
          for(final p in pieces){final v=[p.$1,p.$2,p.$3];var found=false;
            for(var j=0;j<3;j++){final a=v[j],b=v[(j+1)%3],c=v[(j+2)%3];if(_edge(a,b)==e){split.addAll([(a,mid,c),(mid,b,c)]);found=true;break;}}
            if(!found)split.add(p);
          }pieces=split;
        }next.addAll(pieces);
      }tris=next;
    }
    return (uv,[for(final t in tris)...[t.$1,t.$2,t.$3]],fallback);
  }
}
