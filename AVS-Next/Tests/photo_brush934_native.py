# Usage: python Tests/photo_brush934_native.py /path/to/avs_ffi.dll
# Actual shipped C ABI: no UI and no separate reference algorithm.
import ctypes as c
import hashlib
import json
import sys

lib = c.CDLL(sys.argv[1])
lib.avs_next_free.argtypes = [c.c_void_p]
lib.avs_next_photocraft_presets934.restype = c.c_void_p
lib.avs_next_photocraft_paint934.argtypes = [c.c_char_p,c.c_uint32,c.c_uint32,c.c_void_p,c.c_void_p,c.c_void_p,c.c_uint32]
lib.avs_next_photocraft_paint934.restype = c.c_void_p

def decoded(ptr):
    assert ptr, 'missing native reply'
    try:
        reply = json.loads(c.string_at(ptr))
        assert reply.get('ok'), reply
        return reply
    finally:
        lib.avs_next_free(ptr)

presets = decoded(lib.avs_next_photocraft_presets934())['presets']
assert len(presets) == 39
assert len(set(p['name'] for p in presets)) == 39
w,h=240,128
rgba=bytes([255])*(w*h*4)
base=c.create_string_buffer(rgba)
out=c.create_string_buffer(len(rgba))
hashes=set()
for p in presets:
    points=[[35,60,.25,1,True],[87,32,.52,101,True],[135,54,.8,207,True],[194,75,1.,345,True]]
    request=json.dumps(dict(preset=p['name'],size=38,rgb=[.5,.2,.7],points=points)).encode()
    decoded(lib.avs_next_photocraft_paint934(request,w,h,base,None,out,len(rgba)))
    assert out.raw!=rgba, p['name']
    hashes.add(hashlib.sha256(out.raw).hexdigest())
assert len(hashes)>=36, len(hashes)
print('PASS: compiled PhotoCraft 39 native presets produce paint, distinct pixel hashes:',len(hashes))
