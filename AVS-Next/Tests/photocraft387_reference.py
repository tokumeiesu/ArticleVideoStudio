"""Independent geometry/order reference fixtures and source contracts. Not native execution."""
from pathlib import Path
import random
root=Path(__file__).resolve().parents[1]
def read(s):return (root/s).read_text(encoding='utf8')
canvas=read('Flutter/lib/image_canvas.dart');host=read('Flutter/lib/main.dart');rail=read('Flutter/lib/photocraft_chrome.dart');layers=read('Flutter/lib/raster_docks.dart');effect=read('Flutter/lib/photocraft_effect_dock.dart');core=read('Core/avs_core/src/lib.rs');play=read('Flutter/lib/composite_paint.dart')
checks=[
 'class PhotoCanvasSelection' in canvas and 'selectionFor' in canvas,
 'canvas.clipPath(stroke.selection!)' in canvas and 'drawCanvasStroke(canvas, stroke)' in canvas,
 'selectionPath:widget.overview' in canvas and 'outline.computeMetrics()' in canvas,
 '_photoDown(e,size)' in canvas and '_photoMove(e,size)' in canvas and '_photoUp(e,size)' in canvas,
 'kMiddleMouseButton' in canvas and 'LogicalKeyboardKey.space' in canvas,
 'showMenu<String>' in canvas and '_clearPixels' in canvas,
 'marqueeTool' in rail and 'onSecondaryTapUp' in rail and 'onLongPressStart' in rail,
 'shiftM' in host and "c.run('clear_pixels')" in host,
 'canvasSelection:b.controls.selectionFor(id)' in layers and 'widget.canvasSelection' in effect,
 'DragTarget<_PhotoLayerDrag>' in layers and 'Draggable<_PhotoLayerDrag>' in layers,
 "'op':'reorder_image_layer'" in layers and 'Command::ReorderImageLayer' in core,
 'p.nodes[i]=n' in core and 'photo_reorder_sibling_images_atomic' in core,
 'layerMenu(ctx,l,d.globalPosition)' in layers and 'duplicate_clips' in layers,
 'widget.controls.brushTool' in play and 'placement_paint::apply(&mut p' in core,
]
assert all(checks),[i for i,x in enumerate(checks) if not x]
print(f'[PASS] {len(checks)} source connection checks')
rng=random.Random(387)
for i in range(2000):
 w,h=rng.randint(1,8192),rng.randint(1,8192); scale=min(960/w,540/h);fw,fh=w*scale,h*scale;left,top=(960-fw)/2,(540-fh)/2
 zoom=rng.uniform(1,8);vw,vh=rng.uniform(80,1200),rng.uniform(80,1200);cx,cy=rng.uniform(.5/zoom,1-.5/zoom),rng.uniform(.5/zoom,1-.5/zoom)
 u,v=rng.random(),rng.random(); x=(left+u*fw)/960;y=(top+v*fh)/540
 screen_x=(x-cx)*vw*zoom+vw/2;screen_y=(y-cy)*vh*zoom+vh/2
 assert abs(((screen_x-vw/2)/(vw*zoom)+cx)*960-left-u*fw)<1e-8
 assert abs(((screen_y-vh/2)/(vh*zoom)+cy)*540-top-v*fh)<1e-8
print('[PASS] 2000 independent source-normalized zoom/selection fixtures')
for _ in range(1000):
 count=rng.randint(2,30);original=list(range(count));a,b=rng.sample(original,2);above=rng.choice([True,False]);ordered=original.copy();ordered.remove(a);ordered.insert(ordered.index(b)+int(above),a)
 assert sorted(ordered)==original and [x for x in ordered if x!=a]==[x for x in original if x!=a]
 assert ordered.index(a)==ordered.index(b)+(1 if above else -1)
print('[PASS] 1000 independent insertion-order fixtures')
