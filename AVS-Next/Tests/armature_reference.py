"""Independent rest-graph reference: recursive accumulation vs ancestor sum.
Not a Dart/Rust runtime test. Dyadic coordinates avoid rounding artifacts."""
import random,json,copy
R=random.Random(9701)
def evaluate(js):
    if not 1<=len(js)<=128: raise ValueError('count')
    by={j['id']:j for j in js}; assert len(by)==len(js)
    out={}
    def visit(i,active=()):
        if i in active or len(active)>=32 or i not in by: raise ValueError('graph')
        j=by[i];p=j['local'];parent=j['parent']
        if any(abs(x)>4 for x in p):raise ValueError('local')
        if parent is not None:
            if sum(x*x for x in p)<1e-10:raise ValueError('zero')
            p=[a+b for a,b in zip(p,visit(parent,active+(i,)))]
        if any(abs(x)>4 for x in p):raise ValueError('world')
        return p
    for i in by:out[i]=visit(i)
    return out

def direct(js):
    by={j['id']:j for j in js};out={}
    for j in js:
        chain=[];cur=j
        while cur is not None:
            chain.append(cur['local']);cur=by[cur['parent']] if cur['parent'] is not None else None
        out[j['id']]=[sum(p[k] for p in chain) for k in range(3)]
    return out

def sub(a,b):return [x-y for x,y in zip(a,b)]
def joint(i,p,loc):return dict(id=i,parent=p,name=f'Joint {i}',local=loc)
count=0
for _ in range(400):
    n=R.randint(4,40);js=[joint(1,None,[0,0,0])]
    for i in range(2,n+1):
        p=R.choice(js)['id'];loc=[R.randint(-3,3)/32 for _ in range(3)]
        if loc==[0,0,0]:loc[0]=1/32
        js.append(joint(i,p,loc))
    R.shuffle(js);before=evaluate(js);assert before==direct(js);assert evaluate(json.loads(json.dumps(js)))==before
    count+=len(js)
    # detach one non-root subtree to a root, maintaining all positions
    k=R.randrange(2,n+1);nexts=copy.deepcopy(js);j=next(x for x in nexts if x['id']==k);j['parent']=None;j['local']=before[k]
    assert evaluate(nexts)==before
    # move root by a small translation: every descendant moves with it
    moved=copy.deepcopy(js);next(x for x in moved if x['id']==1)['local']=[.125,0,0]
    assert evaluate(moved)=={i:[p[0]+.125,p[1],p[2]] for i,p in before.items()}
for axis in range(3):
    for _ in range(100):
        p=[0,0,0];q=[0,0,0];p[axis]=R.randint(1,16)/32;q[axis]=R.randint(1,16)/32;q[(axis+1)%3]=.25
        js=[joint(1,None,[0,0,0]),joint(2,1,p),joint(3,2,q)];w=evaluate(js)
        def reflect(v):return [-x if i==axis else x for i,x in enumerate(v)]
        mirrored=js+[joint(4,1,reflect(p)),joint(5,4,sub(reflect(w[3]),reflect(w[2])))];after=evaluate(mirrored)
        assert after[4]==reflect(w[2]) and after[5]==reflect(w[3]);assert all(after[i]==w[i] for i in w)
for js in [[],[joint(1,1,[1,0,0])],[joint(1,2,[1,0,0])],[joint(1,None,[4,0,0]),joint(2,1,[1,0,0])],[joint(1,None,[0,0,0]),joint(2,1,[0,0,0])],[joint(i,i-1 if i>1 else None,[.01,0,0]) for i in range(1,34)]]:
    try:evaluate(js)
    except ValueError:pass
    else:raise AssertionError(js)
print(f'[PASS] 400 unordered rest graphs ({count} joints), 400 reparent, 400 move, 300 mirror branches, 6 malformed graph cases')
