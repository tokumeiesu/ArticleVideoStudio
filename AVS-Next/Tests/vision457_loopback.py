"""Exercise actual worker, integrity checks and owned HTTP process with a fixture.
The fixture is NOT an AI model or llama.cpp binary. POSIX host test only.
"""
import base64,hashlib,json,os,pathlib,runpy,struct,sys,tempfile,threading,unittest,zlib
ROOT=pathlib.Path(__file__).resolve().parents[1]
J=runpy.run_path(str(ROOT/'Flutter/assets/environment/llama_job.py')); L=J['L']
SERVER=r'''
import base64,json,os,pathlib,sys
from http.server import HTTPServer,BaseHTTPRequestHandler
args=sys.argv[1:];arg=lambda k:args[args.index(k)+1]
assert arg('--host')=='127.0.0.1' and arg('-ngl')=='0' and arg('--device')=='none' and '--no-mmproj-offload' in args
assert pathlib.Path(arg('-m')).read_bytes().startswith(b'GGUFmodel')
assert pathlib.Path(arg('--mmproj')).read_bytes().startswith(b'GGUFprojector')
mode=pathlib.Path(arg('-m')).read_bytes()[9:10]
class H(BaseHTTPRequestHandler):
 def send(self,d):
  b=json.dumps(d,ensure_ascii=False).encode();self.send_response(200);self.send_header('Content-Length',str(len(b)));self.end_headers();self.wfile.write(b)
 def check(self):assert self.headers['Authorization']=='Bearer '+arg('--api-key')
 def do_GET(self):
  self.check();assert self.path in ('/health','/props');self.send({'status':'ok'} if self.path=='/health' else {'modalities':{'vision':mode!=b'N'}})
 def do_POST(self):
  self.check();r=json.loads(self.rfile.read(int(self.headers['Content-Length'])));assert r['max_tokens']==512 and r['stream'] is False
  parts=r['messages'][0]['content'];assert parts[0]['type']=='image_url' and parts[1]['type']=='text' and '日本語' in parts[1]['text']
  u=parts[0]['image_url']['url'];assert u.startswith('data:image/png;base64,');img=base64.b64decode(u.split(',')[1],validate=True)
  assert img[:8]==b'\x89PNG\r\n\x1a\n' and img[16:24]==b'\x00\x00\x00\x03\x00\x00\x00\x02'
  if self.path.endswith('/input_tokens'):self.send({'input_tokens':16384 if mode==b'T' else 208})
  else:
   assert self.path=='/v1/chat/completions';self.send({'choices':[{'finish_reason':'length' if mode==b'X' else 'stop','message':{'content':'赤色の画像です。'}}]})
HTTPServer(('127.0.0.1',int(arg('--port'))),H).serve_forever()
'''
def png(w,h):
 def chunk(kind,data):return struct.pack('>I',len(data))+kind+data+struct.pack('>I',zlib.crc32(kind+data)&0xffffffff)
 return b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,2,0,0,0))+chunk(b'IDAT',zlib.compress((b'\x00'+b'\xff\x00\x00'*w)*h))+chunk(b'IEND',b'')
@unittest.skipIf(os.name=='nt','POSIX executable fixture')
class Test(unittest.TestCase):
 def setUp(self):
  self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup);self.root=pathlib.Path(self.tmp.name);self.models=self.root/'models';self.models.mkdir();self.job=self.root/'job';self.job.mkdir();self.rid='linux-x64';sha=L['ASSETS'][self.rid][1];self.runtime=self.root/sha;self.runtime.mkdir();self.exe=self.runtime/'llama-server';self.exe.write_text('#!'+sys.executable+'\n'+SERVER,encoding='utf8');self.exe.chmod(0o700);(self.runtime/'.avs-receipt.json').write_text(json.dumps({'archive_sha256':sha,'server':'llama-server','files':{'llama-server':L['digest'](self.exe)}}));(self.job/'vision.png').write_bytes(png(3,2));self.stop=threading.Event()
 def spec(self,data,name):
  h=hashlib.sha256(data).hexdigest();(self.models/(h+'.gguf')).write_bytes(data);return {'source':'local','file':name,'size':len(data),'sha':h}
 def select(self,mode=b'O'):
  self.pair={'model':self.spec(b'GGUFmodel'+mode+b'x'*32,'vision.gguf'),'projector':self.spec(b'GGUFprojector'+b'y'*32,'mmproj.gguf')}
  for p in [self.root/'vision-selection457.json',self.job/'vision-pair.json']:p.write_text(json.dumps(self.pair))
  (self.root/'llm-model.json').write_text('unchanged-text-model')
 def run_job(self):J['run'](self.root,self.rid,self.models,self.job,'vision457',self.stop)
 def test_success_actual_loopback(self):
  self.select();self.run_job();result=json.loads((self.job/'result.json').read_text());self.assertEqual(result['choices'][0]['message']['content'],'赤色の画像です。');self.assertTrue(result['vision_verified457']);self.assertEqual(result['model_sha'],self.pair['model']['sha']);self.assertEqual(result['projector_sha'],self.pair['projector']['sha']);self.assertEqual((self.root/'llm-model.json').read_text(),'unchanged-text-model')
 def test_reject_model_without_vision(self):
  self.select(b'N');self.assertRaisesRegex(ValueError,'no vision',self.run_job);self.assertFalse((self.job/'result.json').exists())
 def test_reject_context_and_incomplete(self):
  for mode,match in [(b'T','context limit'),(b'X','Incomplete')]:
   with self.subTest(mode=mode):self.select(mode);self.assertRaisesRegex(ValueError,match,self.run_job);self.assertFalse((self.job/'result.json').exists())
 def test_pair_integrity(self):
  self.select();same={'model':self.pair['model'],'projector':self.pair['model']};self.assertRaisesRegex(ValueError,'Distinct',J['vision_pair457'],same)
  (self.job/'vision-pair.json').write_text(json.dumps(same));self.assertRaisesRegex(ValueError,'selection changed',self.run_job)
  self.select();(self.models/(self.pair['projector']['sha']+'.gguf')).write_bytes(b'bad');self.assertRaisesRegex(ValueError,'integrity mismatch',self.run_job)
 def test_image_validation_cancel(self):
  self.select();(self.job/'vision.png').write_bytes(png(769,1));self.assertRaisesRegex(ValueError,'dimensions',self.run_job)
  (self.job/'vision.png').write_bytes(png(3,2));self.stop.set();self.assertRaisesRegex(RuntimeError,'cancelled',self.run_job);self.assertFalse((self.job/'result.json').exists())
 def test_text_request_stays_text_only(self):
  body={'messages':[{'role':'system','content':'system'},{'role':'user','content':'hello'}],'max_tokens':32};self.assertEqual(J['request_body'](body)['messages'],body['messages']);body['messages'][1]['content']=[{'type':'image_url'}];self.assertRaises(ValueError,J['request_body'],body)
if __name__=='__main__':unittest.main()
