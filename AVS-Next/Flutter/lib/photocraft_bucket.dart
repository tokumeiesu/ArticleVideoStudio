import 'dart:typed_data';

/// RGB8 classic paint bucket. Compare against the original seed, not the
/// previously visited pixel. Four-connected fill, optionally all matching pixels.
/// Input straight RGBA, output straight RGBA with source-over color.
Uint8List? photoBucket(Map<String,Object?> args){
  final src=args['pixels'] as Uint8List,w=args['width'] as int,h=args['height'] as int;
  final x=args['x'] as int,y=args['y'] as int,t=(args['tolerance'] as int).clamp(0,255);
  final color=args['rgba'] as List<int>,mask=args['mask'] as Uint8List?,n=w*h;
  if(w<=0||h<=0||n>32*1024*1024||src.length!=n*4||x<0||x>=w||y<0||y>=h||(mask!=null&&mask.length!=n)||color.length!=4)throw ArgumentError('Invalid bucket input');
  final seed=y*w+x,si=seed*4;
  bool matches(int i){if(mask!=null&&mask[i]==0)return false;final j=i*4;for(var k=0;k<4;k++){if((src[j+k]-src[si+k]).abs()>t)return false;}return true;}
  if(!matches(seed)||color[3]==0)return null;
  final out=Uint8List.fromList(src);var changed=false;
  void paint(int i){final j=i*4,a=color[3]/255,back=src[j+3]/255*(1-a),total=a+back;
    for(var k=0;k<3;k++){final v=((color[k]*a+src[j+k]*back)/total).round();if(v!=src[j+k])changed=true;out[j+k]=v;}
    final alpha=(total*255).round();if(alpha!=src[j+3])changed=true;out[j+3]=alpha;}
  if(args['contiguous']!=true){for(var i=0;i<n;i++){if(matches(i))paint(i);}}
  else{final seen=Uint8List(n),queue=Uint32List(n);var head=0,tail=0;
    void add(int i){if(seen[i]!=0)return;seen[i]=1;if(matches(i))queue[tail++]=i;}
    add(seed);while(head<tail){final i=queue[head++];paint(i);final px=i%w;if(px>0)add(i-1);if(px+1<w)add(i+1);if(i>=w)add(i-w);if(i+w<n)add(i+w);}}
  return changed?out:null;
}
