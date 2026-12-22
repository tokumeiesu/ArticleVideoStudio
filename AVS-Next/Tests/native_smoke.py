#!/usr/bin/env python3
"""Actual native ABI smoke test. Requires built Rust library; never returns PASS when absent."""
import ctypes as C,json,pathlib,sys,platform,argparse,tempfile,wave,struct
ROOT=pathlib.Path(__file__).resolve().parents[1]
name={'Windows':'avs_ffi.dll','Linux':'libavs_ffi.so','Darwin':'libavs_ffi.dylib'}[platform.system()]
parser=argparse.ArgumentParser();parser.add_argument('--core',type=pathlib.Path,default=ROOT/'Core');args=parser.parse_args()
lib=C.CDLL(str(args.core/'target/release'/name))
lib.avs_next_abi_version.restype=C.c_uint32
assert lib.avs_next_abi_version()==1
lib.avs_next_open.restype=C.c_void_p
lib.avs_next_close.argtypes=[C.c_void_p];lib.avs_next_close.restype=None
lib.avs_next_call.argtypes=[C.c_void_p,C.c_char_p];lib.avs_next_call.restype=C.c_void_p
lib.avs_next_free.argtypes=[C.c_void_p];lib.avs_next_free.restype=None
lib.avs_next_pcm_open.argtypes=[C.c_void_p,C.c_int64,C.c_int64,C.POINTER(C.c_void_p)];lib.avs_next_pcm_open.restype=C.c_void_p
lib.avs_next_pcm_open_repeat.argtypes=lib.avs_next_pcm_open.argtypes;lib.avs_next_pcm_open_repeat.restype=C.c_void_p
lib.avs_next_pcm_pull.argtypes=[C.c_void_p,C.POINTER(C.c_float),C.c_uint32];lib.avs_next_pcm_pull.restype=C.c_int32
lib.avs_next_pcm_close.argtypes=[C.c_void_p];lib.avs_next_pcm_close.restype=None
lib.avs_next_pcm_mix.argtypes=[C.c_void_p,C.c_char_p];lib.avs_next_pcm_mix.restype=C.c_void_p
lib.avs_next_pcm_meters.argtypes=[C.c_void_p];lib.avs_next_pcm_meters.restype=C.c_void_p
from gpu_smoke import check as check_gpu
check_gpu(lib)
from sequence_smoke import check as check_sequence
check_sequence(lib)
h=lib.avs_next_open();assert h
try:
 def call(op,ok=True,**kwargs):
  ptr=lib.avs_next_call(h,json.dumps({'op':op,**kwargs},ensure_ascii=False).encode());assert ptr
  try:r=json.loads(C.string_at(ptr))
  finally:lib.avs_next_free(ptr)
  assert r['ok']==ok,r
  return r.get('state')
 def folder(name,parent=None):return call('add_folder',name=name,parent=parent,lane='lane-1',start=0,duration=5000)['selection'][0]
 f=folder('親');c=folder('子',f);call('reparent',ok=False,id=f,parent=c)
 s=call('add_asset',name='test.png',kind='image',path='test.png');a=s['project']['assets'][0]['id']
 p=call('place',asset=a,parent=c,lane='lane-1',start=0,duration=1000)['selection'][0]
 s=call('delete',ids=[f,c]);assert not s['project']['nodes']
 s=call('undo');assert len(s['project']['nodes'])==3
 s=call('state');assert s['project']['nodes'][-1]['id']==p
 assert s['preview'][0]['id']==p and c in s['preview'][0]['parents']
 rev=s['revision'];call('move',ok=False,ids=[p],delta=10,expected_revision=rev+1)
 assert call('state')['revision']==rev
 s=call('move',ids=[p],delta=10,expected_revision=rev);assert s['revision']==rev+1
 assert not s['preview'];s=call('seek',tick=10);assert s['preview'][0]['id']==p
 s=call('import_legacy',bundle=json.loads((ROOT/'Tests/foundation-fixture.json').read_text()));assert s['project']['read_only'] and len(s['project']['nodes'])==3
 call('delete',ok=False,ids=['folder:f1'])
 call('new');s=call('state');assert not s['project']['nodes']
 # 00.22: actual ABI vector document validation, placement, replacement and undo.
 with tempfile.TemporaryDirectory() as tmp:
  root=pathlib.Path(tmp);a1=root/'first.avsv';a2=root/'second.avsv';bad=root/'bad.avsv'
  doc={'schema':1,'shapes':[{'kind':'rectangle','x':0,'y':0,'w':0.5,'h':1,'rgba':[255,0,0,255]}]}
  a1.write_text(json.dumps(doc));doc['shapes'][0]['kind']='ellipse';a2.write_text(json.dumps(doc));bad.write_text('{"schema":2,"shapes":[]}')
  s=call('add_asset',name='vector',kind='vector',path=str(a1));asset=s['project']['assets'][0]['id']
  s=call('place',asset=asset,parent=None,lane='lane-1',start=0,duration=1000);clip=s['selection'][0];assert s['preview'][0]['source_size']==[960,540]
  s=call('set_transform',id=clip,transform={'x':0.1,'y':0,'scale':1,'rotation':15,'opacity':1});assert s['preview'][0]['transform']['rotation']==15
  rev=s['revision'];call('replace_vector',ok=False,id=asset,path=str(bad),expected_revision=rev);assert call('state')['revision']==rev
  call('replace_vector',ok=False,id=asset,path=str(a2),expected_revision=rev+1)
  s=call('replace_vector',id=asset,path=str(a2),expected_revision=rev);assert s['preview'][0]['path']==str(a2) and s['preview'][0]['id']==clip
  s=call('undo');assert s['preview'][0]['path']==str(a1);s=call('redo');assert s['preview'][0]['path']==str(a2)
  # 00.23: native cubic curve survives the same asset replacement and undo path.
  a3=root/'curve.avsv';curve={'kind':'bezier','x':.25,'y':.25,'w':.5,'h':.5,'rgba':[255,0,0,128],'points':[[0,.5],[.33,.5],[.67,.5],[1,.5]],'stroke':12}
  a3.write_text(json.dumps({'schema':1,'shapes':[curve]}));bad.write_text(json.dumps({'schema':1,'shapes':[{**curve,'stroke':65}]}))
  rev=s['revision'];call('replace_vector',ok=False,id=asset,path=str(bad),expected_revision=rev);assert call('state')['revision']==rev
  s=call('replace_vector',id=asset,path=str(a3),expected_revision=rev);assert s['preview'][0]['path']==str(a3) and s['preview'][0]['id']==clip
  s=call('undo');assert s['preview'][0]['path']==str(a2);s=call('redo');assert s['preview'][0]['path']==str(a3)
  call('new')
 # 00.03: actual native transform, group, lane move, and WAV rendering.
 with tempfile.TemporaryDirectory() as tmp:
  root=pathlib.Path(tmp);src=root/'tone.wav';out=root/'mix.wav'
  with wave.open(str(src),'wb') as w:
   w.setnchannels(1);w.setsampwidth(2);w.setframerate(48000);w.writeframes(struct.pack('<h',16384)*4800)
  s=call('add_asset',name='tone',kind='audio',path=str(src));a=s['project']['assets'][-1]['id']
  x=call('place',asset=a,parent=None,lane='lane-1',start=0,duration=100)['selection'][0]
  y=call('place',asset=a,parent=None,lane='lane-1',start=0,duration=100)['selection'][0]
  s=call('group',ids=[x,y],name='mix');g=s['selection'][0];assert all(n['parent']==g for n in s['project']['nodes'] if n['id'] in (x,y))
  s=call('add_lane',name='2');lane=s['project']['lanes'][-1]['id'];call('move_lane',ids=[g],lane=lane)
  s=call('ungroup',id=g);assert len(s['project']['nodes'])==2 and all(n['lane']=='lane-1' and n['parent'] is None for n in s['project']['nodes'])
  call('render_wave',path=str(out),start=0,duration=100);data=out.read_bytes();assert data[:4]==b'RIFF' and len(data)==56+4800*8
  vals=struct.unpack_from('<ff',data,56);assert abs(vals[0]-0.89125094)<1e-5 and vals[0]==vals[1]
  call('render_wave',ok=False,path=str(out),start=0,duration=100);assert out.read_bytes()==data
  pcm=root/'playback.wav';call('render_wave',path=str(pcm),start=0,duration=100,preview_pcm16=True)
  with wave.open(str(pcm),'rb') as w:
   assert (w.getnchannels(),w.getsampwidth(),w.getframerate(),w.getnframes())==(2,2,48000,4800)
   samples=struct.unpack('<'+'h'*9600,w.readframes(4800));assert max(map(abs,samples))<=29206 and min(samples)>29198
  silent=root/'silence.wav';call('render_wave',path=str(silent),start=200,duration=100,preview_pcm16=True)
  with wave.open(str(silent),'rb') as w:assert w.readframes(4800)==bytes(19200)
  # Combined time+lane move and mixer controls are a single Core transaction each.
  old=call('state');s=call('move',ids=[y],delta=10,lane_delta=1,expected_revision=old['revision']);moved=next(n for n in s['project']['nodes'] if n['id']==y);assert moved['lane']==lane and moved['start']==10
  call('move',ok=False,ids=[y],delta=1,lane_delta=1);assert call('state')['project']==s['project']
  call('undo');assert call('state')['project']==old['project']
  call('move_lane',ids=[y],lane=lane);call('set_lane_balance',id=lane,pan=1,solo=True)
  stereo=root/'solo.wav';call('render_wave',path=str(stereo),start=0,duration=100);d=stereo.read_bytes()
  for i in (0,1023,1024,2048,4799):assert struct.unpack_from('<ff',d,56+i*8)==(0.,0.5)
  call('set_lane_balance',id=lane,pan=0,solo=False)
  call('trim',id=x,start=20,duration=80);s=call('state');assert next(n for n in s['project']['nodes'] if n['id']==x)['source_in']==20
  call('new');src2=root/'rate441.wav';out2=root/'rate48.wav'
  with wave.open(str(src2),'wb') as w:
   w.setnchannels(1);w.setsampwidth(2);w.setframerate(44100);w.writeframes(struct.pack('<h',8192)*4410)
  s=call('add_asset',name='tone441',kind='audio',path=str(src2));a=s['project']['assets'][-1]['id'];call('place',asset=a,parent=None,lane='lane-1',start=0,duration=100)
  call('render_wave',path=str(out2),start=0,duration=100);d2=out2.read_bytes();assert len(d2)==56+4800*8 and abs(struct.unpack_from('<f',d2,56+2400*8)[0]-0.25)<1e-5
  s=call('add_asset',name='image',kind='image',path='test.png');a=s['project']['assets'][-1]['id'];x=call('place',asset=a,parent=None,lane='lane-1',start=0,duration=100)['selection'][0]
  t={'x':0.25,'y':-0.25,'scale':2,'rotation':30,'opacity':0.5};s=call('set_transform',id=x,transform=t);assert s['preview'][-1]['transform']==t
  call('set_transform',ok=False,id=x,transform={**t,'scale':0});s=call('undo');assert s['preview'][-1]['transform']['scale']==1
  # 00.09: legacy serialization remains intact; explicit axis values survive save/load and undo.
  t2={**t,'scale_x':1.5,'scale_y':0.75};s=call('set_transform',id=x,transform=t2);assert s['preview'][-1]['transform']==t2
  call('set_transform',ok=False,id=x,transform={**t2,'scale_y':0});assert call('state')['project']==s['project']
  call('undo');assert 'scale_x' not in call('state')['preview'][-1]['transform'];call('redo');saved=call('state')['project'];assert call('load',project=saved)['preview'][-1]['transform']==t2
  # 00.07: PCM24/32 signed integer sources actually reach the Float32 mixer.
  for width, sample in ((3, bytes([0,0,192])),(4,struct.pack('<i',-1073741824))):
   call('new');source=root/f'pcm{width}.wav';dest=root/f'out{width}.wav'
   with wave.open(str(source),'wb') as w:
    w.setnchannels(1);w.setsampwidth(width);w.setframerate(48000);w.writeframes(sample*4800)
   s=call('add_asset',name=source.name,kind='audio',path=str(source));a=s['project']['assets'][-1]['id'];call('place',asset=a,parent=None,lane='lane-1',start=0,duration=100)
   call('render_wave',path=str(dest),start=0,duration=100);data=dest.read_bytes()
   assert len(data)==56+4800*8
   for i in (0,1023,1024,4799):assert struct.unpack_from('<ff',data,56+i*8)==(-0.5,-0.5)
  # 00.08: full-depth stereo WAVE_FORMAT_EXTENSIBLE PCM24 and IEEE Float32.
  for subtype,bits,samples,expected in ((1,24,bytes([0,0,64,0,0,192]),(0.5,-0.5)),(3,32,struct.pack('<ff',0.25,-0.25),(0.25,-0.25))):
   call('new');source=root/f'ext{bits}.wav';dest=root/f'extout{bits}.wav'
   align=2*(bits//8);guid=struct.pack('<IHH8s',subtype,0,0x10,bytes.fromhex('800000aa00389b71'))
   fmt=struct.pack('<HHIIHHHHI',0xfffe,2,48000,48000*align,align,bits,22,bits,3)+guid
   pcm=samples*4800;body=b'WAVEfmt '+struct.pack('<I',len(fmt))+fmt+b'data'+struct.pack('<I',len(pcm))+pcm
   source.write_bytes(b'RIFF'+struct.pack('<I',len(body))+body)
   s=call('add_asset',name=source.name,kind='audio',path=str(source));a=s['project']['assets'][-1]['id'];call('place',asset=a,parent=None,lane='lane-1',start=0,duration=100)
   call('render_wave',path=str(dest),start=0,duration=100);data=dest.read_bytes()
   for i in (0,1023,1024,4799):assert struct.unpack_from('<ff',data,56+i*8)==expected
  # 00.09: detached PCM pull has byte-identical samples to WAV render for varying block sizes.
  # Last project is the stereo extensible float WAV case. Open before muting the engine.
  err=C.c_void_p();session=lib.avs_next_pcm_open(h,0,100,C.byref(err));assert session and not err.value
  try:
   expected=data[56:];call('set_mix',id='lane-1',gain=0,muted=True)
   chunks=[];frames=0
   for capacity in [17,1024,4096,256]:
    buf=(C.c_float*(capacity*2))();n=lib.avs_next_pcm_pull(session,buf,capacity);assert 0<=n<=capacity
    chunks.append(C.string_at(buf,n*8));frames+=n
    assert all(x==0 for x in buf[n*2:])
   assert frames==4800 and b''.join(chunks)==expected
   assert lib.avs_next_pcm_pull(session,buf,256)==0 and all(x==0 for x in buf)
   assert lib.avs_next_pcm_pull(session,buf,4097)==-1
  finally:lib.avs_next_pcm_close(session)
  err=C.c_void_p();assert not lib.avs_next_pcm_open(h,-1,100,C.byref(err)) and err.value
  try:assert not json.loads(C.string_at(err.value))['ok']
  finally:lib.avs_next_free(err.value)
  # Repeat is opt-in; opening from the last quarter wraps within a single native pull.
  call('set_mix',id='lane-1',gain=1,muted=False)
  err=C.c_void_p();session=lib.avs_next_pcm_open_repeat(h,75,100,C.byref(err));assert session and not err.value
  try:
   repeatbuf=(C.c_float*4096)()
   for _ in range(10):
    assert lib.avs_next_pcm_pull(session,repeatbuf,2048)==2048
    assert all(repeatbuf[i]==(0.25 if i%2==0 else -0.25) for i in range(4096))
  finally:lib.avs_next_pcm_close(session)
  err=C.c_void_p();assert not lib.avs_next_pcm_open_repeat(h,0,99,C.byref(err)) and err.value
  lib.avs_next_free(err.value)
  call('set_mix',id='lane-1',gain=0,muted=True)
  # No 30s output allocation; silence is generated on demand.
  err=C.c_void_p();session=lib.avs_next_pcm_open(h,0,60000,C.byref(err));assert session and not err.value
  try:assert lib.avs_next_pcm_pull(session,buf,256)==256 and all(x==0 for x in buf)
  finally:lib.avs_next_pcm_close(session)
  # 00.11: live control changes on a session opened with a muted WAV lane.
  def pcm_reply(ptr,ok=True):
   assert ptr
   try:result=json.loads(C.string_at(ptr));assert result['ok']==ok,result;return result
   finally:lib.avs_next_free(ptr)
  err=C.c_void_p();session=lib.avs_next_pcm_open(h,0,100,C.byref(err));assert session and not err.value
  try:
   block=(C.c_float*512)()
   assert lib.avs_next_pcm_pull(session,block,256)==256 and all(x==0 for x in block)
   mix=[{'id':'lane-1','gain':1,'pan':0,'muted':False,'solo':False}]
   def update(settings,ok=True):return pcm_reply(lib.avs_next_pcm_mix(session,json.dumps(settings).encode()),ok)
   def meters():return pcm_reply(lib.avs_next_pcm_meters(session))['meters']
   update(mix);assert lib.avs_next_pcm_pull(session,block,256)==256
   assert 0<block[0]<0.01 and abs(block[478]-0.25)<1e-6 and block[510]==0.25 and block[511]==-0.25
   assert meters()['master']==[0.25,0.25] and meters()['lanes']['lane-1']==[0.25,0.25]
   update([{**mix[0],'pan':2}],False);update(mix+mix,False)
   assert lib.avs_next_pcm_pull(session,block,256)==256 and block[0]==0.25 and block[1]==-0.25
   update([{**mix[0],'pan':1}]);assert lib.avs_next_pcm_pull(session,block,256)==256
   assert block[0]>0 and block[510]==0 and block[511]==-0.25
   update([{**mix[0],'muted':True}]);assert lib.avs_next_pcm_pull(session,block,256)==256
   assert all(x==0 for x in block[480:]);assert lib.avs_next_pcm_pull(session,block,256)==256 and all(x==0 for x in block)
   assert meters()['master']==[0,0]
  finally:lib.avs_next_pcm_close(session)
  print('[PASS] live muted lane activation, gain ramp, pan, atomic rejected controls and generated PCM meters')
  # 00.12: independent libopus fixture, non-frame-aligned encoder flush and bounded decode.
  call('new'); external=ROOT/'Tests/tone4801.opus'; dest=root/'external_mix.wav'
  a=call('add_asset',name='tone.opus',kind='audio',path=str(external))['project']['assets'][0]['id']
  call('place',asset=a,parent=None,lane='lane-1',start=0,duration=101)
  call('render_wave',path=str(dest),start=0,duration=101)
  samples=struct.unpack('<'+'f'*(4848*2),dest.read_bytes()[56:]);assert max(map(abs,samples))>0.1
  assert all(x==0 for x in samples[4801*2:]);assert all(samples[i]==samples[i+1] for i in range(0,len(samples),2))
  call('new'); src=root/'partial.wav'
  with wave.open(str(src),'wb') as w:
   w.setnchannels(1);w.setsampwidth(2);w.setframerate(48000);w.writeframes(struct.pack('<h',12000)*4801)
  before=src.read_bytes();encoded=root/'compact.opus'
  call('convert_opus',source=str(src),path=str(encoded));assert encoded.read_bytes()[:4]==b'OggS' and src.read_bytes()==before
  original=encoded.read_bytes();call('convert_opus',ok=False,source=str(src),path=str(encoded));assert encoded.read_bytes()==original
  a=call('add_asset',name='compact.opus',kind='audio',path=str(encoded))['project']['assets'][0]['id'];call('place',asset=a,parent=None,lane='lane-1',start=0,duration=101)
  mix=root/'compact_mix.wav';call('render_wave',path=str(mix),start=0,duration=101);samples=struct.unpack('<'+'f'*(4848*2),mix.read_bytes()[56:]);assert all(x==0 for x in samples[4801*2:])
  mixed=root/'mix.opus';call('render_opus',path=str(mixed),start=0,duration=101);assert mixed.read_bytes()[:4]==b'OggS'
  call('new');broken=root/'broken.opus';broken.write_bytes(original[:len(original)//2]);a=call('add_asset',name='broken.opus',kind='audio',path=str(broken))['project']['assets'][0]['id'];call('place',asset=a,parent=None,lane='lane-1',start=0,duration=101)
  call('render_wave',ok=False,path=str(root/'bad.wav'),start=0,duration=101);assert not (root/'bad.wav').exists()
  print('[PASS] independent Opus fixture, compact import, exact tail, mixed export, overwrite and truncated input rejection')
  call('new');source=ROOT/'Tests/avi-profile.avi'
  s=call('add_asset',name='video.avi',kind='video',path=str(source));a=s['project']['assets'][0];assert a['legacy']['duration_ms']==167 and [a['legacy']['width'],a['legacy']['height']]==[32,24]
  call('place',asset=a['id'],parent=None,lane='lane-1',start=10,duration=200)
  s=call('seek',tick=44);assert s['preview'][0]['source_time']==[34,1000] and s['preview'][0]['source_size']==[32,24]
  old=s['project'];del old['assets'][0]['legacy']['width'];del old['assets'][0]['legacy']['height'];call('load',project=old);s=call('seek',tick=44);assert s['preview'][0]['source_size']==[32,24]
  v=s['preview'][0];t={**v['transform'],'x':0.25,'scale_x':0.5};rev=s['revision'];s=call('set_transform',id=v['id'],transform=t,expected_revision=rev);assert s['preview'][0]['transform']['x']==0.25
  s=call('undo');assert s['preview'][0]['transform']['x']==v['transform']['x']
  mix=root/'avi_mix.wav';call('render_wave',path=str(mix),start=10,duration=200)
  raw=mix.read_bytes()[56:];assert struct.unpack_from('<2f',raw)==(1200/32768,-1200/32768) and not any(raw[6400*8:])
  invalid=root/'invalid.avi';invalid.write_bytes(source.read_bytes()[:-1]);call('add_asset',ok=False,name='bad.avi',kind='video',path=str(invalid))
  print('[PASS] actual AVI import, source time, embedded PCM, truncated rejection')
  # 00.20: compare actual PCM bytes before/after a multi-clip split, including fractional tick rate.
  call('new');src=root/'split_ramp.wav'
  with wave.open(str(src),'wb') as w:
   w.setnchannels(1);w.setsampwidth(2);w.setframerate(48000);w.writeframes(struct.pack('<'+'h'*10000,*[(i%2000)-1000 for i in range(10000)]))
  a=call('add_asset',name='ramp',kind='audio',path=str(src))['project']['assets'][0]['id']
  for rate in (1000,44100):
   p=call('state')['project'];p['tick_rate']=rate;p['nodes']=[];call('load',project=p)
   x=call('place',asset=a,parent=None,lane='lane-1',start=1,duration=100)['selection'][0]
   y=call('place',asset=a,parent=None,lane='lane-1',start=3,duration=100)['selection'][0]
   call('trim',id=y,start=7,duration=96)
   s=call('state');rev=s['revision'];before=s['project']['nodes'];first=root/f'split_before_{rate}.wav';second=root/f'split_after_{rate}.wav'
   call('render_wave',path=str(first),start=0,duration=110)
   call('split',ok=False,ids=[x,y],tick=2,expected_revision=rev);assert call('state')['project']['nodes']==before
   s=call('split',ids=[x,y],tick=51,expected_revision=rev);assert s['revision']==rev+1 and len(s['project']['nodes'])==4
   assert [n['source_in'] for n in s['project']['nodes']]==[0,50,4,48]
   call('render_wave',path=str(second),start=0,duration=110);assert first.read_bytes()==second.read_bytes()
   assert call('undo')['project']['nodes']==before;assert len(call('redo')['project']['nodes'])==4
  print('[PASS] actual split atomicity, undo/redo and sample-identical WAV at integer and fractional tick rates')


 # 00.21: duplicate selected clips, retaining the same source data and relative timing.
 call('new');a=call('add_asset',name='image',kind='image',path='test.png')['project']['assets'][0]['id']
 x=call('place',asset=a,parent=None,lane='lane-1',start=100,duration=400)['selection'][0]
 call('trim',id=x,start=150,duration=350)
 y=call('place',asset=a,parent=None,lane='lane-1',start=300,duration=100)['selection'][0]
 before=call('state');rev=before['revision'];call('duplicate_clips',ok=False,ids=[x,y],tick=500,expected_revision=rev+1)
 assert call('state')['project']==before['project']
 s=call('duplicate_clips',ids=[y,x,x],tick=700,expected_revision=rev)
 assert s['revision']==rev+1 and s['project']['assets']==before['project']['assets']
 assert len(s['project']['nodes'])==4 and len(s['selection'])==2
 for old,new in zip(before['project']['nodes'],s['project']['nodes'][2:]):
  assert new['id']!=old['id'] and new==dict(old,id=new['id'],start=old['start']+550)
 assert call('undo')['project']['nodes']==before['project']['nodes']
 assert len(call('redo')['project']['nodes'])==4
 print('[PASS] actual duplicate clips: source references, relative offsets, atomicity and undo/redo')
 # 00.24: folder-scoped editable PNG layers, node visibility, immutable image replacement and legacy defaults.
 import zlib
 def write_png(path, color, width=16, height=9):
  def chunk(tag,data):return struct.pack('>I',len(data))+tag+data+struct.pack('>I',zlib.crc32(tag+data)&0xffffffff)
  raw=b''.join(b'\x00'+bytes(color)*width for _ in range(height))
  path.write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',width,height,8,6,0,0,0))+chunk(b'IDAT',zlib.compress(raw))+chunk(b'IEND',b''))
 call('new')
 with tempfile.TemporaryDirectory() as tmp:
  folder=call('add_folder',name='画像キャンバス',parent=None,lane='lane-1',start=0,duration=1000)['selection'][0]
  first=pathlib.Path(tmp)/'layer-1.png';second=pathlib.Path(tmp)/'layer-2.png';bad=pathlib.Path(tmp)/'bad.png'
  write_png(first,(220,80,80,255));write_png(second,(80,160,220,160));bad.write_bytes(b'not-png')
  call('add_image_layer',ok=False,name='invalid',path=str(bad),parent=folder,lane='lane-1',start=0,duration=1000)
  state=call('add_image_layer',name='Layer 1',path=str(first),parent=folder,lane='lane-1',start=0,duration=1000)
  layer=state['selection'][0];asset=next(a['id'] for a in state['project']['assets'] if a['path']==str(first))
  assert state['project']['nodes'][-1]['parent']==folder and state['project']['nodes'][-1]['visible'] is True
  assert len(state['preview'])==1 and state['preview'][0]['id']==layer
  rev=state['revision'];call('set_node_visibility',ok=False,id=layer,visible=False,expected_revision=rev+1)
  assert call('state')['preview']
  state=call('set_node_visibility',id=layer,visible=False,expected_revision=rev);assert not state['preview']
  state=call('undo');assert state['preview']
  rev=state['revision'];call('replace_image',ok=False,id=asset,path=str(second),expected_revision=rev+1)
  assert next(a['path'] for a in call('state')['project']['assets'] if a['id']==asset)==str(first)
  state=call('replace_image',id=asset,path=str(second),expected_revision=rev)
  assert next(a['path'] for a in state['project']['assets'] if a['id']==asset)==str(second)
  state=call('undo');assert next(a['path'] for a in state['project']['assets'] if a['id']==asset)==str(first)
  old=state['project'];del old['nodes'][0]['visible'];state=call('load',project=old);assert state['project']['nodes'][0]['visible'] is True
  state=call('set_node_visibility',id=folder,visible=False);assert not state['preview']
 print('[PASS] actual folder image layers: PNG validation, folder identity, visibility, replacement, undo and legacy defaults')

 print('[PASS] actual C ABI group/lane/transform/WAV peak and overwrite rejection; PCM and extensible source mixing; detached PCM pull')

 print('[PASS] actual C ABI, UTF-8, nesting, cycle rejection, delete/undo and read-only legacy import')
finally:lib.avs_next_close(h)
