"""Independent subtree/time/identity reference, not production Rust execution."""
import random,copy
rng=random.Random(103)
for trial in range(500):
    nodes=[dict(id=0,parent=None,start=100,duration=10000,kind='image',asset=None)]
    for i in range(1,40):
        parent=rng.choice([n for n in nodes if n['asset'] is None])
        offset=rng.randrange(parent['duration']); duration=rng.randint(1,parent['duration']-offset)
        nodes.append(dict(id=i,parent=parent['id'],start=parent['start']+offset,duration=duration,kind=None,asset=None if i%3==0 else f'a{i%5}'))
    before=copy.deepcopy(nodes); root=rng.choice([n for n in nodes if n['asset'] is None]); selected={root['id']}
    for n in nodes:
        if n['parent'] in selected:selected.add(n['id'])
    mapping={i:100+i for i in selected}; new_start=rng.randrange(20000); delta=new_start-root['start']
    copies=[dict(n,id=mapping[n['id']],parent=None if n['id']==root['id'] else mapping[n['parent']],start=n['start']+delta) for n in nodes if n['id'] in selected]
    assert nodes==before and not (set(mapping.values())&{n['id'] for n in nodes})
    by_id={n['id']:n for n in copies};assert by_id[mapping[root['id']]]['start']==new_start
    for old in nodes:
        if old['id'] not in selected: continue
        new=by_id[mapping[old['id']]]
        assert new['start']-old['start']==delta and new['duration']==old['duration'] and new['asset']==old['asset'] and new['kind']==old['kind']
        if new['parent'] is not None:
            parent=by_id[new['parent']];assert parent['start']<=new['start'] and new['start']+new['duration']<=parent['start']+parent['duration']
print('[PASS] 500 independent folder clone identity, hierarchy and time fixtures')
