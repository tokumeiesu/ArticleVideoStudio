
import 'dart:math' as math;
import 'package:flutter/services.dart';

const double blenderViewportMin879=.05,blenderViewportMax879=8.0;

/// Blender default Keymap, non-camera view. Ctrl means the real Ctrl key on all OS.
String? blenderSceneAction842(LogicalKeyboardKey key,{bool ctrl=false,bool shift=false,bool alt=false,bool meta=false,bool editing=false}){
  if(meta)return null;
  if(alt&&shift&&!ctrl&&key==LogicalKeyboardKey.keyZ)return 'overlays';
  if(shift||alt)return null;
  if(ctrl)return {LogicalKeyboardKey.numpad1:'back',LogicalKeyboardKey.numpad3:'left',LogicalKeyboardKey.numpad7:'bottom',LogicalKeyboardKey.numpad2:'panDown',LogicalKeyboardKey.numpad4:'panLeft',LogicalKeyboardKey.numpad6:'panRight',LogicalKeyboardKey.numpad8:'panUp'}[key];
  return {LogicalKeyboardKey.numpad1:'front',LogicalKeyboardKey.numpad3:'right',LogicalKeyboardKey.numpad7:'top',
    LogicalKeyboardKey.numpad2:'orbitDown',LogicalKeyboardKey.numpad4:'orbitLeft',LogicalKeyboardKey.numpad6:'orbitRight',LogicalKeyboardKey.numpad8:'orbitUp',LogicalKeyboardKey.numpad9:'opposite',
    LogicalKeyboardKey.numpadAdd:'zoomIn',LogicalKeyboardKey.numpadSubtract:'zoomOut',LogicalKeyboardKey.home:'frameAll',LogicalKeyboardKey.tab:'mode',
    if(editing)...{LogicalKeyboardKey.digit1:'vertex',LogicalKeyboardKey.digit2:'edge',LogicalKeyboardKey.digit3:'face'}}[key];
}
({double yaw,double pitch,double zoom}) blenderSceneView842(String action,double yaw,double pitch,double zoom){
  final (y,p,z)=switch(action){
    'front'=>(0.0,0.0,zoom),'back'=>(180.0,0.0,zoom),'right'=>(90.0,0.0,zoom),'left'=>(-90.0,0.0,zoom),'top'=>(0.0,90.0,zoom),'bottom'=>(0.0,-90.0,zoom),
    'orbitDown'=>(yaw,pitch-15,zoom),'orbitUp'=>(yaw,pitch+15,zoom),'orbitLeft'=>(yaw-15,pitch,zoom),'orbitRight'=>(yaw+15,pitch,zoom),
    'opposite'=>(yaw+180,pitch,zoom),'zoomIn'=>(yaw,pitch,zoom*1.2),'zoomOut'=>(yaw,pitch,zoom/1.2),'frameAll'=>(yaw,pitch,1.0),_=>(yaw,pitch,zoom),
  };
  return (yaw:(y+180)%360-180,pitch:p.clamp(-90.0,90.0).toDouble(),zoom:z.clamp(blenderViewportMin879,blenderViewportMax879).toDouble());
}
double blenderSceneWheel842(double zoom,double dy)=> (zoom*math.pow(1.0015,-dy)).clamp(blenderViewportMin879,blenderViewportMax879).toDouble();

/// Shift-middle pan modifies the scene view center, not an object's transform.
List<double> blenderPanCenter842(double dx,double dy,double scale,double yaw,double pitch){
 if(!scale.isFinite||scale<=0)return [0,0,0];
 final a=yaw*math.pi/180,b=pitch*math.pi/180;
 final x=-dx/scale,y=dy/scale,z=-y*math.sin(b);
 return [x*math.cos(a)-z*math.sin(a),y*math.cos(b),x*math.sin(a)+z*math.cos(a)];
}
