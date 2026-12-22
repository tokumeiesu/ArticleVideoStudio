import importlib.util,json,os,pathlib,struct,tempfile,unittest,wave,io,zipfile,stat,shlex,subprocess,sys
ROOT=pathlib.Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('teto281',ROOT/'Flutter/assets/embedded_python/mobile_teto281.py');m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
def wav():
    out=io.BytesIO()
    with wave.open(out,'wb') as w:w.setparams((1,2,44100,0,'NONE','not compressed'));w.writeframes(struct.pack('<h',1200)*8)
    return out.getvalue()
BASE={'bank/character.txt':'name=fixture','bank/oto.ini':'あ.wav=あ,0,0,0,0,0','bank/あ.wav':wav()}
class Bank(unittest.TestCase):
    def inspect(self,entries):
        with tempfile.TemporaryDirectory() as td:
            p=pathlib.Path(td)/'bank.zip'
            with zipfile.ZipFile(p,'w') as z:
                for k,v in entries.items():z.writestr(k,v)
            return m.inspect_bank(p)
    def test_valid_and_ignored_executable(self):
        r=self.inspect({**BASE,'bank/program.exe':b'not executed'});self.assertEqual(r['waves'],1);self.assertEqual(r['references'],1);self.assertEqual(r['files'],3)
    def test_paths_and_case_duplicates(self):
        for path in ('../a.wav','/x.wav','bank/../x.wav','C:/x.wav','bank\\..\\x.wav','bank/CHARACTER.TXT'):
            with self.subTest(path=path),self.assertRaises(ValueError):self.inspect({**BASE,path:wav()})
    def test_bad_reference_missing_bad_wave(self):
        for patch in ({'bank/oto.ini':'../あ.wav=a'},{'bank/oto.ini':'不存在.wav=x'},{'bank/あ.wav':b'bad'},{'bank/oto.ini':''}):
            with self.subTest(patch=patch),self.assertRaises(ValueError):self.inspect({**BASE,**patch})
    def test_cp932_oto(self):
        self.assertEqual(self.inspect({**BASE,'bank/oto.ini':'あ.wav=あ,0,0,0,0,0'.encode('cp932')})['references'],1)
    def test_symlink_and_crc(self):
        with tempfile.TemporaryDirectory() as td:
            p=pathlib.Path(td)/'bank.zip'
            with zipfile.ZipFile(p,'w') as z:
                for k,v in BASE.items():z.writestr(k,v)
                link=zipfile.ZipInfo('bank/link');link.create_system=3;link.external_attr=(stat.S_IFLNK|0o777)<<16;z.writestr(link,'outside')
            with self.assertRaises(ValueError):m.inspect_bank(p)
            with zipfile.ZipFile(p,'w') as z:
                for k,v in BASE.items():z.writestr(k,v)
            b=p.read_bytes().replace(b'name=fixture',b'name=fixturE');p.write_bytes(b)
            with self.assertRaises(zipfile.BadZipFile):m.inspect_bank(p)
    def test_bound(self):
        original=m.MAX_EXPANDED;m.MAX_EXPANDED=1
        try:
            with self.assertRaises(ValueError):self.inspect(BASE)
        finally:m.MAX_EXPANDED=original
class Score(unittest.TestCase):
    def test_legacy_accent_long_vowel_pause(self):
        q=[{'accent':1,'moras':[{'text':'カ','vowel':'a'},{'text':'ー','vowel':'a'},{'text':'ッ','vowel':'cl'},{'text':'ナ','vowel':'a'}],'pause_mora':{}}]
        r=m.score(q,1,0,1,1);self.assertEqual([(n['lyric'],n['length'],n['tone']) for n in r['segments']],[('か',250,63),('R',90,60),('な',125,60),('R',180,60)]);self.assertEqual(r['length'],645)
    def test_range_and_no_signal(self):
        q=[{'accent':1,'moras':[{'text':'ア','vowel':'a'}]}]
        for args in ((0,0,1,1),(1,float('nan'),1,1),(1,0,3,1),(1,0,1,-1)):
            with self.assertRaises(ValueError):m.score(q,*args)
        with self.assertRaises(ValueError):m.score([{'accent':1,'moras':[{'text':'ッ','vowel':'cl'}]}],1,0,1,1)
        with self.assertRaises(ValueError):m.score(q*64+q,1,0,1,1)
    def test_dispatch(self):
        self.assertFalse(json.loads(m.dispatch('{"op":"synthesize"}'))['ok'])
    def test_real_cpython_bridges(self):
        # Same production C entry points as 00.280; host CPython only.
        prior=(ROOT/'Tests/environment280_aivis_hub.py').read_text()
        harness=prior.split("write_text(r'''",1)[1].split("''')",1)[0]
        with tempfile.TemporaryDirectory() as td:
            t=pathlib.Path(td);(t/'harness.c').write_text(harness);bank=t/'bank.zip'
            with zipfile.ZipFile(bank,'w') as z:
                for k,v in BASE.items():z.writestr(k,v)
            requests=[{'op':'bank','path':str(bank)},{'op':'score','phrases':[{'accent':1,'moras':[{'text':'ア','vowel':'a'}]}],'speed':1,'pitch':0,'intonation':1,'volume':1},{'op':'synthesize'}]
            paths=[]
            for i,r in enumerate(requests):p=t/f'{i}.json';p.write_text(json.dumps(r));paths.append(p)
            expected=[json.loads(m.dispatch(json.dumps(r))) for r in requests]
            flags=shlex.split(subprocess.check_output(['python3-config','--embed','--cflags','--ldflags'],text=True));home=subprocess.check_output(['python3-config','--prefix'],text=True).strip();minor=f'{sys.version_info.major}.{sys.version_info.minor}'
            for bridge,defines in [('Core/embedded_python/bridge.c',['-DAVS_PRIVATE_HOME']),('Adapters/iOS/ApplePythonBridge264.c',['-pthread'])]:
                exe=t/pathlib.Path(bridge).stem;subprocess.run(['cc',*defines,'-DAVS_PY_MINOR="'+minor+'"',str(ROOT/bridge),str(t/'harness.c'),'-o',str(exe),*flags],check=True)
                out=subprocess.check_output([str(exe),home,str(ROOT/'Flutter/assets/embedded_python/mobile_teto281.py'),*[str(p) for p in paths]],text=True,timeout=30,env=dict(os.environ,PYTHONPATH='/invalid',PYTHONHOME='/invalid'))
                self.assertEqual([json.loads(x) for x in out.splitlines()],expected)
    def test_source_contract(self):
        d=(ROOT/'Flutter/lib/bundled_teto_preparation.dart').read_text();s=(ROOT/'Flutter/lib/environment_setup.dart').read_text();diff=(ROOT/'Flutter/lib/environment_diffusion.dart').read_text()
        self.assertIn('setupMobileTetoPreparation(context)',s);self.assertIn('await setupMobileTetoBank(context)',d);self.assertIn("executeBundledVoice('query',style:3",d);self.assertIn("'rendererVerified':false",d);self.assertLess(d.index('final data=await _inspect'),d.index('await stage.rename'));self.assertIn('req.followRedirects=false',d);self.assertIn('runner.cancel()',diff);self.assertIn('if(cancelled)return null',diff)
if __name__=='__main__':unittest.main(verbosity=2)
