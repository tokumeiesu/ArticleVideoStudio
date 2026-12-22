"""Actual approved CPU torch waveform graph, file transport (no music model)."""
import base64, hashlib, io, json, os, struct, tempfile, unittest, wave
from pathlib import Path
from unittest.mock import patch
from comfy_audio470 import CODE,request,fixture,MODULE,desktop,g,torch,nt,ImageTensorE11c4b

class FileAudio(unittest.TestCase):
 def test_file_dispatch_and_pcm(self):
  with tempfile.TemporaryDirectory() as tmp:
   base=Path(tmp);desc={'packages':[{'name':'torch','version':torch.__version__}]};key=hashlib.sha256(json.dumps(desc,sort_keys=True,separators=(',',':')).encode()).hexdigest();root=base/'torch-wheel-cache-v1'/key;root.mkdir(parents=True);lock=fixture(root,CODE);job=base/'job';job.mkdir();prev=Path.cwd()
   try:
    os.chdir(job);q=request();q.update(op='torch_custom_plan',descriptor=desc,audio_file471=True)
    with patch.object(nt,'record',return_value=desc),patch.object(nt,'execute',side_effect=lambda *a,custom=None,**kw:custom(torch)):
     plan=desktop.torch_custom(q,base);self.assertEqual(plan['audio_max_seconds471'],180);self.assertFalse((job/'avs-audio471.wav').exists())
     for rate,frames,ch in [(8000,1,1),(24000,65537,2),(48000,48000*180,2)]:
      q['workflow']['a']['inputs'].update(rate=rate,frames=frames,channels=ch)
      with self.assertRaises(ValueError):desktop.torch_custom(dict(q,op='torch_custom_execute',lock=lock),base)
      result=desktop.torch_custom(dict(q,op='torch_custom_execute',lock=lock,approved=True),base);self.assertTrue(result['audio_executed470']);self.assertLess(len(json.dumps(result)),16384)
      o=result['outputs'][0];file=job/o['wav_file471'];self.assertNotIn('wav',o);self.assertEqual(file.stat().st_size,44+frames*ch*2);self.assertEqual(o['wav_size471'],file.stat().st_size);self.assertEqual(o['wav_sha256471'],hashlib.sha256(file.read_bytes()).hexdigest())
      with wave.open(str(file)) as w:
       self.assertEqual((w.getframerate(),w.getnframes(),w.getnchannels(),w.getsampwidth()),(rate,frames,ch,2));left=frames
       while left:
        n=min(65536,left);self.assertEqual(w.readframes(n),(struct.pack('<h',8192) if ch==1 else struct.pack('<hh',8192,-8192))*n);left-=n
      if frames<720000:
       inline=desktop.torch_custom(dict(q,op='torch_custom_execute',lock=lock,approved=True,audio_file471=False),base)['outputs'][0];self.assertEqual(file.read_bytes(),base64.b64decode(inline['wav']))
      # Existing file never overwritten by an identical second job.
      with self.assertRaises(FileExistsError):desktop.torch_custom(dict(q,op='torch_custom_execute',lock=lock,approved=True),base)
      self.assertEqual(o['wav_sha256471'],hashlib.sha256(file.read_bytes()).hexdigest());file.unlink()
      print('WAV',rate,frames,ch,o['wav_size471'],'JSON',len(json.dumps(result)))
   finally:os.chdir(prev)
 def test_boundary_and_failure(self):
  with tempfile.TemporaryDirectory() as tmp:
   p=Path(tmp)/'avs-audio471.wav';t=ImageTensorE11c4b(torch,'torch');rate=8000
   for w in (torch.zeros(1,1,rate*180+1),torch.zeros(1,1,65537)):
    if w.shape[-1]==65537:w[0,0,-1]=float('nan')
    with self.assertRaises(ValueError):g.wav_file471({'waveform':w,'sample_rate':rate},t,p)
    self.assertFalse(p.exists())
   w=torch.zeros(1,1,2);target=Path(tmp)/'keep';target.write_bytes(b'unchanged');p.symlink_to(target)
   with self.assertRaises(FileExistsError):g.wav_file471({'waveform':w,'sample_rate':rate},t,p)
   self.assertEqual(target.read_bytes(),b'unchanged')
 def test_connections(self):
  root=Path(__file__).resolve().parents[1];lib=root/'Flutter/lib'
  for file,tokens in {'environment_embedded_python.dart':['audio_file471','wav_sha256471','followLinks:false','file.openRead(0,size)','Duration(minutes:15)','o[\'wav_bytes471\']=wav'],'ai_production.dart':["o['wav_bytes471'] as Uint8List"],'generation_analysis.dart':['frames>rate*180'],'generated_audio_preview470.dart':['await compute(previewPcm471,a)','engine.addAudioDataStream(s,stereo)']}.items():
   for token in tokens:self.assertIn(token,(lib/file).read_text())
  self.assertIn('duration<=p.tick_rate*180,"generated audio format',(root/'Core/avs_core/src/lib.rs').read_text())
if __name__=='__main__':unittest.main()
