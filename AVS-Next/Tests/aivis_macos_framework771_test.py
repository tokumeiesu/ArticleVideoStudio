"""Checks the native framework tree without executing a macOS binary on the test host."""
import io, os, runpy, tarfile, tempfile, unittest
from pathlib import Path
A=runpy.run_path(str(Path(__file__).resolve().parents[1]/'Flutter/assets/environment/aivis_install.py'))
FRAME='engine_internal/Python.framework'
def archive(links):
    b=io.BytesIO()
    with tarfile.open(fileobj=b,mode='w') as t:
        for path in ('run',f'{FRAME}/Versions/3.11/Python',f'{FRAME}/Versions/3.11/Resources/Info.plist'):
            e=tarfile.TarInfo(path);e.mode=0o755;e.size=4;t.addfile(e,io.BytesIO(bytes(4)))
        for path,target in links:
            e=tarfile.TarInfo(path);e.type=tarfile.SYMTYPE;e.linkname=target;t.addfile(e)
    b.seek(0);return b
LINKS=[(f'{FRAME}/Versions/Current','3.11'),(f'{FRAME}/Python','Versions/Current/Python'),
       (f'{FRAME}/Resources','Versions/Current/Resources'),('engine_internal/Python','Python.framework/Versions/3.11/Python')]
@unittest.skipIf(os.name=='nt','native Apple symlinks are exercised on POSIX only')
class Framework(unittest.TestCase):
    def test_mac_retains_directory_links(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d); A['unpack_tar'](archive(LINKS),root,preserve_mac_links=True)
            resources=root/FRAME/'Resources'
            self.assertEqual(os.readlink(resources),'Versions/Current/Resources')
            self.assertTrue((resources/'Info.plist').is_file())
            inv=A['inventory'](root,preserve_mac_links=True)
            self.assertTrue(inv[f'{FRAME}/Resources'].startswith('symlink-sha256:'))
            resources.unlink();resources.symlink_to('Versions/3.11/Resources')
            self.assertNotEqual(A['inventory'](root,preserve_mac_links=True),inv)
            self.assertRaisesRegex(ValueError,'Unexpected',A['inventory'],root)
    def test_legacy_rejects_directory_alias(self):
        with tempfile.TemporaryDirectory() as d:
            self.assertRaisesRegex(ValueError,'Non-file',A['unpack_tar'],archive(LINKS),Path(d))
    def test_outside_dangling_and_cycle_rejected(self):
        for links in ([('escape','../outside')],[('dangling','missing')],
                      [('x','y'),('y','x')],[('absolute','/etc')],[('run/new','../run')]):
            with tempfile.TemporaryDirectory() as d:
                with self.assertRaises((ValueError,OSError)):
                    A['unpack_tar'](archive(links),Path(d),preserve_mac_links=True)
    def test_mac_inventory_rejects_tampered_escape(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d); A['unpack_tar'](archive(LINKS),root,preserve_mac_links=True)
            p=root/FRAME/'Versions'/'Current';p.unlink();p.symlink_to('/etc')
            self.assertRaisesRegex(ValueError,'Unsafe|escapes|Broken',A['inventory'],root,preserve_mac_links=True)
if __name__=='__main__':unittest.main(verbosity=2)