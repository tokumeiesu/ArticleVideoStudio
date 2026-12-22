"""Independent stencil/alpha reference and static source connection checks.
Does not execute Dart or verify Flutter GPU pixel output."""
import io, tarfile, unittest, zipfile, sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
FILES=Path(sys.argv.pop(1)) if len(sys.argv)>1 else Path('/mnt/data')
def stencil(links):
    current=0 if any(mode==0 for mode,coverage in links) else 1
    for mode,coverage in links:
        if coverage:current=0 if mode else 1
    return current
class Test(unittest.TestCase):
    def test_stencil_order(self):
        self.assertEqual(stencil([(0,True),(1,True)]),0)
        self.assertEqual(stencil([(1,True),(0,True)]),1)
        self.assertEqual(stencil([(1,False)]),1)
        self.assertEqual(stencil([(0,False),(0,True)]),1)
        self.assertEqual(stencil([(0,False)]),0)
    def test_threshold_all_codes(self):
        for t in (0,.01,.1,.5,.9,.999,1):
            for a in range(256):
                self.assertEqual(max(0,min(255,255*(a-int(t*255)))),255 if a/255>t else 0)
    def test_wiring(self):
        l=ROOT/'Flutter/lib';c=(l/'puppet_composite615.dart').read_text();d=(l/'puppet_docks.dart').read_text();live=(l/'niji_live607.dart').read_text();doc=(l/'puppet_document.dart').read_text()
        for token in ['ui.BlendMode.dstIn','ui.BlendMode.dstOut','alphaThreshold(threshold(s.raw))','seen.add','source(doc,p,l)','changeLinks','masked_by','r.remove(\'avs_blend\')','doc.changed(index']:self.assertIn(token,c)
        for token in ['PuppetComposite615.draw','PuppetComposite615.issue','Mask Sources','DragTarget<int>','maskInspector615','Editor overlays must never enter']:self.assertIn(token,d)
        self.assertIn('PuppetComposite615.issue(doc,p)',live);self.assertIn('!puppetNormalBlend614(p.raw)',live);self.assertIn('paintPuppetLive607',live);self.assertIn("raw['type']=='Mask'&&uv.isEmpty",doc)
    def test_upstream(self):
        with zipfile.ZipFile(FILES/'nijiexpose-main.zip') as z:
            mask=z.read('nijiexpose-main/native/port/nijimi/opengl/mask.cpp').decode();self.assertIn('glClearStencil(useStencil ? 0 : 1)',mask);self.assertIn('packet.isDodge ? 0 : 1',mask)
            self.assertIn('albedo.a <= pc.screenEmission.a',z.read('nijiexpose-main/native/src/render/vulkan/shaders/part_mask.frag').decode())
            with tarfile.open(fileobj=io.BytesIO(z.read('nijiexpose-main/vendor/nicxlive.tar.gz')),mode='r:gz') as t:
                name=next(n for n in t.getnames() if n.endswith('/core/nodes/part.cpp'));p=t.extractfile(name).read().decode()
                for token in ['putKey("masks")','putKey("source")','putKey("mode")','get_child_optional("masked_by")','emitter.applyMask(maskPtr, m.mode == MaskingMode::DodgeMask)']:self.assertIn(token,p)
        with zipfile.ZipFile(FILES/'nijigenerate-main.zip') as z:
            p=z.read('nijigenerate-main/source/nijigenerate/panels/inspector/part.d').decode()
            for token in ['Blending','Threshold','Mask Sources','(Drag a Part or Mask Here)','NodeMaskCommand.ChangeMaskMode','NodeMaskCommand.RemoveMask']:self.assertIn(token,p)
        with zipfile.ZipFile(FILES/'inochi2d-main.zip') as z:
            p=z.read('inochi2d-main/source/inochi2d/core/render/state.d').decode()
            for token in ['normal = 0x00','multiply = 0x01','screen = 0x02','mask = 0','dodge = 1']:self.assertIn(token,p)
if __name__=='__main__':unittest.main(verbosity=2)
