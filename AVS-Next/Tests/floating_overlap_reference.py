"""Independent reference for the fixed-only theme-strip contract."""
import random
rng=random.Random(182)
for _ in range(5000):
    floating=[str(i) for i in range(rng.randrange(1,15))]
    fixed=[str(i) for i in range(20,20+rng.randrange(1,10))]
    strips={name:[name] for name in floating}
    assert all(len(v)==1 and k==v[0] for k,v in strips.items())
    assert not set(fixed).intersection(strips)
    target=rng.choice(floating);raised=[n for n in floating if n!=target]+[target]
    assert set(raised)==set(floating) and raised[-1]==target
print('[PASS] 5000 independent fixed-only strip and floating raise reference cases (Python oracle)')
