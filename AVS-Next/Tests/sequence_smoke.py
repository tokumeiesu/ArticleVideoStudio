"""Native sequence contract, optional actual GPU PNG output."""
import ctypes as C,json,pathlib,tempfile,struct,wave,shutil,subprocess
from gpu_smoke import png

def check(lib,hardware=False):
 lib.avs_next_open.restype=C.c_void_p
 lib.avs_next_close.argtypes=[C.c_void_p];lib.avs_next_close.restype=None
 lib.avs_next_call.argtypes=[C.c_void_p,C.c_char_p];lib.avs_next_call.restype=C.c_void_p
 lib.avs_next_free.argtypes=[C.c_void_p];lib.avs_next_free.restype=None
 h=lib.avs_next_open();assert h
 try:
  def call(op,ok=True,**kw):
   ptr=lib.avs_next_call(h,json.dumps({'op':op,**kw}).encode());assert ptr
   try:r=json.loads(C.string_at(ptr))
   finally:lib.avs_next_free(ptr)
   assert r['ok']==ok,r
   return r.get('state')
  with tempfile.TemporaryDirectory() as tmp:
   root=pathlib.Path(tmp);src=root/'red.png';png(src,[255,0,0,255]);dest=root/'sequence'
   args=dict(path=str(dest),start=0,duration=134,fps=30,width=4,height=4)
   def export(ok=True,**changes):return call('render_sequence',ok,**{**args,**changes})
   def place(kind,path,start,duration):
    a=call('add_asset',name=path.name,kind=kind,path=str(path))['project']['assets'][-1]['id']
    return call('place',asset=a,parent=None,lane='lane-1',start=start,duration=duration)['selection'][0]
   export(False);assert not dest.exists()
   movie=root/'movie';movie_args={**args,'path':str(movie)}
   call('render_movie',False,**movie_args);assert not movie.exists()
   place('image',src,33,34)
   # 25 fps, a duration over 60 seconds and 1025 px are all valid
   # under the current frame scheduler/8K limit. Actual invalid inputs
   # must fail before any GPU dispatch or output.
   export(False,fps=23);export(False,duration=0);export(False,width=8193)
   assert not dest.exists() and not (root/'.sequence.partial').exists()
   v=place('video',root/'unsupported.mp4',1,1);export(False);call('delete',ids=[v]);assert not dest.exists()
   dest.mkdir();(dest/'keep').write_text('original');export(False);assert (dest/'keep').read_text()=='original';(dest/'keep').unlink();dest.rmdir()
   for op in ('render_sequence','render_movie'):
    job=root/('.export-job-'+op);job.mkdir();(job/'cancel').touch()
    cancelled=root/('cancelled-'+op)
    call(op,False,**{**args,'path':str(cancelled),'control':str(job)})
    assert not cancelled.exists() and not (root/('.'+cancelled.name+'.partial')).exists()
    assert (job/'progress.txt').read_text()=='0 0\n'
   print('[PASS] PNG sequence/AVI FFI validation and pre-cancel (no GPU dispatch)')
   call('new');mesh=root/'cube.avsm';mesh2=root/'pyramid.avsm';doc={'schema':1,'primitive':'cube','rotation':[0,0,0],'scale':[1,1,1],'rgb':[200,100,50]};mesh.write_text(json.dumps(doc));mesh2.write_text(json.dumps({**doc,'primitive':'pyramid'}))
   node=place('model3d',mesh,0,100);st=call('state');asset=st['project']['assets'][-1]['id'];assert st['preview'][0]['source_size']==[960,540]
   call('replace_mesh',False,id=asset,path=str(mesh2),expected_revision=st['revision']+1)
   st2=call('replace_mesh',id=asset,path=str(mesh2),expected_revision=st['revision']);assert st2['project']['assets'][-1]['path']==str(mesh2)
   call('undo');assert call('state')['project']['assets'][-1]['path']==str(mesh)
   call('redo');assert call('state')['project']['assets'][-1]['path']==str(mesh2)
   call('set_transform',id=node,transform={'x':0,'y':0,'scale':1,'rotation':0,'opacity':.5})
   bad=root/'bad.avsm';bad.write_text(json.dumps({**doc,'scale':[0,1,1]}));call('add_asset',False,name='bad',kind='model3d',path=str(bad))
   if hardware:
    call('render_sequence',path=str(root/'mesh-seq'),start=0,duration=100,fps=30,width=96,height=54)
    call('render_movie',path=str(root/'mesh-movie'),start=0,duration=100,fps=30,width=96,height=54)
    assert (root/'mesh-seq'/'frame-000000.png').is_file() and (root/'mesh-movie'/'movie.avi').is_file()
   print('[PASS] actual AVSM metadata, replace/undo/redo, placement and invalid mesh rejection')
   call('new');place('image',src,33,34)
   if not hardware:return
   before=call('state')['project'];export();assert call('state')['project']==before
   manifest=json.loads((dest/'sequence.json').read_text());assert [f['tick'] for f in manifest['frames']]==[0,33,66,100,133];assert manifest['adapter'] and 'Cpu' not in manifest['adapter'].split(' / ')[-1]
   frames=[(dest/f['file']).read_bytes() for f in manifest['frames']];assert all(x.startswith(b'\x89PNG\r\n\x1a\n') for x in frames);assert frames[0]==frames[3]==frames[4] and frames[1]==frames[2] and frames[0]!=frames[1]
   export(False);assert (dest/'sequence.json').is_file()
   pal=root/'sequence-25fps';export(path=str(pal),fps=25)
   pal_meta=json.loads((pal/'sequence.json').read_text())
   assert pal_meta['fps']==25 and [f['tick'] for f in pal_meta['frames']]==[0,40,80,120]
   # 134ms requested at 30fps => five frames, 8000 samples per channel, tail silence.
   tone=root/'tone.wav'
   with wave.open(str(tone),'wb') as w:
    w.setparams((1,2,48000,0,'NONE','not compressed'));w.writeframes(struct.pack('<6432h',*([8192]*6432)))
   place('audio',tone,0,134)
   job=root/'.export-job-movie';job.mkdir()
   before=call('state')['project'];call('render_movie',**movie_args,control=str(job));assert call('state')['project']==before
   assert (job/'progress.txt').read_text().splitlines()==['5 5']
   metadata=json.loads((movie/'movie.json').read_text());assert metadata['frames']==5 and metadata['audio_frames']==8000 and metadata['intermediate_png'] is False and metadata['adapter'] and not (movie/'sequence').exists()
   avi=(movie/'movie.avi').read_bytes();assert avi[:4]==b'RIFF' and avi[8:12]==b'AVI '
   assert struct.unpack_from('<I',avi,4)[0]+8==len(avi)
   movi=avi.index(b'movi');idx=avi.index(b'idx1',movi);assert struct.unpack_from('<I',avi,idx+4)[0]==160
   audio=[]
   for i in range(10):
    tag,flags,offset,size=struct.unpack_from('<4sIII',avi,idx+8+i*16);pos=movi+offset
    assert avi[pos:pos+4]==tag and struct.unpack_from('<I',avi,pos+4)[0]==size and flags==16
    if tag==b'01wb':audio.extend(struct.unpack('<'+str(size//2)+'h',avi[pos+8:pos+8+size]))
    else:assert tag==b'00dc' and avi[pos+8:pos+10]==b'\xff\xd8'
   assert len(audio)==16000 and all(8190<=x<=8194 for x in audio[:12864]) and all(x==0 for x in audio[12864:])
   if shutil.which('ffprobe'):
    info=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_streams','-of','json',str(movie/'movie.avi')]))
    assert [s['codec_name'] for s in info['streams']]==['mjpeg','pcm_s16le']
    assert info['streams'][0]['nb_frames']=='5' and info['streams'][1]['sample_rate']=='48000'
   call('render_movie',False,**movie_args);assert (movie/'movie.avi').is_file()
   print('[PASS] actual AVS AVI video/audio interleave, index, exact PCM padding and no overwrite')
   call('new');source=pathlib.Path(__file__).resolve().parent/'avi-profile.avi';place('video',source,0,166)
   roundtrip=root/'roundtrip';call('render_movie',path=str(roundtrip),start=0,duration=166,fps=30,width=32,height=24)
   if shutil.which('ffmpeg'):
    pcm=subprocess.check_output(['ffmpeg','-v','error','-i',str(roundtrip/'movie.avi'),'-map','0:a:0','-f','s16le','-']);assert len(pcm)==32000
    first=struct.unpack_from('<2h',pcm);assert abs(first[0]-1200)<=2 and abs(first[1]+1200)<=2
    rgb=subprocess.check_output(['ffmpeg','-v','error','-i',str(roundtrip/'movie.avi'),'-map','0:v:0','-pix_fmt','rgb24','-f','rawvideo','-']);n=32*24*3
    assert len(rgb)==5*n and all(rgb[i*n:(i+1)*n]!=rgb[(i+1)*n:(i+2)*n] for i in range(4))
   print('[PASS] actual AVI source -> GPU -> AVI export')

   bad=root/'broken.png';bad.write_bytes(b'broken');place('image',bad,100,34)
   failed=root/'failed';export(False,path=str(failed));assert not failed.exists() and not (root/'.failed.partial').exists()
   failed_movie=root/'failed-movie';call('render_movie',False,**{**movie_args,'path':str(failed_movie)});assert not failed_movie.exists() and not (root/'.failed-movie.partial').exists()
   print('[PASS] actual GPU PNG sequence and failed-export cleanup:',manifest['adapter'])
   call('new');v=root/'native.avsv';v.write_text(json.dumps({'schema':1,'shapes':[{'kind':'triangle','x':0,'y':0,'w':1,'h':1,'rgba':[0,255,0,255]}]}));place('vector',v,0,100)
   vseq=root/'vector-seq';call('render_sequence',path=str(vseq),start=0,duration=100,fps=30,width=16,height=9)
   assert len(json.loads((vseq/'sequence.json').read_text())['frames'])==3
   assert (vseq/'frame-000000.png').read_bytes()==(vseq/'frame-000002.png').read_bytes()
   vmovie=root/'vector-movie';call('render_movie',path=str(vmovie),start=0,duration=100,fps=30,width=16,height=9)
   assert json.loads((vmovie/'movie.json').read_text())['frames']==3
   print('[PASS] actual AVSV -> GPU -> PNG/AVI export')

 finally:lib.avs_next_close(h)
