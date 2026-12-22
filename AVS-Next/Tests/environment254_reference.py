"""Real copied OpenUtau manager/voicebank staging, mocked upstream build/download.
The host is a fixture, not .NET/OpenUtau or real Teto synthesis.
"""
import json, pathlib, runpy, tempfile, zipfile, sys, shutil
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1];D=ROOT/'Flutter/assets/daw_runtime'
m=runpy.run_path(str(D/'openutau_install.py'));g=m['install'].__globals__;legacy=m['M'];worker=legacy['worker'];rid=legacy['rid']()
with tempfile.TemporaryDirectory() as tmp:
    t=pathlib.Path(tmp);root=t/'install'
    def build(dest,commit):
        bundle=dest/'candidate';(bundle/'host').mkdir(parents=True);(bundle/'voicebanks').mkdir()
        host=bundle/'host'/'AvsOpenUtauHost'
        host.write_text(f'#!{sys.executable}\nimport json,pathlib,sys\np=pathlib.Path(sys.argv[1]); pathlib.Path(sys.argv[3]).write_text(json.dumps({{"singers":[{{"id":"fixture","name":"fixture"}}] if any((p/"Singers").iterdir()) else [],"phonemizers":["fixture"]}}))\n');host.chmod(0o700)
        return dict(candidate=str(bundle),manifestSha256=worker.seal(bundle),commit=commit,rid=rid)
    with patch.dict(legacy,{'build':build}):
        m['install'](root,rid);m['install'](root,rid)
        assert (root/'receipt.json').exists()
        archive=t/'voice.zip'
        with zipfile.ZipFile(archive,'w') as z:
            z.writestr('voice/character.txt','name=fixture');z.writestr('voice/oto.ini','a.wav=a,0,0,0,0,0');z.writestr('voice/a.wav',b'fixture')
        bank=runpy.run_path(str(D/'OpenUtauR141c2/voicebanks.py'));original=runpy.run_path
        with patch.dict(bank['stage'].__globals__,{'download':lambda path:shutil.copyfile(archive,path)}),patch.object(runpy,'run_path',side_effect=lambda path,*a,**kw:bank if str(path).endswith('voicebanks.py') else original(path,*a,**kw)):
            m['teto'](root,rid);m['teto'](root,rid)
        record=json.loads((root/'teto-receipt.json').read_text());bundle=root/'openutau-voices'/record['manifestSha256']/'bundle'
        assert worker.verify(bundle,record['manifestSha256'])['engine']=='OpenUtau 0.1.565'
        next((bundle/'voicebanks').rglob('a.wav')).write_bytes(b'changed')
        try:m['teto'](root,rid)
        except ValueError:pass
        else:raise AssertionError('tampered bank accepted')
    print('[PASS] legacy OpenUtau staged install, host probe, offline reuse; actual voicebank staging, singer list, tamper rejection (fixture host/download)')
ui=(ROOT/'Flutter/lib/environment_setup.dart').read_text();assert 'setupOpenUtau(context,teto:true)' in ui and 'setupOpenUtau(context)' in ui
speech=(ROOT/'Flutter/lib/speech_production.dart').read_text();assert 'LocalSpeechClient(internal:true)' in speech and "_voicevox.execute('synthesize'" in speech and 'convert_opus' in speech
print('[PASS] settings-only catalogue, managed singer selection and installed VOICEVOX production route (static)')
