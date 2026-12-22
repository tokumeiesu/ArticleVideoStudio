import 'dart:math' as math;
import 'dart:typed_data';
import 'puppet_document.dart';
import 'puppet_grid611.dart';
import 'puppet_contour634.dart';
import 'puppet_optimum635.dart';

/// Bounded Zhang–Suen thinning followed by a single open skeleton path.
/// Inspired by nijigenerate's skeleton extractor; branches and loops are
/// deliberately refused instead of choosing an arbitrary limb.
class PuppetSkeleton636 {
  static List<double> extract(Uint8List rgba,int w,int h,int count,{int threshold=15}) {
    if(w<1||h<1||w>4096||h>4096||rgba.length!=w*h*4||count<2||count>8||threshold<1||threshold>255)throw const FormatException('Skeleton 入力範囲不正');
    final scale=math.min(1.0,128/math.max(w,h)),cols=math.max(1,(w*scale).round()),rows=math.max(1,(h*scale).round()),stride=cols+2;
    final mask=Uint8List(stride*(rows+2));
    for(var y=0;y<h;y++){for(var x=0;x<w;x++){if(rgba[(y*w+x)*4+3]>=threshold){mask[(1+y*rows~/h)*stride+1+x*cols~/w]=1;}}}
    final dirs=[-stride,-stride+1,1,stride+1,stride,stride-1,-1,-stride-1];
    // Check connected foreground before thinning. Padding makes all neighbor
    // reads safe and preserves objects touching the image edges.
    final first=mask.indexOf(1);if(first<0)throw const FormatException('Skeleton: 不透明な画素がありません');
    final seen=<int>{first},queue=<int>[first];for(var i=0;i<queue.length;i++){for(final d in dirs){final n=queue[i]+d;if(mask[n]!=0&&seen.add(n))queue.add(n);}}
    if(seen.length!=mask.where((v)=>v!=0).length)throw const FormatException('Skeleton: 分離した領域は未対応');
    var stable=false;
    for(var iteration=0;iteration<256;iteration++){
      var changed=false;
      for(var phase=0;phase<2;phase++){
        final remove=<int>[];
        for(var y=1;y<=rows;y++){for(var x=1;x<=cols;x++){
          final i=y*stride+x;if(mask[i]==0)continue;final p=[for(final d in dirs)mask[i+d]];
          final neighbors=p.fold<int>(0,(a,b)=>a+b);if(neighbors<2||neighbors>6)continue;
          var transitions=0;for(var k=0;k<8;k++){if(p[k]==0&&p[(k+1)%8]!=0)transitions++;}
          if(transitions!=1)continue;
          if(phase==0?(p[0]*p[2]*p[4]!=0||p[2]*p[4]*p[6]!=0):(p[0]*p[2]*p[6]!=0||p[0]*p[4]*p[6]!=0))continue;
          remove.add(i);
        }}
        if(remove.isNotEmpty)changed=true;for(final i in remove)mask[i]=0;
      }
      if(!changed){stable=true;break;}
    }
    if(!stable)throw const FormatException('Skeleton: 細線化が収束しません');
    final graph=<int,List<int>>{};
    for(var y=1;y<=rows;y++){for(var x=1;x<=cols;x++){
      final i=y*stride+x;if(mask[i]==0)continue;final ns=<int>[];
      for(var k=0;k<8;k++){final n=i+dirs[k];if(mask[n]==0)continue;
        // Ignore redundant diagonal shortcuts around a 90-degree corner.
        if(k.isOdd&&(mask[i+dirs[k-1]]!=0||mask[i+dirs[(k+1)%8]]!=0))continue;
        ns.add(n);
      }graph[i]=ns;
    }}
    final endpoints=graph.keys.where((i)=>graph[i]!.length==1).toList()..sort();
    if(endpoints.length!=2||graph.values.any((n)=>n.isEmpty||n.length>2))throw const FormatException('Skeleton: 分岐・閉ループ・短すぎる形状は未対応');
    final path=<int>[endpoints.first];var prev=-1,current=endpoints.first;
    while(true){final next=graph[current]!.where((n)=>n!=prev).toList();if(next.isEmpty)break;if(next.length!=1||path.length>=graph.length)throw const FormatException('Skeleton: 複雑な経路');prev=current;current=next.single;path.add(current);}
    if(path.length!=graph.length||current!=endpoints.last)throw const FormatException('Skeleton: 経路が分離しています');
    // Use original image aspect ratio for simplification; preserve endpoints.
    double x(int i)=>(i%stride-.5)*w/cols;double y(int i)=>(i~/stride-.5)*h/rows;
    double area(int a,int b,int c)=>((x(b)-x(a))*(y(c)-y(a))-(y(b)-y(a))*(x(c)-x(a))).abs();
    while(path.length>count){var best=1;var smallest=double.infinity;for(var i=1;i<path.length-1;i++){final a=area(path[i-1],path[i],path[i+1]);if(a<smallest){smallest=a;best=i;}}path.removeAt(best);}
    return [for(final i in path)...[x(i)/w,y(i)/h]];
  }
  static bool allowed(PuppetDocument doc,int part)=>doc.canWrapGrid613(part)&&PuppetGrid611.allowed(doc,part);
  /// Mesh refinement is optional and uses the same immutable document commit.
  static PuppetDocument create(PuppetDocument doc,int part,List<double> uv,{ContourGeometry634? mesh}){
    if(!allowed(doc,part)||uv.length<4||uv.length>16||uv.length.isOdd||uv.any((v)=>!v.isFinite||v<0||v>1))throw const FormatException('Skeleton: 未リグの矩形Partのみ対応');
    final v=doc.parts[part].vertices,local=<double>[];
    for(var i=0;i<uv.length;i+=2){local.addAll([v[0]+(v[4]-v[0])*uv[i],v[1]+(v[3]-v[1])*uv[i+1]]);}
    final base=mesh==null?doc:PuppetContour634.create(doc,part,mesh);
    return base.wrapPath616(part,uv.length~/2,localPoints636:local);
  }
  static (List<double>,ContourGeometry634?) plan(Uint8List rgba,int w,int h,int count,bool refine,int budget){
    final points=extract(rgba,w,h,count);
    return (points,refine?PuppetOptimum635.generate(rgba,w,h,12,budget:budget):null);
  }
}
