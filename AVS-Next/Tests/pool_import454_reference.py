"""Host source wiring + independent PCM streaming reference; not Flutter execution."""
import io, random, unittest
from pathlib import Path
R=Path(__file__).resolve().parents[1]
def read(name):return (R/name).read_text(encoding='utf8')
class Import454(unittest.TestCase):
 def test_pcm_buffer(self):
  rng=random.Random(454)
  for size,wanted in [(0,0),(0,4),(4,0),(4,8),(65536,65540),(1048572,1048580),(1048576,1048576),(1048580,1048572),(3145732,4194308)]+[(4*rng.randrange(0,10000),4*rng.randrange(0,10000)) for _ in range(100)]:
   raw=rng.randbytes(size);src=io.BytesIO(raw);dst=io.BytesIO();buf=bytearray(1024*1024);eof=False;remain=wanted
   while remain:
    n=min(remain,len(buf));got=0 if eof else src.readinto(memoryview(buf)[:n]);self.assertEqual(got%4,0)
    if not got:
     if not eof:buf[:]=b'\0'*len(buf);eof=True
     dst.write(memoryview(buf)[:n]);remain-=n
    else:dst.write(memoryview(buf)[:got]);remain-=got
   self.assertEqual(dst.getvalue(),raw[:wanted]+b'\0'*max(0,wanted-size))
 def test_document_lease_wiring(self):
  s=read('Flutter/lib/project_session.dart');m=read('Flutter/lib/main.dart');lease=read('Flutter/lib/pool_import454.dart');ui=read('Flutter/lib/material_pool_dock.dart');imp=read('Flutter/lib/media_direct_import.dart')
  self.assertIn('_projectEpoch454++;',s);self.assertIn("const ['new','load','import_legacy'].contains(op)",s)
  for v in ['!cancelled','identical(current,session)','session.projectEpoch454==epoch','session.writable','session.revision!']:self.assertIn(v,lease)
  self.assertIn('void addAsset()async',m);self.assertIn('await importPoolFile(file,batch:batch)',m);self.assertIn('poolImport454!.cancelled=true',m)
  self.assertIn('await waitPoolImport454(batch,phase:',m);self.assertIn('batch.revisionForCommit(session)',m);self.assertIn("'expected_revision':commitRevision",m)
  self.assertIn('!registered&&await target.exists()',m);self.assertIn('actions.cancelImport',ui);self.assertIn('!actions.importActive',ui)
  self.assertIn('pcm.openSync()',imp);self.assertIn('Uint8List(1024*1024)',imp);self.assertIn('f.readIntoSync(buffer,0,n)',imp);self.assertIn('buffer.fillRange(0,buffer.length,0)',imp)
if __name__=='__main__':unittest.main(verbosity=2)
