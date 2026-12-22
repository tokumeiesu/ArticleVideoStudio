import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:avs_next/vector_editor.dart';
import 'package:avs_next/preview_geometry.dart';
void main(){
  final rect=VectorShape('rectangle',0,0,.5,.5,const [255,0,0,255]);
  final ellipse=VectorShape('ellipse',.25,.25,.5,.5,const [0,0,255,128]);
  test('roundtrip, real shape hit and SVG output',(){final d=VectorDocument([rect,ellipse]);final again=VectorDocument.parse(d.toJson());expect(again.toJson(),d.toJson());expect(d.hit(const Offset(.4,.4)),1);expect(d.hit(const Offset(.26,.26)),0);expect(d.hit(const Offset(.95,.95)),isNull);expect(d.toSvg(),contains('<ellipse'));expect(d.toSvg(),contains('fill="#ff0000"'));});
  test('movement clamps bounds and invalid document rejected',(){final s=rect.edit(x:2,y:-1);expect(s.x,.5);expect(s.y,0);expect(()=>VectorDocument.parse({'schema':2,'shapes':[]}),throwsFormatException);expect(()=>VectorShape.parse({...rect.toJson(),'w':2}),throwsFormatException);});
  test('native vector preview dimensions accepted without video time',(){expect(PreviewGeometry.sourceSize({'kind':'vector','source_size':[960,540]}),const Size(960,540));expect(PreviewGeometry.sourceSize({'kind':'image','source_size':[960,540]}),isNull);});
  test('Bezier roundtrip, stroke hit, control point edit and SVG',(){
    final shape=VectorShape('bezier',.25,.25,.5,.5,const [255,0,0,128],points:const [Offset(0,.5),Offset(.33,.5),Offset(.67,.5),Offset(1,.5)],stroke:12);
    final doc=VectorDocument([shape]);final restored=VectorDocument.parse(doc.toJson());expect(restored.toJson(),doc.toJson());
    expect(restored.hit(const Offset(.5,.5)),0);expect(restored.hit(const Offset(.5,.55)),isNull);expect(restored.hit(const Offset(.247,.5)),0);
    expect(shape.curveSamples().length,33);expect(shape.curveSamples().first,const Offset(.25,.5));expect(shape.curveSamples().last,const Offset(.75,.5));
    expect(doc.toSvg(),contains('stroke-width="12.0"'));expect(doc.toSvg(),contains(' C '));expect(doc.toSvg(),contains('fill="none"'));
    final moved=shape.edit(points:const [Offset(0,.5),Offset(.33,0),Offset(.67,0),Offset(1,.5)]);expect(moved.curveSamples()[16].dy,lessThan(.5));expect(shape.points![1].dy,.5);
    expect(()=>VectorShape.parse({...shape.toJson(),'stroke':65}),throwsFormatException);expect(()=>VectorShape.parse({...shape.toJson(),'points':[[0,0]]}),throwsFormatException);
  });
}
