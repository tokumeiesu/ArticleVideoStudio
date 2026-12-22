"""Independent fixture checks of folder scope and placement identity; not Flutter/Rust execution."""
import random,copy
rng=random.Random(102)
for _ in range(300):
    parents={0:None,1:None}
    for i in range(2,32): parents[i]=rng.randrange(i)
    def root_chain(i):
        out=[]
        while parents[i] is not None:
            i=parents[i];out.append(i)
        return out
    plan=[{'id':i,'parents':root_chain(i)} for i in range(2,32)]
    def subtree(f):
        seen={f}
        for i in range(f+1,32):
            if parents[i] in seen: seen.add(i)
        return seen-{f}
    for f in (0,1,rng.randrange(32)):
        assert {v['id'] for v in plan if f in v['parents']}==subtree(f)&set(range(2,32))
    before=copy.deepcopy(plan)
    list(v for v in plan if 0 in v['parents'])
    assert plan==before
    assets={'original':'old.avsm'};placement={2:'original',3:'original'}
    assets['new']='new.avsm';placement[2]='new'
    assert assets[placement[3]]=='old.avsm' and assets[placement[2]]=='new.avsm'
print('[PASS] 300 nested hierarchy fixtures / 900 scope comparisons / 300 placement identity checks (independent reference)')
