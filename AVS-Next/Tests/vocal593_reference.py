"""Real local ZIP staging and host registry probe with substitute host, not synthesis."""
import json, os, pathlib, runpy, sys, tempfile, unittest, zipfile
R=pathlib.Path(__file__).resolve().parents[1]; D=R/'Flutter/assets/daw_runtime'
class Custom593(unittest.TestCase):
 def test_install_probe_reuse_and_integrity(self):
  if os.name=='nt':self.skipTest('POSIX fixture')
  with tempfile.TemporaryDirectory() as tmp:
   root=pathlib.Path(tmp);installer=runpy.run_path(str(D/'openutau_install.py'));m=installer['M'];worker=m['worker'];rid=m['rid']()
   b=root/'openutau';(b/'host').mkdir(parents=True);(b/'voicebanks').mkdir()
   exe=b/'host/AvsOpenUtauHost';exe.write_text(f'#!{sys.executable}\n'+'''import pathlib,sys,json
root=pathlib.Path(sys.argv[1]);names=[p.name for p in (root/'Singers').iterdir()];pathlib.Path(sys.argv[3]).write_text(json.dumps({'singers':[{'id':n,'name':'custom fixture'} for n in names],'phonemizers':['OpenUtau.Plugin.Builtin.JapaneseCVPhonemizer']}))
''');exe.chmod(0o755)
   sha=worker.seal(b);(root/'receipt.json').write_text(json.dumps({'commit':installer['COMMIT'],'rid':rid,'manifestSha256':sha}))
   bank=root/'bank.zip'
   with zipfile.ZipFile(bank,'w') as z:
    z.writestr('bank/character.txt','name=fixture');z.writestr('bank/oto.ini','a.wav=a,0,0,0,0,0');z.writestr('bank/a.wav',b'fixture')
   req=root/'request.json';row={'archive':str(bank),'source':'fixture source','license':'fixture terms','encoding':'cp932'};req.write_text(json.dumps(row))
   installer['custom593'](root,rid,req)
   receipts=list((root/'openutau-voices').glob('*/custom593.json'));self.assertEqual(len(receipts),1)
   record=json.loads(receipts[0].read_text());self.assertEqual(record['status'],'registry-verified');self.assertEqual(record['source'],row['source']);self.assertEqual(len(record['registry']['singers']),1)
   self.assertEqual(record['manifestSha256'],receipts[0].parent.name);worker.verify(receipts[0].parent/'bundle',record['manifestSha256'])
   installer['custom593'](root,rid,req);self.assertEqual(len(list((root/'openutau-voices').glob('*/custom593.json'))),1)
   req.write_text(json.dumps({**row,'license':'different'}))
   with self.assertRaisesRegex(ValueError,'provenance'):installer['custom593'](root,rid,req)
   req.write_text(json.dumps(row));next((receipts[0].parent/'bundle/voicebanks').rglob('a.wav')).write_bytes(b'changed')
   with self.assertRaisesRegex(ValueError,'contents changed'):installer['custom593'](root,rid,req)
 def test_unsafe_archive(self):
  v=runpy.run_path(str(D/'OpenUtauR141c2/voicebanks.py'))
  with tempfile.TemporaryDirectory() as tmp:
   root=pathlib.Path(tmp);dest=root/'dest';dest.mkdir()
   for name in ('../escape.wav','bank/tool.exe','bank/CON.wav'):
    f=root/'bank.zip'
    with zipfile.ZipFile(f,'w') as z:z.writestr(name,b'bad')
    with self.assertRaises(ValueError):v['extract'](f,dest,'cp932')
   self.assertFalse(list(dest.iterdir()))
 def test_clip_wiring(self):
  d=(R/'Flutter/lib/daw_runtime.dart').read_text();self.assertIn('setupOpenUtau(context,custom593:',d);self.assertIn('if(custom.isNotEmpty){model=custom;}',d);self.assertIn('customConfig593(Map<String,dynamic>.from',d);self.assertIn("'source':receipt['source'],'license':receipt['license']",d)
if __name__=='__main__':unittest.main(verbosity=2)
