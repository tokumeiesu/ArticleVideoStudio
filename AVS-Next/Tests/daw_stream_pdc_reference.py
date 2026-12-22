"""Independent stream-window/budget reference, not an execution of Dart."""
from collections import deque

def run(n,delay):
    ring=deque([None]*delay);fed=offset=produced=0;queue=deque();peak=0;calls=0
    while produced<n or queue:
        # Observe actual consumed frames; never count discarded priming output.
        for _ in range(min(len(queue),713)):
            assert queue.popleft() == produced-len(queue)-1
        while produced<n and len(queue)+1024<=8192:
            block_output=[]
            count=min(n-fed,1024)
            # A partial final block is padded exactly once. Drain in groups of <=4 IPC calls.
            blocks=(count+255)//256 if count else min(4,(n+delay-offset+255)//256)
            assert blocks>0
            for _ in range(blocks):
                for i in range(256):
                    ring.append(offset+i if offset+i<n else None)
                    wet=ring.popleft()
                    if delay<=offset+i<delay+n:block_output.append(wet)
                offset+=256;calls+=1
            fed+=count
            assert len(block_output)<=1024
            assert block_output==list(range(produced,produced+len(block_output)))
            produced+=len(block_output);queue.extend(block_output);peak=max(peak,len(queue))
    assert fed==produced==n and calls==(n+delay+255)//256 and peak<=8192

if __name__=='__main__':
    cases=0
    for n in (1,17,255,256,257,481,1024,1025,4801,16385):
        for d in (1,17,255,256,273,1024,48000):
            run(n,d);cases+=1
    print(f'[PASS] MAIN streaming PDC: {cases} exact input/output/clock/buffer cases (independent reference)')
