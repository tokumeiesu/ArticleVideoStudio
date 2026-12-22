"""Archive metadata and real fixture server lifecycle; no model inference."""
import json, os, tempfile, time, unittest
from pathlib import Path
from unittest.mock import patch
import comfy_outputs510 as fixture
import comfy_backend507 as backend

class ArchiveFiles(unittest.TestCase):
    def setUp(self):
        t=tempfile.TemporaryDirectory();self.addCleanup(t.cleanup)
        self.session=Path(t.name).resolve();self.root=self.session/'data/output';self.root.mkdir(parents=True)
        self.req={'commit':'a'*40};self.dest=self.session/'outputs511.json'
    def put(self,name,content=b'xyz'):
        p=self.root/name;p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(content);return p
    def save(self,*rows,limited=False):
        backend.persist_outputs511(self.session,self.req,{'outputs':list(rows),'limited':limited})
        return json.loads(self.dest.read_text())
    def test_merge_and_deduplicate(self):
        self.put('old.png');self.put('音声/new.wav')
        old=self.save(dict(path='old.png',size=3));self.assertEqual(old['outputs'][0]['path'],'old.png')
        result=self.save(dict(path='音声/new.wav',size=3),dict(path='old.png',size=3));self.assertEqual([r['path'] for r in result['outputs']],['音声/new.wav','old.png'])
        self.assertEqual(self.save()['outputs'],result['outputs'])
        self.assertEqual(self.save()['saved_at_ms'],result['saved_at_ms'])
        self.assertNotIn('nonce',result)
    def test_modified_same_size_and_deleted(self):
        p=self.put('changed.png');q=self.put('deleted.png');self.save(dict(path=p.name,size=3),dict(path=q.name,size=3))
        stat=p.stat();p.write_bytes(b'abc');os.utime(p,ns=(stat.st_atime_ns,stat.st_mtime_ns+2_000_000_000));q.unlink()
        self.assertEqual(self.save()['outputs'],[])
    def test_links_and_traversal(self):
        outside=self.session/'outside.png';outside.write_bytes(b'xyz')
        (self.root/'alias.png').symlink_to(outside);(self.root/'alias').symlink_to(self.session,target_is_directory=True)
        self.put('valid.png')
        result=self.save(*(dict(path=p,size=3) for p in ('../../outside.png','alias.png','alias/outside.png','/outside.png','valid.png','x\\a.png')))
        self.assertEqual([r['path'] for r in result['outputs']],['valid.png'])
    def test_atomic_failure_preserves_previous(self):
        self.put('a.png');self.put('b.png');self.save(dict(path='a.png',size=3));before=self.dest.read_bytes()
        with patch.object(backend.os,'replace',side_effect=OSError('fixture')):
            with self.assertRaises(OSError):self.save(dict(path='b.png',size=3))
        self.assertEqual(self.dest.read_bytes(),before);self.assertFalse(list(self.session.glob('.outputs511-*')))
    def test_archive_identity_and_links(self):
        self.save();self.req['commit']='b'*40
        with self.assertRaises(ValueError):self.save()
        self.dest.unlink();target=self.session/'target';target.write_text('unchanged');self.dest.symlink_to(target)
        with self.assertRaises(ValueError):self.save()
        self.assertEqual(target.read_text(),'unchanged')
    def test_large_file_and_limit(self):
        p=self.root/'large.mp4'
        with p.open('wb') as f:f.truncate(10*1024**3)
        self.assertEqual(self.save(dict(path=p.name,size=p.stat().st_size))['outputs'][0]['size'],10*1024**3)
        rows=[]
        for i in range(501):
            self.put(f'{i}.png');rows.append(dict(path=f'{i}.png',size=3))
        result=self.save(*rows);self.assertEqual(len(result['outputs']),500);self.assertTrue(result['limited'])

class ArchiveHttp(fixture.CatalogHttp):
    def test_periodic_capture_and_process_stop(self):
        self.get('/prompt',data=b'{"prompt":{}}')
        dest=self.p/'outputs511.json'
        until=time.monotonic()+8
        while time.monotonic()<until:
            if dest.exists() and json.loads(dest.read_text())['outputs']:break
            time.sleep(.1)
        else:self.fail('periodic archive missing')
        before=json.loads(dest.read_text());self.assertEqual(before['outputs'][0]['path'],'result.png')
        self.stop();self.assertEqual(json.loads(dest.read_text()),before)
        self.assertEqual((self.p/'data/output/result.png').read_bytes()[:8],b'\x89PNG\r\n\x1a\n')
    def test_manual_capture_and_storage_failure(self):
        self.get('/prompt',data=b'{"prompt":{}}');result=self.get('/avs/outputs510');self.assertTrue(result['archive_saved511'])
        dest=self.p/'outputs511.json';self.assertTrue(json.loads(dest.read_text())['outputs']);dest.write_text('{}')
        result=self.get('/avs/outputs510');self.assertFalse(result['archive_saved511']);self.assertEqual(len(result['outputs']),1)

if __name__=='__main__':unittest.main()
