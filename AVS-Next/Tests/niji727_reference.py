"""Independent triangle partition/PMDD packet reference; no Flutter or GPU execution."""
import math, random, unittest, struct
from pathlib import Path
from niji725_reference import pack as pack_pair, unpack as unpack_pair
from niji726_reference import pack as pack_triple, address, decode
from niji668_reference import f
ROOT=Path(__file__).resolve().parents[1]

def split(indices, limit, max_draws):
    if not indices or len(indices)%3 or limit<3 or max_draws<1 or min(indices)<0:return None
    batches=[];batch=[];seen=set()
    for j in range(0,len(indices),3):
        tri=indices[j:j+3]
        if len(seen|set(tri))>limit:
            batches.append(batch)
            if len(batches)>=max_draws:return None
            batch=[];seen=set()
        batch+=tri;seen.update(tri)
    return batches+[batch]

def bits(xs):return struct.pack('<'+'f'*len(xs),*xs)
class Tests(unittest.TestCase):
    def test_partition_preserves_triangles_and_bounds(self):
        rng=random.Random(727);cases=0;triangles=0
        for cap in (76,153):
            fan=[v for i in range(1,1999) for v in (0,i,i+1)]
            result=split(fan,cap,32);self.assertIsNotNone(result)
            print('2000-vertex fan',cap,'compact vertex limit,',len(result),'draws')
            for idx in [fan,[0,0,0]]+[[rng.randrange(n) for _ in range(3*rng.randrange(1,250))] for n in (3,75,76,77,152,153,154,300,2000) for _ in range(30)]:
                chunks=split(idx,cap,256)
                self.assertEqual([i for c in chunks for i in c],idx)
                self.assertTrue(all(len(c)%3==0 and 1<=len(set(c))<=cap for c in chunks))
                # Exactly reconstruct local compact vertex IDs for each packet.
                for c in chunks:
                    ids=list(dict.fromkeys(c));lookup={v:j for j,v in enumerate(ids)}
                    self.assertEqual([ids[lookup[v]] for v in c],c)
                self.assertIsNone(split(idx,cap,len(chunks)-1))
                cases+=1;triangles+=len(idx)//3
        for bad in ([],[0,1],[0,1,-1]):self.assertIsNone(split(bad,76,32))
        print('partition cases',cases,'triangles',triangles)
    def test_shared_vertex_records_across_packets(self):
        rng=random.Random(72701);total=0;repeated=0
        for cap in (76,153):
            for _ in range(12):
                n=2000;fan=[v for i in range(1,n-1) for v in (0,i,i+1)]
                controls=[[(0.,0.),(1.,.15)],[(0.,0.),(1.,-.1)],[(0.,0.),(1.,.2)]]
                maps=[[.8,0.,.05,0.,.8,.02]]*2
                # Model-wide normalization (not individual packet bounds).
                anchors=[(rng.uniform(-4,4),rng.uniform(-3,3)) for _ in range(n)]
                norm=max(1.,max(abs(x) for a in anchors for x in a))
                rec=[]
                for x,y in anchors:
                    ang=rng.uniform(-3,3);u=(math.cos(ang),math.sin(ang))
                    rec.append([rng.random(),x/norm,y/norm,*u,rng.random(),y/norm,x/norm,*u])
                inputs=[(rng.random(),rng.uniform(-.1,.1),rng.uniform(.45,.55)) for _ in range(n)]
                seen={}
                for c in split(fan,cap,32):
                    ids=list(dict.fromkeys(c));rows=[rec[i] for i in ids]
                    if cap==76:
                        packed=pack_triple(controls,maps,rows)
                        for j,i in enumerate(ids):
                            values=[packed[b][a] for b,a in (address(j,k) for k in range(10))]
                            out=decode(packed,[2,2,2],[False]*3,j,tuple(map(f,inputs[i])))
                            self.assertEqual(bits(values),bits(rec[i]));k=bits([*values,*out]);total+=1
                            if i in seen:self.assertEqual(seen[i],k);repeated+=1
                            seen[i]=k
                    else:
                        packed=pack_pair([r[:5] for r in rows])
                        for j,i in enumerate(ids):
                            values=unpack_pair(packed,j);self.assertEqual(bits(values),bits(rec[i][:5]));k=bits(values);total+=1
                            if i in seen:self.assertEqual(seen[i],k);repeated+=1
                            seen[i]=k
                self.assertEqual(len(seen),n)
        print('packet records',total,'duplicated boundary records',repeated)
    def test_wiring_and_composition_guard(self):
        lib=ROOT/'Flutter/lib';a=(lib/'puppet_affine659.dart').read_text();p=(lib/'puppet_mesh653.dart').read_text();n=(lib/'puppet_path_nested671.dart').read_text();c=(lib/'puppet_gpu_memo709.dart').read_text()
        for token in ('result.length==groups.length','sharedNorms727:norms','_pathNorms727(stages,rest,unique)','seen.length+added>limit','unique.length>2000','pathTriple726(candidate','pathPair724(candidate'):self.assertIn(token,a)
        for token in ('PuppetComposite615.blendId(p.raw)==0','PuppetComposite615.links(p.raw).isEmpty','256-result.length-(parts.length-partPosition727)','count+p.indices.length<=300000','!weldTerms694.containsKey(p.index)','resolveBatch727','math.min(32,spare727)'):self.assertIn(token,p)
        self.assertIn('thirdStart726>=0&&leaf.vertices.length<=4000',n)
        self.assertIn('retainedScalars+cost>maxScalars',c);self.assertIn('List<PuppetAffineGeometry659>.unmodifiable',c)
if __name__=='__main__':unittest.main(verbosity=2)
