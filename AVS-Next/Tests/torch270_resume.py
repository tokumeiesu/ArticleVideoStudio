"""Hash-keyed wheel transfer tests; real transfer implementation, simulated HTTP."""
import hashlib,io,pathlib,sys,tempfile,zipfile
ROOT=pathlib.Path(__file__).resolve().parents[1];assets=ROOT/'Flutter/assets/embedded_python'
with tempfile.TemporaryDirectory() as tmp:
 root=pathlib.Path(tmp)
 with zipfile.ZipFile(assets/'Packaging-E11c-25.0.zip') as z:z.extractall(root)
 sys.path[:0]=[str(assets),str(root)]
 import native_torch as t
 data=b'wheel-payload'*1000;h=hashlib.sha256(data).hexdigest();filename='filelock-'+t.PINS['filelock']+'-py3-none-any.whl';d=dict(name='filelock',version=t.PINS['filelock'],filename=filename,sha256=h,url='https://files.pythonhosted.org/packages/fixture/'+filename)
 cache=root/'downloads';cache.mkdir();part=cache/(h+'.whl.part');final=cache/(h+'.whl');calls=[]
 class Response(io.BytesIO):
  def __init__(self,body,status,headers):super().__init__(body);self.status=status;self.headers=headers
 def response(address,filename=None,offset=0):
  calls.append(offset);assert address==d['url'];return Response(data[:4000],200,{'Content-Length':str(len(data))}) if not offset else Response(data[offset:],206,{'Content-Length':str(len(data)-offset),'Content-Range':f'bytes {offset}-{len(data)-1}/{len(data)}'})
 t.response=response
 try:t.acquire(d,cache)
 except IOError:pass
 else:raise AssertionError('incomplete transfer accepted')
 assert part.read_bytes()==data[:4000] and not final.exists()
 assert t.acquire(d,cache).read_bytes()==data and calls==[0,4000] and not part.exists()
 assert t.acquire(d,cache)==final and calls==[0,4000];print('[PASS] short response retained, valid range resumed, offline reuse')
 final.unlink();part.write_bytes(data[:4000]);t.response=lambda *a:Response(data,200,{'Content-Length':str(len(data))});assert t.acquire(d,cache).read_bytes()==data
 print('[PASS] server ignoring Range safely restarts')
 final.unlink();part.write_bytes(data[:4000]);t.response=lambda *a:Response(data[3999:],206,{'Content-Range':f'bytes 3999-{len(data)-1}/{len(data)}'})
 try:t.acquire(d,cache)
 except ValueError:pass
 else:raise AssertionError('wrong range accepted')
 assert not part.exists() and not final.exists();print('[PASS] wrong range rejected')
 t.response=lambda *a:Response(data[:-1]+b'!',200,{'Content-Length':str(len(data))})
 try:t.acquire(d,cache)
 except ValueError:pass
 else:raise AssertionError('wrong SHA256 accepted')
 assert not part.exists() and not final.exists();print('[PASS] wrong hash rejected without publication')
 part.write_bytes(data);t.response=lambda *a:(_ for _ in ()).throw(AssertionError('network requested'))
 assert t.acquire(d,cache).read_bytes()==data;print('[PASS] complete partial published offline after SHA256 verification')
