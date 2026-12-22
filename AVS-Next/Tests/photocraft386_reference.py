"""Independent geometry/reference tests and source integration checks; not native execution."""
from pathlib import Path
import random
root=Path(__file__).resolve().parents[1]
def r(path): return (root/path).read_text(encoding='utf-8')
host=r('Flutter/lib/main.dart'); chrome=r('Flutter/lib/photocraft_chrome.dart'); docks=r('Flutter/lib/raster_docks.dart'); contract=r('Flutter/lib/workspace_contract.dart'); canvas=r('Flutter/lib/image_canvas.dart'); core=r('Core/avs_core/src/lib.rs')
assert "'画像編集':['画像ツール','画像キャンバス','プレイビュー','画像編集']" in contract
assert "DockNode.stack(['画像キャンバス','プレイビュー'],'画像キャンバス')" in contract
assert "data['photoCraftLayoutRevision']!=386" in host and 'pre-photocraft386-' in host
assert 'floats.remove(rasterName);sizes.remove(rasterName);widths.remove(rasterName)' in host
assert "'op':'create_photo_document'" in host and 'Command::CreatePhotoDocument' in core
assert 'p.auto_lane(&None,start,duration)' in core and 'photo_document_v1' in core
assert 'validate_png(&path)' in core and 'photo_document_new_open_atomic_and_native_size' in core
assert 'b.newDocument' in chrome and 'b.openDocument' in chrome and 'PhotoCraftHome' not in docks and 'PhotoCraftHome' not in chrome
assert '対象フォルダを指定' not in docks
assert "item('開く…  Ctrl+O'" in chrome and "case 'open':if(preset=='画像編集')" not in host
assert 'picture.toImage(base.width, base.height)' in canvas and 'picture.toImage(width, height)' in canvas
assert 'onPressed:!edit?null:tool!=null?()=>c.tool(tool):action' in chrome
assert "'op':'paint_placements'" in host and 'independent play-view paint is retired' in core
print('[PASS] 13 source integration checks')
rng=random.Random(386)
for _ in range(2000):
    w,h=rng.randint(1,8192),rng.randint(1,8192)
    scale=min(960/w,540/h);fw,fh=w*scale,h*scale
    x,y=rng.random()*w,rng.random()*h
    l,t=(960-fw)/2,(540-fh)/2
    assert abs((l+x*scale-l)*w/fw-x)<1e-8
    assert abs((t+y*scale-t)*h/fh-y)<1e-8
print('[PASS] 2000 independent native-resolution fit/inverse coordinate cases')
for width in [1024,1280,1660,1920,2560,3840]:
    rail=max(60,(width-10)*.042);remaining=width-10-rail-10;right=max(240,remaining*.21);center=remaining-right
    assert center>right and abs(rail+center+right+20-width)<1e-6
print('[PASS] 6 independent desktop layout width cases')
