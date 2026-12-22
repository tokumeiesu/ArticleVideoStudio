import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import '../lib/vector_editor.dart';
import '../lib/deck_shapes564.dart';
import '../lib/deck_render560.dart';
import '../lib/deck_import560.dart';
void main(){
 test('108 named slide silhouettes are editable AVSV; presets map to them',(){final names=deckShapeGroups564.values.expand((x)=>x).toSet();expect(names.length,108);expect(names,deckShapeKinds562.toSet());for(final k in ['rounded_rectangle','heart','frame','flowchart_document','quad_arrow','wave']){final d=VectorDocument.parse(nativeDeckVector561({'kind':'shape','shape':k}));expect(d.shapes.single.kind,k);expect(d.toSvg(),contains('<polygon'));}expect(deckPptShapes562['roundRect'],'rounded_rectangle');});
 test('adjustment delta follows local axis and remains in supported range',(){expect(vectorAdjustmentDelta573('right_arrow',.5,const Offset(0,-.1)),closeTo(.7,1e-9));expect(vectorAdjustmentDelta573('up_arrow',.5,const Offset(.1,0)),closeTo(.7,1e-9));expect(vectorAdjustmentDelta573('elbow_connector',.3,const Offset(.2,0)),.5);expect(vectorAdjustmentDelta573('arrow_connector',.3,const Offset(0,-2)),.58);expect(vectorAdjustmentPoint573('down_arrow',.5),const Offset(.75,.22));});
}
