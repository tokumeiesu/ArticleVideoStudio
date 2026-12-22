"""Independent tree projections and source wiring, not Flutter execution."""
from pathlib import Path
import random, unittest
ROOT=Path(__file__).resolve().parents[1]

def projection(nodes, collapsed, query, reverse=False):
    children={}
    for i,(parent,_) in enumerate(nodes):children.setdefault(parent,[]).append(i)
    query=query.strip().lower(); admitted=set()
    if query:
        for i in reversed(range(len(nodes))):
            p,n=nodes[i]
            if query in n.lower() or i in admitted:
                admitted.add(i)
                if p is not None:admitted.add(p)
    out=[]
    def visit(p):
        for i in children.get(p,[])[::(-1 if reverse else 1)]:
            if query and i not in admitted:continue
            out.append(i)
            if query or i not in collapsed:visit(i)
    visit(None);return out

def oracle(nodes,collapsed,query,reverse):
    query=query.strip().lower(); paths=[]
    for i,(parent,name) in enumerate(nodes):
        path=[i]
        while parent is not None:
            path.insert(0,parent);parent=nodes[parent][0]
        paths.append(tuple(path))
    if query:
        keep={j for i,(_,name) in enumerate(nodes) if query in name.lower() for j in paths[i]}
    else:keep={i for i,path in enumerate(paths) if not (set(path[:-1]) & collapsed)}
    return sorted(keep,key=lambda i:tuple(-j if reverse else j for j in paths[i]))

class Test(unittest.TestCase):
    def test_examples(self):
        n=[(None,'Root'),(0,'Face'),(1,'Eye Left'),(1,'Eye Right'),(0,'Body'),(4,'Arm')]
        self.assertEqual(projection(n,{1},' EYE '),[0,1,2,3])
        self.assertEqual(projection(n,{1},''),[0,1,4,5])
        self.assertEqual(projection(n,set(),'',True),[0,4,5,1,3,2])
        self.assertEqual(projection(n,set(),'Face'),[0,1])
        self.assertEqual(projection(n,set(),'missing'),[])
    def test_randomized(self):
        r=random.Random(731)
        for _ in range(512):
            raw=[[] for _ in range(r.randint(1,128))]
            for i in range(1,len(raw)):raw[r.randrange(i)].append(i)
            nodes=[]
            def walk(i,p):
                at=len(nodes);nodes.append((p,r.choice(['Face','Eye','Body','Arm'])))
                for j in raw[i]:walk(j,at)
            walk(0,None);collapsed={i for i in range(len(nodes)) if r.random()<.25}
            for q in ('','eye','missing','BODY'):
                for rev in (False,True):self.assertEqual(projection(nodes,collapsed,q,rev),oracle(nodes,collapsed,q,rev))
    def test_source(self):
        lib=ROOT/'Flutter/lib';d=(lib/'puppet_docks.dart').read_text();t=(lib/'puppet_node_tree731.dart').read_text()
        for x in ('PuppetNodeTree731.rows(doc,collapsed,query,reverse:reverseNodes731)', 'follow:followNodes731', '!filtering731&&!reverseNodes731', 'NijiViewportControls670.focusMatrix674', 'nodeFilter731.dispose()', 'nodeFilter731.clear()', 'nodeRows731.isEmpty'):
            self.assertIn(x,d)
        for x in ('parts.reversed','admitted.add(p.parent!)','siblings.reversed','itemExtent: NijiNodeList731.rowExtent','scroll.jumpTo(target)','p.viewportDimension * .25','if (!mounted || !widget.follow || !scroll.hasClients)'):
            self.assertIn(x,t)
        self.assertNotIn('doc.changed(',t);self.assertNotIn('doc.editRoot(',t)
if __name__=='__main__':unittest.main(verbosity=2)
