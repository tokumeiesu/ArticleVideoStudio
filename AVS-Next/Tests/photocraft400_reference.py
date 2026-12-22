"""Source wiring + independent premultiplied composition oracle, not Rust/WGSL execution."""
from pathlib import Path
import random, math
ROOT=Path(__file__).resolve().parents[1]
checks={
 'Core/avs_core/src/photo_group.rs':['photo_isolated_group_v1','MAX_DEPTH:usize=4','MAX_BYTES:usize=128*1024*1024','closed.contains','local_opacity','validate_plan','project_command_undo_and_render_plan'],
 'Core/avs_core/src/lib.rs':['SetPhotoGroupIsolation','photo_group::validate(n)?','scene camera cannot consume an isolated subgroup','isolated group nesting limit','isolated group revision changed'],
 'Core/avs_core/src/preview.rs':['group_scopes:Vec<photo_group::Scope>','group_scopes:vec![]','photo_group::scopes(project,&v.parents)'],
 'Core/avs_core/src/gpu.rs':['group_scratch.truncate(depth)','isolated folder clear','Self::merge_group','local_opacity(transform.opacity,scopes)','index+1==req.layers.len()&&scopes.is_empty()','&previous[d],d==0','bytes[60..64]','isolated_group_does_not_blend_with_outside_and_applies_opacity_once','group_scratch_size!=n'],
 'Core/avs_core/src/gpu_composite.wgsl':['p.blend_flags.w != 0u','return rgba;','select(alpha,1.0,last)'],
 'Core/avs_core/src/frame_sequence.rs':['group_scopes:v.group_scopes','photo_group::validate_plan'],
 'Flutter/lib/gpu_frame.dart':["'group_scopes':layer['group_scopes']"],
 'Flutter/lib/raster_preview.dart':['hasBlend||hasLive||hasGroup','!hasBlend&&!hasGroup','hasGroup&&(unsupported>0||shown.length>32)'],
 'Flutter/lib/raster_docks.dart':['canvas_group_scopes','groupScopes:','set_photo_group_isolation','通常（分離）'],
 'Flutter/lib/image_canvas.dart':['final List<(String,double)> groupScopes','groupScopes:l.groupScopes','layers[j].groupScopes[depth]==scope','scope.$2.clamp','drawRange(i,j,depth+1,canvas);canvas.restore();'],
 'Flutter/lib/hierarchy_dock.dart':['set_photo_group_isolation','グループ合成：通過に変更'],
}
for p,terms in checks.items():
 s=(ROOT/p).read_text()
 for term in terms:assert term in s,(p,term)
print('[PASS]',sum(map(len,checks.values())),'static connections')
# Independent floating-point one-pixel oracle. Group buffers are premultiplied.
Z=(0.,0.,0.,0.)
def over(b,s,mode='normal'):
 ba,sa=b[3],s[3];a=sa+ba*(1-sa)
 if mode=='multiply' and ba>0 and sa>0:
  rgb=tuple(b[i]*(1-sa)+s[i]*(1-ba)+b[i]*s[i] for i in range(3))
 else:rgb=tuple(b[i]*(1-sa)+s[i] for i in range(3))
 return (*rgb,a)
def scale(s,v):return tuple(x*v for x in s)
def tree(children):
 b=Z
 for v in children:
  if v[0]=='group':_,name,opacity,inside=v;s=scale(tree(inside),opacity);mode='normal'
  else:_,s,mode=v
  b=over(b,s,mode)
 return b
def flatten(children,scope=()):
 for v in children:
  if v[0]=='group':yield from flatten(v[3],scope+((v[1],v[2]),))
  else:yield scope,v[1],v[2]
def stack(entries):
 buffers=[Z];prev=()
 for scope,s,mode in entries:
  common=0
  while common<min(len(scope),len(prev)) and scope[common]==prev[common]:common+=1
  for _,opacity in reversed(prev[common:]):
   src=buffers.pop();buffers[-1]=over(buffers[-1],scale(src,opacity))
  for _ in scope[common:]:buffers.append(Z)
  buffers[-1]=over(buffers[-1],s,mode);prev=scope
 for _,opacity in reversed(prev):
  src=buffers.pop();buffers[-1]=over(buffers[-1],scale(src,opacity))
 assert len(buffers)==1
 return buffers[0]
red=(1,0,0,1);green=(0,1,0,1);blue=(0,0,1,1)
assert tree([('leaf',red,'normal'),('group','g',.5,[('leaf',green,'multiply')])])==(.5,.5,0,1)
assert tree([('leaf',red,'normal'),('group','g',.5,[('leaf',green,'multiply'),('leaf',blue,'normal')])])==(.5,0,.5,1)
assert tree([('leaf',red,'normal'),('group','g',0,[('leaf',green,'multiply')])])==red
rng=random.Random(400)
for trial in range(1500):
 counter=[0]
 def generate(depth):
  items=[]
  for _ in range(rng.randrange(1,5)):
   if depth<4 and rng.random()<.35:
    counter[0]+=1;items.append(('group',str(counter[0]),rng.random(),generate(depth+1)))
   else:
    a=rng.random();items.append(('leaf',tuple(rng.random()*a for _ in range(3))+(a,),rng.choice(['normal','multiply'])))
  return items
 items=generate(0);a,b=tree(items),stack(flatten(items));assert all(math.isclose(x,y,abs_tol=1e-10) for x,y in zip(a,b)),trial
 assert 0<=a[3]<=1+1e-10 and all(0<=v<=a[3]+1e-10 for v in a[:3])
print('[PASS] 1500 independent tree/stack premultiplied composition cases, plus isolation/opacity fixtures')
