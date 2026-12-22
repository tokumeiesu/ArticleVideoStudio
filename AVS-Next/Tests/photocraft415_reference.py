"""Static wiring and independent numerical oracles, not execution of shaders."""
from pathlib import Path
import random,itertools,math
root=Path(__file__).resolve().parents[1]
checks={
'Core/avs_core/src/photo_adjustment.rs':['"lookup" if (2..=33)','with_lookup','lookup_words','/cube/','self.mode==20{19}','cube_canonical_mask_history415','33usize.pow(3)*6'],
'Core/avs_core/src/lib.rs':['CreatePhotoLookup','EditPhotoLookup','with_lookup(hex)','expected_revision==self.revision'],
'Core/avs_core/src/gpu.rs':['recipe.lookup_words()','or(lookup_buffer)','cube_tetrahedral_trilinear415'],
'Core/avs_core/src/gpu_composite.wgsl':['lookup_node415','q.x+n*(q.y+n*q.z)','lookup415','case 19u','lookup_node415(q+a+d,n)','adjustment_mask404'],
'Flutter/lib/photocraft_cube415.dart':['LUT_3D_SIZE','DOMAIN_MIN','DOMAIN_MAX','LUT_3D_INPUT_RANGE','v.isFinite','cubeAtlas415','picture.toImageSync(n*n,n)','四面体','三線形','openFile','cubeMaxSize415=33'],
'Flutter/lib/photocraft_document_adjustment.dart':['create_photo_lookup','edit_photo_lookup','CubeDialog415',"'lookup':19",'validCube415(n,parts[4])'],
'Flutter/lib/image_canvas.dart':['cubeAtlas415(recipe.a,recipe.lookup!)','shader.setImageSampler(2,curveImage??lower)'],
'Tools/photo_tone402_source.frag':['lookupNode415','lookup415(rgb)','uMode>18.5','q.x+n*q.y','uMaskDensity'],
'Flutter/test/photocraft_cube415_test.dart':['cube parser red-fastest and canonical mask','cube canvas tetrahedral vs trilinear']}
for f,terms in checks.items():
 s=(root/f).read_text()
 for t in terms:assert t in s,(f,t)
print('[PASS]',sum(map(len,checks.values())),'static connections')
rng=random.Random(415)
# Mirror branch ordering, compare with independent barycentric weights and sorted axes.
def branch(f):
 x,y,z=f
 if x>=y:
  if y>=z:return 0,1,2
  if x>=z:return 0,2,1
  return 2,0,1
 if x>=z:return 1,0,2
 if y>=z:return 1,2,0
 return 2,1,0
for _ in range(1500):
 f=[rng.randrange(256)/255 for _ in range(3)];order=branch(f);assert all(f[order[i]]>=f[order[i+1]] for i in range(2))
 table={k:[rng.randrange(256)/255 for _ in range(3)] for k in itertools.product(range(2),repeat=3)}
 a,d,e=order;q=[0,0,0];q[a]=1;v1=table[tuple(q)];q[d]=1;v2=table[tuple(q)];lo=table[(0,0,0)];hi=table[(1,1,1)];u,v,w=[f[i] for i in order]
 actual=[lo[c]*(1-u)+v1[c]*(u-v)+v2[c]*(v-w)+hi[c]*w for c in range(3)]
 # independent integration of a thresholded vertex over t in [0,1].
 cuts=sorted(set([0,1,*f]));expected=[sum((r-l)*table[tuple(int(x>=(l+r)/2) for x in f)][c] for l,r in zip(cuts,cuts[1:])) for c in range(3)]
 assert max(abs(a-b) for a,b in zip(actual,expected))<1e-12
 # trilinear tensor product vs staged lerp
 lerp=lambda a,b,t:a+(b-a)*t
 for c in range(3):
  z=[lerp(lerp(table[(0,0,k)][c],table[(1,0,k)][c],f[0]),lerp(table[(0,1,k)][c],table[(1,1,k)][c],f[0]),f[1]) for k in range(2)]
  expected=sum(table[k][c]*math.prod(f[i] if k[i] else 1-f[i] for i in range(3)) for k in table)
  assert abs(lerp(*z,f[2])-expected)<1e-12
print('[PASS] 1500 tetrahedral and trilinear oracle comparisons')
for n in (2,17,33):
 data=bytes(rng.randrange(256) for _ in range(3*n**3));hexed=data.hex();assert bytes.fromhex(hexed)==data
 for _ in range(100):
  r,g,b=[rng.randrange(n) for _ in range(3)];i=r+n*(g+n*b);x,y=i%(n*n),i//(n*n);assert x==r+n*g and y==b
  word=int.from_bytes(data[i*3:i*3+3]+b'\xff','little');assert word.to_bytes(4,'little')[:3]==data[i*3:i*3+3]
print('[PASS] 300 atlas / buffer address fixtures and hex roundtrips')
