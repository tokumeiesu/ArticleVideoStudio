"""Actual helper + copied synthesis worker, using local fixtures, not real models."""
import json,pathlib,runpy,stat,tempfile,zipfile,subprocess,sys,wave
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1];assets=ROOT/'Flutter/assets/environment'
m=runpy.run_path(str(assets/'runtime_install.py'));g=m['voice'].__globals__
def zip_fixture(p,entries):
 with zipfile.ZipFile(p,'w') as z:
  for name,content in entries.items():
   i=zipfile.ZipInfo(name);i.create_system=3;i.external_attr=(stat.S_IFREG|0o700)<<16;z.writestr(i,content)
 return p
for rid,(wheel,ort) in m['VOICE_RIDS'].items():
 with patch.dict(g,{'official_digest':lambda *args:'a'*64}):plan=m['voice_plan'](rid)
 assert len(plan)==4 and wheel in plan[0][2] and ort in plan[1][2] and plan[2][3]==m['VVM_SHA'] and plan[3][3]==m['DICT_SHA']
repo='VOICEVOX/voicevox_core';tag='0.16.4';name='fixture.whl';url=f'https://github.com/{repo}/releases/download/{tag}/{name}'
raw={'tag_name':tag,'draft':False,'prerelease':False,'assets':[{'name':name,'browser_download_url':url,'digest':'sha256:'+'a'*64,'size':10}]}
assert m['asset_digest'](repo,tag,name,raw)=='a'*64
for key,value in [('browser_download_url','https://example.org/a'),('digest',None),('size',0),('size',True)]:
 bad=json.loads(json.dumps(raw));bad['assets'][0][key]=value
 try:m['asset_digest'](repo,tag,name,bad)
 except ValueError:pass
 else:raise AssertionError(key)
print('[PASS] five ABI mappings and official metadata validation')
with tempfile.TemporaryDirectory() as tmp:
 t=pathlib.Path(tmp);root=t/'whisper';root.mkdir()
 z=zip_fixture(t/'whisper.zip',{'bin/whisper-cli.exe':'#!/bin/sh\n[ "$1" = --help ]\n'})
 with patch.dict(g,{'acquire':lambda *args:z,'WHISPER_SHA':m['digest'](z)}):
  m['whisper'](root,'win-x64');m['whisper'](root,'win-x64')
  (root/m['WHISPER_TAG']/'bin/whisper-cli.exe').write_text('tampered')
  try:m['whisper'](root,'win-x64')
  except ValueError:pass
  else:raise AssertionError('tampered runtime accepted')
 print('[PASS] Whisper actual installer fixture CLI, offline reuse and tamper rejection')
 fake='''import io, wave, types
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
 def create_audio_query(self,text,sid):return types.SimpleNamespace()
 def synthesis(self,q,sid):
  assert q.output_sampling_rate==24000 and not q.output_stereo
  b=io.BytesIO()
  with wave.open(b,'wb') as w:
   w.setparams((1,2,24000,0,'NONE','not compressed'));w.writeframes(b'\\x01\\x00'*240)
  return b.getvalue()
'''
 wheel=zip_fixture(t/'core.whl',{'voicevox_core/__init__.py':'','voicevox_core/blocking.py':fake})
 ort=zip_fixture(t/'ort.tgz',{'lib/voicevox_onnxruntime.dll':b'fake'})
 vvm=zip_fixture(t/'0.vvm',{'metas.json':json.dumps([{'name':'四国めたん','styles':[{'name':'ノーマル','id':2}]},{'name':'ずんだもん','styles':[{'name':'ノーマル','id':3}]}]).encode()})
 dic=zip_fixture(t/'dict.tar.gz',{'dict/sys.dic':b'fake'})
 plan=[('repo','tag',p.name,m['digest'](p)) for p in (wheel,ort,vvm,dic)];by={p.name:p for p in (wheel,ort,vvm,dic)}
 root=t/'voice';root.mkdir()
 with patch.dict(g,{'voice_plan':lambda rid:plan,'acquire':lambda root,repo,tag,name,sha:by[name],'VVM_SHA':m['digest'](vvm)}):
  m['voice'](root,'win-x64',assets/'voice_worker.py');m['voice'](root,'win-x64',assets/'voice_worker.py')
  target=root/m['VOICE_TAG'];assert (target/'voicevox/manifest.json').is_file()
  job=t/'production';job.mkdir()
  subprocess.run([sys.executable,'-I','-S','-B',str(assets/'voice_run.py'),str(root),str(job),'voices'],check=True)
  assert [r['styles'][0]['id'] for r in json.loads((job/'voices.json').read_text())]==[2,3]
  (job/'request.json').write_text(json.dumps({'schema':1,'lines':[{'styleId':3,'text':'こんにちは'}],'speed':1,'pitch':0,'intonation':1,'volume':1,'gapMs':0}))
  subprocess.run([sys.executable,'-I','-S','-B',str(assets/'voice_run.py'),str(root),str(job),'synthesize'],check=True)
  with wave.open(str(job/'dialogue.wav'),'rb') as w:assert w.getnframes()==240
  print('[PASS] installed runtime production catalog and isolated synthesis fixture')
  (target/'voicevox/0.vvm').write_bytes(b'changed')
  try:m['voice'](root,'win-x64',assets/'voice_worker.py')
  except ValueError:pass
  else:raise AssertionError('tampered voice model accepted')
  assert subprocess.run([sys.executable,'-I','-S','-B',str(assets/'voice_run.py'),str(root),str(job),'voices'],capture_output=True).returncode!=0
 print('[PASS] VOICEVOX actual installer + copied worker: two-style fixture WAV, offline reuse, tamper rejection')
ui=(ROOT/'Flutter/lib/environment_setup.dart').read_text();s=(ROOT/'Flutter/lib/environment_speech.dart').read_text();assert 'setupSpeechRuntime(context,voicevoxEnvironment)' in ui and 'setupSpeechRuntime(context,whisperEnvironment)' in ui and 'environmentTasks.run<bool>(kind' in s and 'FileLock.exclusive' in s
assert '読み上げ接続' in ui and 'Whisper文字起こしモデル' in ui
print('[PASS] settings-only shared gate and connection state (static)')
