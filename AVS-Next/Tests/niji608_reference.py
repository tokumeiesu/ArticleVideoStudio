"""Static/source contract and independent reference tests, not Flutter execution."""
from pathlib import Path
import unittest,zipfile,sys
ROOT=Path(__file__).resolve().parents[1]
UPSTREAM=sys.argv.pop(1) if len(sys.argv)>1 and sys.argv[1].endswith('.zip') else None

def resolve(nodes,assets,selection,prior):
    by={n['id']:n for n in nodes}
    def folder(id):return id in by and by[id].get('asset') is None
    def inside(id,ancestor):
        seen=set();id=by[id].get('parent')
        while id is not None and id not in seen:
            if id==ancestor:return True
            seen.add(id);id=by.get(id,{}).get('parent')
        return False
    if len(selection)==1:
        id=selection[0];n=by.get(id,{})
        if folder(id):return id
        if n and any(a['id']==n.get('asset') and a['kind']=='puppet' for a in assets):
            if folder(prior) and inside(id,prior):return prior
            if folder(n.get('parent')):return n['parent']
    if folder(prior):return prior
    fs=[n['id'] for n in nodes if folder(n['id'])]
    return fs[0] if len(fs)==1 else None

class Test(unittest.TestCase):
    def test_folder_reference(self):
        ns=[{'id':'a'},{'id':'b'},{'id':'sub','parent':'a'},{'id':'p','asset':'m','parent':'sub'},{'id':'i','asset':'img','parent':'b'}];assets=[{'id':'m','kind':'puppet'},{'id':'img','kind':'image'}]
        for selection,prior,want in [([],None,None),(['b'],'a','b'),(['p'],None,'sub'),(['p'],'a','a'),(['i'],'a','a'),(['a','b'],None,None),([], 'b','b'),([], 'missing',None)]:self.assertEqual(resolve(ns,assets,selection,prior),want)
        self.assertEqual(resolve(ns[:1],assets,[],None),'a');self.assertIsNone(resolve([],assets,[],'a'))
    def test_wiring(self):
        lib=ROOT/'Flutter/lib';p=(lib/'puppet_docks.dart').read_text();editor=p[p.index('class _PuppetModeling606State'):]
        self.assertNotIn('対象フォルダーを選択',editor);self.assertNotIn('helper.choose(',editor)
        for token in ["panel('Resources'",'empty608(s,folder)','resolvePuppetFolder608','inspectorOpen','onHorizontalDragUpdate','addParameter608','hitPuppetPart608','framing:doc','s.select(data.id,false)','importImage(s,image,model,folder)','s.puppet!.save(']:self.assertIn(token,editor if token!='hitPuppetPart608' else p)
        main=(lib/'main.dart').read_text();self.assertEqual(main.count("resolvePuppetFolder608(nodes,assets,selection,session!.focus.folder('puppet'))==folder"),3)
        self.assertIn('isStockPuppetGrid608',main)
        d=(lib/'puppet_document.dart').read_text();self.assertIn("scan(root['groups'])",d);self.assertIn("'axis_points':[points,xy?List<double>.of(points):<double>[0]]",d)
    def test_upstream_source(self):
        if not UPSTREAM:self.skipTest('provide original nijigenerate source ZIP')
        with zipfile.ZipFile(UPSTREAM) as z:
            def read(name):return z.read('nijigenerate-main/source/nijigenerate/'+name).decode()
            for path,tokens in {'panels/resource.d':['ResourcePanel','IconTreeOutput','ViewOutput','nextInHorizontal','AddResource','New Parameter'],'widgets/output.d':['class IconTreeOutput','class ViewOutput','drawParameter','nextInHorizontal'],'panels/inspector/node.d':['Rotation','Scale','rotationDegrees'],'panels/inspector/part.d':['Albedo','Emissive','Bumpmap'],'commands/parameter/param.d':['Add1DParameterCommand','Add2DParameterCommand','insertAxisPoint(0, 0.5)'],'ext/param.d':['groupUUID','parentUUID']}.items():
                data=read(path)
                for token in tokens:self.assertIn(token,data,path)
if __name__=='__main__':unittest.main(verbosity=2)
