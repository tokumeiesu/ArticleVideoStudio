"""Reproduce the committed 64x64 split-sum LUT; offline tool, no runtime dependency.
Use --write to regenerate both source representations; default compares bytes.
"""
from pathlib import Path
import math, sys
root=Path(__file__).resolve().parents[1]
size=64; samples=1024
sequence=[((i+.5)/samples,math.cos(2*math.pi*int(f'{i:032b}'[::-1],2)/2**32)) for i in range(samples)]
raw=bytearray()
for y in range(size):
    r=(y+.5)/size;a2=r**4
    hs=[]
    for u,c in sequence:
        hz=math.sqrt((1-u)/(1+(a2-1)*u));hs.append((math.sqrt(1-hz*hz)*c,hz))
    def g(t):return 2*t/(t+math.sqrt(a2+(1-a2)*t*t))
    for x in range(size):
        nv=(x+.5)/size;vx=math.sqrt(1-nv*nv);gv=g(nv);A=B=0.
        for hx,hz in hs:
            vh=max(vx*hx+nv*hz,0.);nl=2*vh*hz-nv
            if nl<=0:continue
            vis=gv*g(nl)*vh/max(nv*hz,1e-12);fc=(1-vh)**5
            A+=(1-fc)*vis;B+=fc*vis
        for v in (A,B):raw.extend(round(min(1,max(0,v/samples))*65535).to_bytes(2,'big'))
hexstr=raw.hex();rust=root/'Core/avs_core/src/mesh_ibl_lut.hex';dart=root/'Flutter/lib/mesh_ibl_lut.dart'
dart_text='// Generated split-sum GGX BRDF, 64x64, 1024 samples/texel, RGBA packed UNORM16.\nconst meshIblLutHex =\n'+''.join("  '"+hexstr[i:i+128]+"'\n" for i in range(0,len(hexstr),128))+';\n'
if '--write' in sys.argv:rust.write_text(hexstr+'\n');dart.write_text(dart_text)
else:assert rust.read_text()==hexstr+'\n' and dart.read_text()==dart_text
print('[PASS] reproducible BRDF LUT')
