"""Real copied Teto worker + real verification/conversion with fixture CORE/host.
Not actual voicebank or actual OpenUtau synthesis.
"""
import json, pathlib, runpy, shutil, subprocess, sys, tempfile, wave
ROOT=pathlib.Path(__file__).resolve().parents[1]; assets=ROOT/'Flutter/assets'; env=assets/'environment';daw=assets/'daw_runtime'
M=runpy.run_path(str(env/'runtime_install.py'));O=runpy.run_path(str(daw/'MidiR129a/openutau.py'))
FAKE='''import types, math
class Onnxruntime:
 @staticmethod
 def load_once(**k): return None
class OpenJtalk:
 def __init__(self,*a):pass
class VoiceModelFile:
 @staticmethod
 def open(p):return VoiceModelFile()
 def __enter__(self):return self
 def __exit__(self,*a):pass
 metas=[types.SimpleNamespace(styles=[types.SimpleNamespace(id=2),types.SimpleNamespace(id=3)])]
class Synthesizer:
 def __init__(self,*a,**k):pass
 def load_voice_model(self,m):pass
 def create_audio_query(self,text,sid):
  assert text in ('こんにちは。','おはよう。') and sid==2
  moras=[types.SimpleNamespace(text=x,pitch=math.log(220+i*10),vowel='a',consonant_length=.05,vowel_length=.12) for i,x in enumerate(['コ','ン','ニ','チ','ワ'])]
  return types.SimpleNamespace(accent_phrases=[types.SimpleNamespace(moras=moras,pause_mora=None)])
'''
HOST=f'''#!{sys.executable}
import json,sys,wave,pathlib
p=pathlib.Path(sys.argv[3]);arg=sys.argv[2]
if arg=='--list':p.write_text(json.dumps({{'singers':[{{'id':'fixture','name':'Teto fixture'}}],'phonemizers':['OpenUtau.Plugin.Builtin.JapaneseVCVPhonemizer']}}))
else:
 d=json.loads(pathlib.Path(arg).read_text());notes=d['voice_parts'][0]['notes'];assert len(notes)==5 and notes[0]['lyric']=='こ';assert all(n['duration']>0 for n in notes)
 with wave.open(str(p),'wb') as w:w.setparams((2,2,44100,0,'NONE','not compressed'));w.writeframes(b'\\x01\\x00\\x02\\x00'*441)
'''
with tempfile.TemporaryDirectory() as td:
 t=pathlib.Path(td);voice=t/'voice';voice.mkdir();stage=t/'stage';site=stage/'site/voicevox_core';site.mkdir(parents=True);(site/'__init__.py').touch();(site/'blocking.py').write_text(FAKE)
 v=stage/'voicevox';(v/'dict').mkdir(parents=True);(v/'dict/sys.dic').write_bytes(b'fixture');(v/'onnx.dll').write_bytes(b'fixture');(v/'0.vvm').write_bytes(b'fixture')
 manifest=v/'manifest.json';manifest.write_text(json.dumps({'schema':1,'onnxruntime':'onnx.dll','dictionary':'dict','models':[{'file':'0.vvm','sha256':M['digest'](v/'0.vvm'),'styles':[2,3],'credit':'fixture','license':'fixture'}]}))
 plan=[['repo','tag',str(i),'a'*64] for i in range(4)];(stage/'upstream.json').write_text(json.dumps(plan));ident=M['H']['hashlib'].sha256(json.dumps(plan,separators=(',',':')).encode()).hexdigest();M['publish'](stage,voice/M['VOICE_TAG'],ident,manifest)
 ou=t/'ou';base=ou/'openutau';(base/'host').mkdir(parents=True);(base/'voicebanks').mkdir();exe=base/'host/AvsOpenUtauHost';exe.write_text(HOST);exe.chmod(0o700);base_sha=O['seal'](base)
 (ou/'receipt.json').write_text(json.dumps({'commit':'a60ca5830b9064556157245d4bf8f5920d93e5f8','rid':'linux-x64','manifestSha256':base_sha}))
 bank=t/'bank';shutil.copytree(base,bank);(bank/'manifest.json').unlink();(bank/'voicebanks/fixture').mkdir();(bank/'voicebanks/fixture/character.txt').write_text('name=Teto fixture');sha=O['seal'](bank);bundle=ou/'openutau-voices'/sha/'bundle';bundle.parent.mkdir(parents=True);bank.rename(bundle)
 (ou/'teto-receipt.json').write_text(json.dumps({'source':'https://kasaneteto.jp/assets/download/utau/TETO-OUset240323.zip','license':'https://kasaneteto.jp/guideline/voice.html','baseManifestSha256':base_sha,'manifestSha256':sha}))
 scripts=t/'scripts';scripts.mkdir()
 for f in ['teto_probe.py','PythonVoiceR117/teto_speech.py','MidiR129a/openutau.py','MidiR129a/expression.py','MidiR128/worker.py','MidiR121/worker.py']:
  dst=scripts/f;dst.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(daw/f,dst)
 shutil.copy2(env/'voice_worker.py',scripts/'PythonVoiceR117/worker.py');(scripts/'environment').mkdir()
 for f in ['llama_install.py','runtime_install.py','voice_run.py','aivis_install.py','inference_budget.py']:shutil.copy2(env/f,scripts/'environment'/f)
 def launch(name,mode='probe',request=None):
  job=t/name;job.mkdir()
  if request is not None:(job/'request.json').write_text(json.dumps(request,ensure_ascii=False))
  p=subprocess.Popen([sys.executable,'-I','-S','-B','-u',str(scripts/'teto_probe.py'),str(voice),str(ou),'linux-x64',str(job),mode],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.PIPE)
  try:
   code=p.wait(timeout=30);return code,p.stdout.read().decode(),p.stderr.read().decode(),job
  finally:
   p.stdin.close()
   if p.poll() is None:p.kill();p.wait()
 code,out,err,job=launch('job');assert code==0,(out,err)
 with wave.open(str(job/'speech.wav')) as w:assert w.getnframes()==441 and w.readframes(1)==b'\x01\x00\x02\x00'
 receipt=json.loads((ou/'teto-speech-receipt.json').read_text());assert receipt['bundleManifestSha256']==sha and receipt['wav']['frames']==441
 print('[PASS] copied legacy Teto worker: Japanese prosody -> real score conversion -> fixture host -> PCM verification and bound receipt')
 code,out,err,job=launch('catalogue','voices');assert code==0,(out,err)
 assert json.loads((job/'voices.json').read_text())[0]['styles'][0]['id']==0
 before=(ou/'teto-speech-receipt.json').read_bytes()
 for i,gain in enumerate((0,0.5,2)):
  code,out,err,job=launch('speech'+str(i),'synthesize',{'text':'おはよう。','speed':1.5,'volume':gain});assert code==0,(out,err)
  with wave.open(str(job/'speech.wav')) as w:
   assert w.getnframes()==441 and w.readframes(1)==__import__('struct').pack('<hh',round(gain),round(gain*2))
  assert (ou/'teto-speech-receipt.json').read_bytes()==before
 print('[PASS] Teto verified catalogue, distinct utterance, gain 0/0.5/2, probe receipt unchanged')
 for i,request in enumerate([{'text':'あ'*400,'speed':1,'volume':1},{'text':'test','speed':True,'volume':1},{'text':'test','speed':1,'volume':1,'endpoint':'bad'}]):
  code,out,err,_=launch('bad'+str(i),'synthesize',request);assert code!=0
 print('[PASS] Teto UTF-8 length, invalid speed and unexpected request field rejected')
 (bundle/'voicebanks/fixture/character.txt').write_text('changed');code,out,err,_=launch('tamper');assert code!=0 and 'contents changed' in err
 print('[PASS] Teto sealed bank tamper rejected before render')
