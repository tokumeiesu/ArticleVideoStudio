"""Independent integer phase reference; not compiled Rust or Dart execution."""
import random
r=random.Random(109)
for _ in range(10000):
    rate=r.randint(1,1000000);end=r.randint(max(1,(rate+9)//10),max(1,rate*10));start=r.randrange(end)
    limit=(end*48000+rate-1)//rate;origin=(start*48000+rate-1)//rate%limit
    cursor=origin;consumed=0
    for _ in range(8):
        n=r.randint(1,4096);first=min(n,limit-cursor)
        actual=(list(range(cursor,cursor+first))+list(range(n-first))) if first<n else list(range(cursor,cursor+first))
        assert actual==[(origin+consumed+i)%limit for i in range(n)]
        consumed+=n;cursor=(cursor+n)%limit
        assert cursor==(origin+consumed)%limit
        tick=cursor*rate//48000
        assert 0<=tick<end
print('[PASS] 10000 independent repeat scenarios, 80000 variable-size pulls')
