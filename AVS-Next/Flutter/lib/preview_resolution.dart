import 'dart:convert';

/// Playback-only quality controller. Hysteresis prevents reallocating GPU
/// canvases every frame; still renders and editing remain at the requested size.
class PreviewResolutionPolicy {
  int _tier=0,_slow=0,_fast=0;
  int get tier=>_tier;
  void reset(){_tier=0;_slow=0;_fast=0;}
  void observe(int elapsedMs){
    if(elapsedMs>=40){_slow++;_fast=0;}
    else if(elapsedMs<=18){_fast++;_slow=0;}
    else{_fast=0;_slow=0;}
    if(_slow>=3){if(_tier<2)_tier++;_slow=0;_fast=0;}
    if(_fast>=24){if(_tier>0)_tier--;_slow=0;_fast=0;}
  }
}

class PreviewSizedRequest {
  const PreviewSizedRequest(this.request,this.width,this.height,this.percent,this.adaptive);
  final String request;final int width,height,percent;final bool adaptive;
}
PreviewSizedRequest previewSizedRequest(String request,int width,int height,int tier){
  final data=jsonDecode(request) as Map<String,dynamic>;
  // The scene-only GPU path uses a fixed-size geometry contract. Never resize
  // it, a still/export, or an interactive modeling draft here.
  final adaptive=data['lookahead']==true&&data['scene']==null;
  final percent=adaptive?const [100,75,50][tier.clamp(0,2).toInt()]:100;
  if(percent==100)return PreviewSizedRequest(request,width,height,percent,adaptive);
  final w=(width*percent/100).round().clamp(1,width).toInt();
  final h=(height*percent/100).round().clamp(1,height).toInt();
  data['width']=w;data['height']=h;
  return PreviewSizedRequest(jsonEncode(data),w,h,percent,adaptive);
}
