"""Independent resource reuse / dirty attachment reference, not GPU execution."""
import random, unittest, weakref
from collections import OrderedDict
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
BUDGET=64*1024*1024
class Uniform: pass
class BindCache:
    def __init__(self,limit=256): self.limit=limit;self.entries=OrderedDict();self.hits=0
    def get(self,texture,role,u):
        key=(texture,role,id(u));e=self.entries.get(key)
        if e is not None and e[0]() is u:
            self.entries.move_to_end(key);self.hits+=1;return e[1]
        result=object()
        if self.limit:
            self.entries.pop(key,None)
            while len(self.entries)>=self.limit:self.entries.popitem(last=False)
            self.entries[key]=(weakref.ref(u),result)
        return result
    def prune(self,textures):
        for k,e in list(self.entries.items()):
            if k[0] not in textures or e[0]() is None:del self.entries[k]
class ScratchSlot:
    def __init__(self):self.saved=None;self.allocs=0;self.bytes=0
    def acquire(self,key):
        w,h,mask,blend=key;count=1+2*mask+blend;cost=w*h*4*count
        if self.saved is not None and self.saved[0]==key:return self.saved[1]
        self.saved=None;self.allocs+=count;self.bytes+=cost
        # small symbolic surfaces with deliberately dirty initial contents
        result=[[93]*19 for _ in range(count)]
        if cost<=BUDGET:self.saved=(key,result)
        return result

def draw(surfaces,parts):
    # Symbolic integer pixel model: exercise exact attachment clear/overwrite
    # dependencies, not wgpu or the real blend shader arithmetic.
    target=surfaces[0];target[:]=[0]*len(target)
    for source,masks,blend in parts:
        if not masks and not blend:
            target[:]=[(a+b)%256 for a,b in zip(target,source)];continue
        body,coverage=surfaces[1:3];body[:]=source
        coverage[:]=[0 if any(m[0]==0 for m in masks) else 255]*len(target)
        for mode,values in masks:
            coverage[:]=[max(a,b) if mode==0 else a*(255-b)//255 for a,b in zip(coverage,values)]
        if blend:
            backdrop=surfaces[3];backdrop[:]=target
            target[:]=[(d+(s*c//255)*blend)%256 for d,s,c in zip(backdrop,body,coverage)]
        else:target[:]=[(d+s*c//255)%256 for d,s,c in zip(target,body,coverage)]
    return bytes(target)
class Test(unittest.TestCase):
    def test_scratch_reuse_and_dirty_surfaces(self):
        rng=random.Random(713);pool=ScratchSlot();fresh_count=fresh_bytes=0;frames=0
        # Groups of stable configurations, then size/mask/blend changes, oversize and return.
        for key in [(640,480,False,False),(1280,720,True,False),(1920,1080,True,True),(4096,4096,True,True),(1280,720,True,True),(640,480,False,False)]:
            w,h,mask,blend=key;count=1+2*mask+blend
            for f in range(48):
                parts=[]
                for j in range(rng.randrange(1,8)):
                    source=[rng.randrange(256) for _ in range(19)];masks=[(rng.randrange(2),[rng.randrange(256) for _ in range(19)]) for _ in range(rng.randrange(4))] if mask else []
                    mode=rng.choice([0,1,2,6,9,13]) if blend else 0;parts.append((source,masks,mode))
                if mask and not blend and not any(m for _,m,_ in parts):parts[0][1].append((0,[128]*19))
                if blend and not any(b for _,_,b in parts):src,m,_=parts[0];parts[0]=(src,m,2)
                actual=draw(pool.acquire(key),parts);expected=draw([[0]*19 for _ in range(count)],parts);self.assertEqual(actual,expected)
                fresh_count+=count;fresh_bytes+=w*h*4*count;frames+=1
                if pool.saved:self.assertLessEqual(w*h*4*count,BUDGET)
        self.assertLess(pool.allocs,fresh_count);print('symbolic frames',frames,'texture allocations',fresh_count,'->',pool.allocs,'nominal texture allocation bytes avoided',fresh_bytes-pool.bytes)
    def test_source_bind_identity(self):
        c=BindCache(2);a=Uniform();b=Uniform();x=c.get(1,0,a);self.assertIs(x,c.get(1,0,a));y=c.get(1,1,a);self.assertIsNot(x,y);self.assertIsNot(x,c.get(2,0,a));self.assertEqual(len(c.entries),2);c.prune({1});self.assertEqual(len(c.entries),1);z=c.get(1,1,b);self.assertIsNot(z,y);del b;c.prune({1});self.assertEqual(len(c.entries),1);self.assertIs(y,c.get(1,1,a));c.prune(set());self.assertFalse(c.entries)
    def test_repeated_sources(self):
        rng=random.Random(714);c=BindCache();uniforms=[Uniform() for _ in range(40)];last={};draws=0
        for f in range(240):
            uniforms[f%40]=Uniform();textures=set(range(1,13)) if f<120 else set(range(4,16));c.prune(textures)
            for j in range(40):
                u=uniforms[j];t=sorted(textures)[j%12];role=j%3;k=(t,role,u);old=last.get(k);new=c.get(t,role,u)
                if old is not None:self.assertIs(old,new)
                last[k]=new;draws+=1
            # Do not hold stale Uniform identities in the oracle.
            last={k:v for k,v in last.items() if k[0] in textures and k[2] in uniforms}
            self.assertLessEqual(len(c.entries),256)
        self.assertGreater(c.hits,0);print('symbolic source draws',draws,'bind group cache hits',c.hits)
    def test_wiring(self):
        g=(ROOT/'Core/avs_core/src/gpu_puppet653.rs').read_text();c=(ROOT/'Core/avs_core/src/gpu_resource_cache713.rs').read_text()
        for x in ['self.scratch713.take()','s.key==key','key.bytes()<=SCRATCH_BUDGET713','source_binds713.get_or_create(texture,role713,&matrix','special_binds.entry(p.blend)','pipeline,if m.mode==0{1}else{2},Some(cutoff)','&self.draw,0,None','queue.submit(Some(encoder.finish()))','drop(make_draw)','Ok(out)','puppet ordered mask coverage','LoadOp::Clear(wgpu::Color::TRANSPARENT)','copy_texture_to_texture']:self.assertIn(x,g)
        self.assertEqual(g.count('self.source_binds713.prune('),2)
        self.assertIn('label:Some("puppet GPU-only straight RGBA")',g)
        self.assertIn('let out=device.create_buffer(',g)
        self.assertLess(g.index('queue.submit(Some(encoder.finish()))'),g.index('self.scratch713=Some(scratch713)'))
        for x in ['Arc::as_ptr(uniform)','Arc::ptr_eq(&u,uniform)','Arc::downgrade(uniform)','texture_present(*id)','e.uniform.strong_count()!=0','self.entries.len()>=self.limit','saturating_mul']:self.assertIn(x,c)
if __name__=='__main__':unittest.main(verbosity=2)
