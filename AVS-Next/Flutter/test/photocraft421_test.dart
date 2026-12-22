import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/image_canvas.dart';
import 'package:avs_next/photo_layer_transform.dart';

void main(){
  test('style preview is scoped to exact placement, source, revision and project',(){
    final c=RasterControls(),owner=Object(),other=Object(),png=Uint8List.fromList([1,2,3]);
    final frame=PhotoStylePreview421(owner,'a','same.png',12,c.projectEpoch,png);
    c.setStylePreview421(frame);
    expect(c.stylePreview421('a','same.png',12),same(frame));
    expect(c.stylePreview421('b','same.png',12),isNull);
    expect(c.stylePreview421('a','different.png',12),isNull);
    expect(c.stylePreview421('a','same.png',13),isNull);
    c.clearStylePreview421(other);
    expect(c.stylePreview421('a','same.png',12),same(frame));
    final newer=PhotoStylePreview421(other,'a','same.png',12,c.projectEpoch,png);
    c.setStylePreview421(newer);c.clearStylePreview421(owner);
    expect(c.stylePreview421('a','same.png',12),same(newer));
    c.publish(owner,{},inProgress:true);
    expect(c.stylePreview421('a','same.png',12),isNull);
    c.clearStylePreview421(other);c.detach(owner);
    expect(c.stylePreview421('a','same.png',12),isNull);
    c.setStylePreview421(frame);c.resetProject();c.setStylePreview421(frame);
    expect(c.stylePreview421('a','same.png',12),isNull);
    c.dispose();
  });
  test('preview substitution preserves placement geometry and clipping',(){
    const transform=PhotoLayerTransform(x:.2,y:-.1,sx:1.5,sy:.8,rotation:35);
    const old=CanvasLayer('a','same.png',opacity:.6,blend:'multiply',transform:transform,transformable:true,groupScopes:[('folder',.8),('base',1.0)],clipped:true);
    const sibling=CanvasLayer('b','same.png');
    final bounds=canvasImageRect(3000,1701),draft=photoStyleLayer421(old,'draft:a',bounds);
    expect(draft.id,old.id);expect(draft.path,'draft:a');expect(draft.opacity,old.opacity);
    expect(draft.blend,old.blend);expect(draft.transform,old.transform);expect(draft.transformable,old.transformable);
    expect(draft.groupScopes,old.groupScopes);expect(draft.clipped,true);expect(draft.previewBounds421,bounds);
    expect(old.path,sibling.path);expect(sibling.previewBounds421,isNull);
  });
}
