import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

// Deterministic RGB foreground selection. Edges estimate the background;
// keep the largest foreground-connected component and trace its outline.
List<Offset> photoSubjectOutline930(Uint8List data,int w,int h,{int tolerance=55}){
 if(w<4||h<4||w>192||h>192||data.length!=w*h*4||tolerance<5||tolerance>220)return const [];
 final edges=<int>[for(var x=0;x<w;x++)... [x,(h-1)*w+x],for(var y=1;y<h-1;y++)... [y*w,y*w+w-1]];
 final bins=List.generate(3,(_)=><int>[]);
 for(final i in edges){if(data[i*4+3]<16)continue;for(var c=0;c<3;c++){bins[c].add(data[i*4+c]);}}
 final transparentBackground=bins.first.length*2<edges.length;
 final median=[for(final v in bins)if(v.isEmpty)0 else (v..sort())[v.length~/2]];
 // Refuse heterogeneous edges: without a stable boundary, a guess is misleading.
 var coherent=0;
 int difference(int i)=>[for(var c=0;c<3;c++)(data[i*4+c]-median[c]).abs()].reduce(math.max);
 for(final p in edges){if(transparentBackground?data[p*4+3]<32:data[p*4+3]>=16&&difference(p)<=tolerance)coherent++;}
 if(coherent<edges.length*.68)return const [];
 final mask=Uint8List(w*h);
 for(var p=0;p<mask.length;p++){if(data[p*4+3]>=32&&(transparentBackground||difference(p)>tolerance))mask[p]=1;}
 var best=<int>[];
 for(var p=0;p<mask.length;p++){
  if(mask[p]!=1)continue;
  final group=<int>[p];mask[p]=2;
  void push(int k){if(mask[k]==1){mask[k]=2;group.add(k);}}
  for(var i=0;i<group.length;i++){
   final px=group[i],x=px%w,y=px~/w;
   if(x>0)push(px-1);if(x+1<w)push(px+1);if(y>0)push(px-w);if(y+1<h)push(px+w);
  }
  if(group.length>best.length)best=group;
 }
 if(best.length<math.max(8,w*h~/100)||best.length>w*h*.92)return const [];
 final part=Uint8List(w*h);for(final k in best){part[k]=1;}
 final stride=w+1,next=<int,List<int>>{};
 void edge(int a,int b)=>next.putIfAbsent(a,()=>[]).add(b);
 for(final i in best){
   final x=i%w,y=i~/w,t=y*stride+x;
   if(y==0||part[i-w]==0)edge(t,t+1);
   if(x==w-1||part[i+1]==0)edge(t+1,t+stride+1);
   if(y==h-1||part[i+w]==0)edge(t+stride+1,t+stride);
   if(x==0||part[i-1]==0)edge(t+stride,t);
 }
 List<int> outer=[];var areaBest=0;
 while(next.isNotEmpty){
   final start=next.keys.first;var node=start;final loop=<int>[];
   do {
     loop.add(node);final from=node,v=next[from];if(v==null)break;
     node=v.removeLast();if(v.isEmpty)next.remove(from);
   }while(node!=start);
   if(node!=start||loop.length<4)continue;
   var area=0;for(var i=0;i<loop.length;i++){
     final a=loop[i],b=loop[(i+1)%loop.length];area+=(a%stride)*(b~/stride)-(b%stride)*(a~/stride);
   }
   if(area>areaBest){areaBest=area;outer=loop;}
 }
 if(outer.length<4)return const [];
 final corners=<int>[];
 for(var i=0;i<outer.length;i++){
   final a=outer[(i-1+outer.length)%outer.length],b=outer[i],c=outer[(i+1)%outer.length];
   if(b-a!=c-b)corners.add(b);
 }
 final count=math.min(corners.length,256);
 return [for(var i=0;i<count;i++)Offset((corners[i*corners.length~/count]%stride)/w,(corners[i*corners.length~/count]~/stride)/h)];
}
