"""Windows ABI smoke/metrics: python Tests/photo_advanced935_native.py path/to/avs_ffi.dll."""
import ctypes as c, sys, json, hashlib
lib=c.CDLL(sys.argv[1])
P=c.POINTER(c.c_uint8)
fn=lib.avs_next_photocraft_advanced935
fn.argtypes=[c.c_char_p,c.c_uint32,c.c_uint32,P,P,P,c.c_uint32];fn.restype=c.c_void_p
free=lib.avs_next_free;free.argtypes=[c.c_void_p];free.restype=None
w,h=160,128
rgba=bytearray()
for y in range(h):
 for x in range(w):
  inside=((x-83)/35)**2+((y-59)/25)**2<1 and (x-90)**2+(y-60)**2>81
  v=12*((x^y)%3)
  rgba.extend((239-v,43+v,70+v,255) if inside else (40+v,108+v,225-v,255))
src=(c.c_uint8*len(rgba)).from_buffer_copy(rgba)
def process(request,coverage=None):
 n=w*h*(1 if request["op"]=="subject" else 4)
 dst=(c.c_uint8*n)()
 mask=None if coverage is None else (c.c_uint8*(w*h)).from_buffer_copy(coverage)
 ptr=fn(json.dumps(request).encode(),w,h,src,mask,dst,n)
 try:r=json.loads(c.string_at(ptr));return r,bytes(dst)
 finally:free(ptr)
def out(op,arg=None,mask=None):
 status,data=process({"op":op,**(arg or {})},mask)
 assert status=={"ok":True,"changed":True},(op,status)
 print(op,(arg or {}).get("filter",""),hashlib.sha256(data).hexdigest())
 return data
mask=out("subject")
assert mask[59*w+56]>200 and mask[127*w+3]<25,(mask[59*w+56],mask[127*w+3])
controls=[[x/3,y/3] for y in range(4) for x in range(4)]
controls[5]=[.52,.62]
mesh=out("mesh",{"points":controls})
puppet=out("puppet",{"pins":[{"src":[.3,.3],"dst":[.3,.3]},{"src":[.65,.4],"dst":[.7,.6]}]})
assert mesh!=puppet
for name in ("gaussianBlur","median","minimum","maximum","boxBlur","motionBlur","unsharpMask","addNoise","average","highPass","mosaic","findEdges","desaturate"):
 data=out("filter",{"filter":name,"radius":3,"amount":100,"angle":45,"threshold":0},mask)
 assert all(a==b for p,m in enumerate(mask) if not m for a,b in zip(data[p*4:p*4+4],rgba[p*4:p*4+4])),name
assert not process({"op":"mesh","points":[]})[0]["ok"]
print("PASS")
