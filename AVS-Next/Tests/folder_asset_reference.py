"""Independent snapshot/remapping oracle; does not execute production Rust."""
import copy,json,random
rng=random.Random(106)
for trial in range(1000):
    start=rng.randrange(10000); nodes=[dict(id='root',parent=None,start=start,duration=10000,asset=None,lane='l0',folder_kind='scene')]
    assets={f'a{i}':dict(path=f'media{i}.png',kind='image') for i in range(4)}
    lanes={f'l{i}':dict(loop_enabled=bool(i%2),gain=1.0) for i in range(3)}
    for i in range(1,25):
        parent=rng.choice([n for n in nodes if n['asset'] is None]); offset=rng.randrange(parent['duration']); d=rng.randint(1,parent['duration']-offset)
        nodes.append(dict(id=f'n{i}',parent=parent['id'],start=parent['start']+offset,duration=d,asset=None if i%3==0 else rng.choice(list(assets)),lane=rng.choice(list(lanes)),folder_kind=None))
    snap=json.loads(json.dumps(dict(nodes=[dict(n,start=n['start']-start) for n in nodes],assets=assets,lanes=lanes)))
    before=copy.deepcopy(snap);nodes.clear();assets['a0']['path']='changed.png';lanes['l0']['gain']=0.5
    assert snap==before
    copies=[]
    for j in range(2):
        tick=rng.randrange(20000); prefix=f'{j}-'; placed=[dict(n,id=prefix+n['id'],parent=None if n['parent'] is None else prefix+n['parent'],asset=None if n['asset'] is None else prefix+n['asset'],start=tick+n['start']) for n in snap['nodes']]
        by={n['id']:n for n in placed};assert placed[0]['start']==tick
        for old,new in zip(snap['nodes'],placed):
            assert new['start']-tick==old['start'] and new['duration']==old['duration'] and new['folder_kind']==old['folder_kind']
            if new['parent'] is not None:
                parent=by[new['parent']];assert parent['start']<=new['start'] and new['start']+new['duration']<=parent['start']+parent['duration']
        copies.append(placed)
    assert not ({n['id'] for n in copies[0]}&{n['id'] for n in copies[1]}) and snap==before
print('[PASS] 1000 independent folder library serialization, source mutation and repeated placement fixtures')
