import 'dart:math' as math;
import 'dart:typed_data';
import 'core.dart';
import 'puppet_document.dart';
import 'puppet_grid611.dart';
import 'puppet_compact619.dart';

typedef _Point = (int,int);
typedef ContourGeometry634 = (List<double>,List<int>,bool);

/// Conservative contour triangulation, not nijigenerate's multi-scale
/// Contours/Optimum processor. Retains all nonzero alpha plus one texel.
/// Holes, touching boundaries and excessive complexity use a conforming grid.
class PuppetContour634 {
  static List<bool> cells(Uint8List rgba,int w,int h,int n){
    if(w<1||h<1||w>4096||h>4096||rgba.length!=w*h*4||n<2||n>64)throw const FormatException('Contour dimensions');
    final used=List<bool>.filled(n*n,false);
    for(var y=0;y<n;y++){for(var x=0;x<n;x++){
      final l=math.max(0,(x*w/n).floor()-1),r=math.min(w,((x+1)*w/n).ceil()+1);
      final t=math.max(0,(y*h/n).floor()-1),b=math.min(h,((y+1)*h/n).ceil()+1);
      for(var py=t;py<b&&!used[y*n+x];py++){for(var px=l;px<r;px++){if(rgba[(py*w+px)*4+3]!=0){used[y*n+x]=true;break;}}}
    }}return used;
  }
  static int _cross(_Point a,_Point b,_Point c)=>(b.$1-a.$1)*(c.$2-a.$2)-(b.$2-a.$2)*(c.$1-a.$1);
  static int _area(List<_Point> p){var a=0;for(var i=0;i<p.length;i++){final u=p[i],v=p[(i+1)%p.length];a+=u.$1*v.$2-u.$2*v.$1;}return a;}
  static ContourGeometry634 geometry(int n,List<bool> used){
    if(n<2||n>64||used.length!=n*n||!used.contains(true))throw const FormatException('Contour requires visible pixels');
    final uv=<double>[],idx=<int>[],ids=<_Point,int>{};
    int vertex(_Point p)=>ids.putIfAbsent(p,(){final i=uv.length~/2;uv.addAll([p.$1/n,p.$2/n]);return i;});
    bool occupied(int x,int y)=>x>=0&&x<n&&y>=0&&y<n&&used[y*n+x];
    ContourGeometry634 fallback(){
      if(n<=32){final (v,f)=PuppetCompact619.geometry(n,n,used);if(f.length<=used.where((v)=>v).length*6)return (v,f,true);}
      uv.clear();idx.clear();ids.clear();
      for(var y=0;y<n;y++){for(var x=0;x<n;x++){if(!occupied(x,y))continue;final a=vertex((x,y)),b=vertex((x,y+1)),c=vertex((x+1,y)),d=vertex((x+1,y+1));idx.addAll([a,b,c,c,b,d]);}}
      return (uv,idx,true);
    }
    final edges=<_Point,_Point>{},incoming=<_Point>{};var ambiguous=false;
    void edge(_Point a,_Point b){if(edges.containsKey(a)||!incoming.add(b)){ambiguous=true;}edges[a]=b;}
    for(var y=0;y<n;y++){for(var x=0;x<n;x++){if(!occupied(x,y))continue;
      if(!occupied(x-1,y))edge((x,y),(x,y+1));
      if(!occupied(x,y+1))edge((x,y+1),(x+1,y+1));
      if(!occupied(x+1,y))edge((x+1,y+1),(x+1,y));
      if(!occupied(x,y-1))edge((x+1,y),(x,y));
    }}
    if(ambiguous)return fallback();
    var totalArea=0;
    while(edges.isNotEmpty){
      final start=edges.keys.first,loop=<_Point>[];var p=start;
      do{loop.add(p);final next=edges.remove(p);if(next==null)return fallback();p=next;}while(p!=start);
      // Remove only exactly collinear boundary points; never shrink coverage.
      final poly=<_Point>[for(var i=0;i<loop.length;i++)if(_cross(loop[(i+loop.length-1)%loop.length],loop[i],loop[(i+1)%loop.length])!=0)loop[i]];
      final area=_area(poly);if(poly.length<3||poly.length>256||area>=0)return fallback(); // positive area is a hole
      totalArea-=area;
      final active=List<int>.generate(poly.length,(i)=>i);var triangleArea=0;
      while(active.length>3){var found=false;
        for(var i=0;i<active.length;i++){
          final ai=active[(i+active.length-1)%active.length],bi=active[i],ci=active[(i+1)%active.length];final a=poly[ai],b=poly[bi],c=poly[ci];final cross=_cross(a,b,c);if(cross>=0)continue;
          if(active.any((j)=>j!=ai&&j!=bi&&j!=ci&&_cross(a,b,poly[j])<=0&&_cross(b,c,poly[j])<=0&&_cross(c,a,poly[j])<=0))continue;
          idx.addAll([vertex(a),vertex(b),vertex(c)]);triangleArea-=cross;active.removeAt(i);found=true;break;
        }if(!found)return fallback();
      }
      final a=poly[active[0]],b=poly[active[1]],c=poly[active[2]],cross=_cross(a,b,c);
      if(cross>=0||triangleArea-cross!=-area)return fallback();idx.addAll([vertex(a),vertex(b),vertex(c)]);
    }
    if(totalArea!=2*used.where((v)=>v).length)return fallback();
    return (uv,idx,false);
  }
  static PuppetDocument create(PuppetDocument doc,int part,ContourGeometry634 result){
    if(!PuppetGrid611.allowed(doc,part))throw const FormatException('Contour requires unrigged rectangle');
    final (uv,idx,_)=result;final v=doc.parts[part].vertices,xy=<double>[];
    for(var i=0;i<uv.length;i+=2){xy.addAll([v[0]+(v[4]-v[0])*uv[i],v[1]+(v[3]-v[1])*uv[i+1]]);}
    return doc.changed(part,(r){final m=r['mesh'] as Json;m['verts']=xy;m['uvs']=uv;m['indices']=idx;});
  }
}
