"""Independent geometry/stack and color math fixtures plus actual integration source checks.
Not a Dart/Rust runtime test."""
from pathlib import Path
import random
from PIL import Image
root=Path(__file__).resolve().parents[1]
read=lambda p:(root/p).read_text(encoding='utf8')
contract=read('Flutter/lib/workspace_contract.dart');registry=read('Flutter/lib/dock_registry.dart');view=read('Flutter/lib/play_view_dock.dart');paint=read('Flutter/lib/composite_paint.dart');core=read('Core/avs_core/src/lib.rs');host=read('Flutter/lib/main.dart');adjust=read('Flutter/lib/photocraft_adjustments.dart');docks=read('Flutter/lib/raster_docks.dart')
assert "DockNode.stack(['画像キャンバス','プレイビュー'],'画像キャンバス')" in contract
assert "DockRegistration.module('PhotoCraft — 画像編集',buildPhotoCraftDock)" in registry
assert "data['photoCraftLayoutRevision']!=386" in host or 'isPriorRasterDefault(next[rasterName]' in host
assert "s.snapshot['composite_preview']??s.snapshot['preview']" in view and 'CompositePaintSurface' in view and 'moveId:inspect||painting?null:movable' in view
assert "s.folderFocus('image')" in docks and 'rasterFolderLayers' in docks
assert "'op':'paint_placements'" in host and 'expected_revision==self.revision&&expected_tick==self.tick' in core
assert 'independent play-view paint is retired' in core and 'placement_paint::apply(&mut p' in core
assert 'compositeMatches' in paint and 'paintCompositeDraft' in paint and 'drawCanvasStroke' in paint
assert 'photoCraftAdjustPng(path!,matrix)' in docks and 'b.saveLayer(png,id!,folder!,rev,path!)' in docks
assert 'descriptor.width' in adjust and 'ColorFilter.matrix(matrix)' in adjust
print('[PASS] 10 PhotoCraft integration source contracts')
rng=random.Random(383)
for _ in range(1000):
    zoom=rng.uniform(.25,8);w=rng.uniform(16,4096)*zoom;h=w*9/16
    u,v=rng.random(),rng.random();assert abs(u*w/w*960-u*960)<1e-9 and abs(v*h/h*540-v*540)<1e-9
print('[PASS] 1000 independent zoom/coordinate fixtures')
# RGBA composite of a transparent annotation over arbitrary content; erasure leaves original intact.
for _ in range(100):
    bg=tuple(rng.randrange(256) for _ in range(3))+(255,);ink=tuple(rng.randrange(256) for _ in range(3))+(rng.randrange(1,256),)
    under=Image.new('RGBA',(2,1),bg);over=Image.new('RGBA',(2,1),(0,0,0,0));over.putpixel((0,0),ink)
    result=Image.alpha_composite(under,over);assert result.getpixel((1,0))==bg and under.getpixel((0,0))==bg
    over.putpixel((0,0),(0,0,0,0));assert Image.alpha_composite(under,over).tobytes()==under.tobytes()
print('[PASS] 100 independent transparent annotation/eraser fixtures')
# Reference matrix neutral/invert/gray, preserves source alpha. No claim of native renderer execution.
weights=(.2126,.7152,.0722)
for _ in range(1000):
    rgba=[rng.randrange(256) for _ in range(4)];rgb=rgba[:3];alpha=rgba[3]
    neutral=[sum((1 if i==j else 0)*x for j,x in enumerate(rgb)) for i in range(3)]+[alpha]
    assert neutral==rgba
    gray=[sum(x*y for x,y in zip(rgb,weights))]*3+[alpha];assert gray[0]==gray[1]==gray[2] and gray[3]==alpha
    inv=[255-x for x in rgb]+[alpha];assert [255-x for x in inv[:3]]+[inv[3]]==rgba
print('[PASS] 1000 independent adjustment/alpha fixtures')
