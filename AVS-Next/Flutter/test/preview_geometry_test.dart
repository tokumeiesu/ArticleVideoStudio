import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:avs_next/preview_geometry.dart';
void main(){
  final t={'x':0.0,'y':0.0,'scale':1.0,'rotation':0.0,'opacity':1.0};
  test('fit and eight handles use image aspect ratio',(){
    final g=PreviewGeometry(const Size(400,300),const Size(200,100),t);
    expect(g.fitted,const Size(400,200));expect(g.center,const Offset(200,150));
    expect(g.handle(const Offset(-1,-1)),const Offset(0,50));expect(g.handle(const Offset(1,1)),const Offset(400,250));
    expect(PreviewGeometry.directions.length,8);
    expect(g.resized(const Offset(1,0),const Offset(100,0)),1.5);
    expect(g.resized(const Offset(-1,0),const Offset(1000,0)),.05);
  });
  test('rotated handle coordinates and rotation gesture',(){
    final g=PreviewGeometry(const Size(400,300),const Size(200,100),{...t,'rotation':90.0});
    expect(g.handle(const Offset(1,0)).dx,closeTo(200,1e-8));
    expect(g.handle(const Offset(1,0)).dy,closeTo(350,1e-8));
    expect(g.resized(const Offset(1,0),const Offset(0,100)),closeTo(1.5,1e-8));
    final h=PreviewGeometry(const Size(400,300),const Size(200,100),t);
    expect(h.rotated(const Offset(200,50),const Offset(300,150)),closeTo(90,1e-8));
  });
  test('independent side handles, ratio-preserving corners, rotated axes and hit bounds',(){
    const viewport=Size(400,300),image=Size(200,100);
    final g=PreviewGeometry(viewport,image,{...t,'scale_x':.5,'scale_y':1.5});
    expect(g.handle(const Offset(1,1)),const Offset(300,300));
    expect(g.contains(const Offset(350,150)),false);
    expect(g.resizedAxes(const Offset(1,0),const Offset(100,0)),(1.0,1.5));
    expect(g.resizedAxes(const Offset(0,-1),const Offset(0,50)),(.5,1.0));
    expect(g.resizedAxes(const Offset(1,1),const Offset(50,75)),(.75,2.25));
    final h=PreviewGeometry(viewport,image,{...t,'rotation':90.0,'scale_x':.5,'scale_y':1.5});
    final axes=h.resizedAxes(const Offset(1,0),const Offset(0,100));
    expect(axes.$1,closeTo(1,1e-9));expect(axes.$2,1.5);
    final limited=g.resizedAxes(const Offset(1,1),const Offset(1e6,1e6));
    expect(limited.$2,16);expect(limited.$1,closeTo(16/3,1e-9));
  });
  test('AVI metadata and mixed video/image hit order',(){
    final video={'id':'video','path':'v.avi','source_time':[0,30],'source_size':[32,24],'transform':t};
    expect(PreviewGeometry.sourceSize(video),const Size(32,24));
    expect(PreviewGeometry.sourceSize({...video,'source_size':[0,24]}),isNull);
    expect(PreviewGeometry.sourceSize({...video,'source_size':[32,1025]}),isNull);
    expect(PreviewGeometry.sourceSize({...video,'source_time':null}),isNull);
    final visuals=[{'id':'image','path':'a','transform':t},video];
    expect(PreviewGeometry.topmost(visuals,{'a':const Size(200,100),'v.avi':const Size(32,24)},const Size(400,300),const Offset(200,150)),'video');
  });
  test('rotated bounds and frontmost selection',(){
    const viewport=Size(400,300),image=Size(200,100);
    final g=PreviewGeometry(viewport,image,{...t,'rotation':90.0});
    expect(g.contains(const Offset(200,10)),true);
    expect(g.contains(const Offset(350,150)),false);
    final visuals=<Map<String,dynamic>>[{'id':'back','path':'a','transform':t},{'id':'front','path':'a','transform':{...t,'rotation':90.0}}];
    expect(PreviewGeometry.topmost(visuals,{'a':image},viewport,const Offset(200,150)),'front');
    expect(PreviewGeometry.topmost(visuals,{'a':image},viewport,const Offset(350,150)),'back');
    expect(PreviewGeometry.topmost(visuals,{'a':image},viewport,const Offset(390,290)),isNull);
    visuals[1]['transform']={...t,'opacity':0.0};
    expect(PreviewGeometry.topmost(visuals,{'a':image},viewport,const Offset(200,150)),'back');
  });
}
