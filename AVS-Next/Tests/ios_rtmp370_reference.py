"""Production C protocol over real TCP/TLS sockets; Apple transport is source-only."""
import ctypes as C, pathlib, subprocess, tempfile, unittest, socket, ssl, time, os
from android_rtmp362_reference import tls_proxy, freeport
from android_flv361_reference import tags, hashes
R=pathlib.Path(__file__).resolve().parents[1];CL=R/'Adapters/Apple/avs_native/ios/Classes'
READ=C.CFUNCTYPE(C.c_int,C.c_void_p,C.c_void_p,C.c_size_t)
WRITE=C.CFUNCTYPE(C.c_int,C.c_void_p,C.c_void_p,C.c_size_t)
class Rtmp370(unittest.TestCase):
 def test_roundtrip(self):
  with tempfile.TemporaryDirectory() as tmp:
   t=pathlib.Path(tmp);lib=t/'rtmp.so'
   subprocess.run(['cc','-std=c11','-Wall','-Wextra','-Werror','-shared','-fPIC','-pthread',str(CL/'AvsRtmp370.c'),str(CL/'AvsPublication371.c'),'-o',str(lib)],check=True)
   d=C.CDLL(str(lib));p=C.c_void_p
   for name,args,ret in [('new',[p,READ,WRITE],p),('start',[p,C.c_char_p,C.c_char_p,C.c_char_p,p],C.c_int),('tag',[p,C.c_uint,C.c_uint32,p,C.c_size_t],C.c_int),('control',[p],C.c_int),('free',[p],None)]:
    f=getattr(d,'avs370_'+name);f.argtypes=args;f.restype=ret
   fixture=t/'source.flv'
   subprocess.run(['ffmpeg','-v','error','-f','lavfi','-i','testsrc2=size=160x96:rate=30:duration=2','-f','lavfi','-i','sine=frequency=440:sample_rate=48000:duration=2','-c:v','libx265','-x265-params','bframes=0:pools=1:frame-threads=1:keyint=30:log-level=error','-preset','ultrafast','-c:a','aac','-ac','2','-f','flv',str(fixture)],check=True)
   cert=t/'cert.pem';key=t/'key.pem'
   subprocess.run(['openssl','req','-x509','-newkey','rsa:2048','-nodes','-keyout',str(key),'-out',str(cert),'-days','2','-subj','/CN=localhost','-addext','subjectAltName=DNS:localhost'],check=True,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
   ctx=ssl.create_default_context(cafile=str(cert));ctx.minimum_version=ssl.TLSVersion.TLSv1_2
   messages=[(kind,ts,b) for kind,ts,b in tags(fixture) if kind in (8,9) and not(kind==9 and b[0]&15==2)]
   for tls in (False,True):
    port=freeport();out=t/('tls.flv' if tls else 'plain.flv');url=f'rtmp://127.0.0.1:{port}/live/test'
    server=subprocess.Popen(['ffmpeg','-v','error','-listen','1','-i',url,'-map','0','-c','copy','-f','flv',str(out)],stderr=subprocess.PIPE)
    try:
     time.sleep(.35);endpoint=freeport() if tls else port
     if tls:proxy,state=tls_proxy(endpoint,cert,key,port)
     raw=socket.create_connection(('127.0.0.1',endpoint),timeout=5)
     sock=ctx.wrap_socket(raw,server_hostname='localhost') if tls else raw
     with sock:
      @READ
      def read(_,out,n):
       try:
        buf=bytearray()
        while len(buf)<n:
         q=sock.recv(n-len(buf))
         if not q:return 0
         buf+=q
        C.memmove(out,bytes(buf),n);return 1
       except OSError:return 0
      @WRITE
      def write(_,buf,n):
       try:sock.sendall(C.string_at(buf,n));return 1
       except OSError:return 0
      client=d.avs370_new(None,read,write);self.assertTrue(client)
      try:
       scheme='rtmps' if tls else 'rtmp';host='localhost' if tls else '127.0.0.1'
       self.assertEqual(d.avs370_start(client,b'live',b'test',f'{scheme}://{host}:{endpoint}/live'.encode(),os.urandom(1528)),1)
       # Production 371 pump, fed actual messages; fake queue only.
       from collections import deque
       pending=deque(messages)
       PEEK=C.CFUNCTYPE(C.c_int,p);POP=C.CFUNCTYPE(C.c_int,p,p,C.c_uint32,C.POINTER(C.c_uint32),C.POINTER(C.c_uint32));SEND=C.CFUNCTYPE(C.c_int,p,C.c_uint32,C.c_uint32,p,C.c_size_t)
       d.avs371_step.argtypes=[p,PEEK,POP,SEND];d.avs371_step.restype=C.c_int
       @PEEK
       def peek(_):return len(pending[0][2]) if pending else -3
       @POP
       def pop(_,buf,n,kind,ts):
        k,m,b=pending.popleft();kind[0]=k;ts[0]=m;C.memmove(buf,b,len(b));return len(b)
       @SEND
       def send(_,kind,ts,b,n):return d.avs370_tag(client,kind,ts,b,n)
       for _ in messages:self.assertEqual(d.avs371_step(None,peek,pop,send),1)
       self.assertEqual(d.avs371_step(None,peek,pop,send),2)
      finally:d.avs370_free(client)
     _,err=server.communicate(timeout=15)
     for stream in ('0:v:0','0:a:0'):self.assertEqual(hashes(fixture,stream),hashes(out,stream))
     print('TLS' if tls else 'RTMP',len(messages),'messages decoded equality; receiver:',err.decode().strip())
     if tls:proxy.join(12);self.assertFalse(proxy.is_alive());self.assertEqual(state,[])
    finally:
     if server.poll() is None:server.kill();server.communicate()
   for context,host in [(ssl.create_default_context(),'localhost'),(ctx,'127.0.0.1')]:
    endpoint=freeport();proxy,state=tls_proxy(endpoint,cert,key)
    with socket.create_connection(('127.0.0.1',endpoint),timeout=5) as raw:
     with self.assertRaises(ssl.SSLCertVerificationError):context.wrap_socket(raw,server_hostname=host)
    proxy.join(10);self.assertFalse(proxy.is_alive());self.assertFalse(any(isinstance(x,bytes) and x for x in state))
 def test_control_and_limits(self):
  import struct
  with tempfile.TemporaryDirectory() as tmp:
   lib=pathlib.Path(tmp)/'rtmp.so';subprocess.run(['cc','-std=c11','-Wall','-Wextra','-Werror','-shared','-fPIC','-pthread',str(CL/'AvsRtmp370.c'),'-o',str(lib)],check=True)
   d=C.CDLL(str(lib));p=C.c_void_p
   for name,args,ret in [('new',[p,READ,WRITE],p),('start',[p,C.c_char_p,C.c_char_p,C.c_char_p,p],C.c_int),('tag',[p,C.c_uint,C.c_uint32,p,C.c_size_t],C.c_int),('control',[p],C.c_int),('free',[p],None)]:
    f=getattr(d,'avs370_'+name);f.argtypes=args;f.restype=ret
   def string(s):return b'\x02'+len(s).to_bytes(2,'big')+s
   def number(n):return b'\0'+struct.pack('>d',n)
   def status(s):return b'\x03\0\x04code'+string(s)+b'\0\0\x09'
   def msg(t,b,cs=3):return bytes([cs])+b'\0'*3+len(b).to_bytes(3,'big')+bytes([t])+b'\0'*4+b[:128]+b''.join(bytes([0xc0|cs])+b[i:i+128] for i in range(128,len(b),128))
   random=bytes(range(256))*5+bytes(range(248));self.assertEqual(len(random),1528)
   inputs=bytearray(b'\x03'+b'\0'*1536+b'\0'*8+random)
   inputs+=msg(20,string(b'_result')+number(1)+b'\x05'+status(b'NetConnection.Connect.Success'))
   inputs+=msg(20,string(b'_result')+number(2)+b'\x05'+number(1))
   inputs+=msg(20,string(b'onStatus')+number(0)+b'\x05'+status(b'NetStream.Publish.Start'))
   inputs+=msg(4,b'\0\x06\x12\x34\x56\x78',2)
   inputs+=msg(1,b'\0\0\0\0',2) # illegal inbound chunk size
   writes=[]
   @READ
   def read(_,out,n):
    if len(inputs)<n:return 0
    C.memmove(out,bytes(inputs[:n]),n);del inputs[:n];return 1
   @WRITE
   def write(_,buf,n):writes.append(C.string_at(buf,n));return 1
   client=d.avs370_new(None,read,write);self.assertTrue(client)
   try:
    self.assertEqual(d.avs370_start(client,b'live',b'test',b'rtmp://127.0.0.1/live',random),1)
    self.assertEqual(d.avs370_control(client),1);self.assertEqual(writes[-1][-6:],b'\0\x07\x12\x34\x56\x78')
    body=b'x'*9000;self.assertEqual(d.avs370_tag(client,9,0x12345678,body,len(body)),1);wire=writes[-1]
    self.assertEqual(wire[1:4],b'\xff'*3);self.assertEqual(wire[12:16],b'\x12\x34\x56\x78');self.assertEqual(wire[16+4096:16+4096+5],b'\xc6\x12\x34\x56\x78');self.assertEqual(len(wire),16+9000+10)
    self.assertEqual(d.avs370_control(client),0);self.assertEqual(d.avs370_tag(client,7,0,body,len(body)),0)
   finally:d.avs370_free(client)
 def test_wiring(self):
  pod=(CL.parent/'avs_native.podspec').read_text();native=(CL/'AvsRtmps370.m').read_text()
  for v in ('nw_parameters_create_secure_tcp','sec_protocol_options_set_min_tls_protocol_version','sec_protocol_options_set_peer_authentication_required(tls,true)','sec_protocol_options_set_tls_server_name','nw_connection_cancel','avs370_control','SecRandomCopyBytes'):
   self.assertIn(v,native)
  self.assertNotIn('sec_protocol_options_set_verify_block',native)
  for v in ("Classes/*.{h,m,c}","'Network'","'Security'"):self.assertIn(v,pod)
  self.assertNotIn('AvsRtmps370',(CL/'AvsLiveRecord365.m').read_text())
if __name__=='__main__':unittest.main(verbosity=2)
