"""Actual child-process termination around singer-bank renames, not voice synthesis."""
import importlib.util, pathlib, subprocess, sys, tempfile, unittest
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'Tests'))
from environment312_openutau_host import fixture, bank
MODULE=ROOT/'Flutter/assets/embedded_python/mobile_teto281.py'
CHILD=r'''
import importlib.util, os, pathlib, sys
spec=importlib.util.spec_from_file_location('bank',sys.argv[1]);m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
archive,digest,root,point=sys.argv[2:];original=pathlib.Path.rename
def kill(self,dest):
    dest=pathlib.Path(dest);result=original(self,dest)
    if (self.name,dest.name)==tuple(point.split(':')):os._exit(73)
    return result
pathlib.Path.rename=kill
m.stage_host_bank(archive,digest,root)
raise RuntimeError('Fault not reached')
'''
class Recovery(unittest.TestCase):
    def setUp(self):
        self.t=tempfile.TemporaryDirectory();self.addCleanup(self.t.cleanup);self.root=pathlib.Path(self.t.name);self.host=self.root/'host';self.host.mkdir();self.z1,self.h1=fixture(self.root,1);self.old=self.root/'old.zip';self.z1.rename(self.old);bank.stage_host_bank(self.old,self.h1,self.host);self.z2,self.h2=fixture(self.root,2);self.dest=self.host/'Singers/official'
    def kill(self,archive,digest,point):
        p=subprocess.run([sys.executable,'-B','-c',CHILD,str(MODULE),str(archive),digest,str(self.host),point],capture_output=True,text=True,timeout=15);self.assertEqual(p.returncode,73,p.stderr)
    def pending(self):return list(self.host.glob('avs-bank-recovery-*/pending313'))
    def assert_old(self):
        self.assertTrue(bank.stage_host_bank(self.old,self.h1,self.host)['reused']);self.assertFalse(self.pending());self.assertEqual(list((self.host/'Singers').iterdir()),[self.dest]);bank.inspect_bank(self.old,self.dest,True)
    def test_kill_after_marker(self):
        self.kill(self.z2,self.h2,'pending313.tmp:pending313');self.assert_old()
    def test_kill_after_old_move(self):
        self.kill(self.z2,self.h2,'official:previous');self.assertFalse(self.dest.exists());self.assert_old()
    def test_kill_after_new_move(self):
        self.kill(self.z2,self.h2,'bank:official');self.assert_old();self.assertEqual(len(list(self.host.glob('avs-bank-recovery-*/interrupted'))),1)
    def test_kill_during_recovery_after_new_quarantine(self):
        self.kill(self.z2,self.h2,'bank:official');self.kill(self.old,self.h1,'official:interrupted');self.assert_old()
    def test_kill_during_recovery_after_old_restore(self):
        self.kill(self.z2,self.h2,'bank:official');self.kill(self.old,self.h1,'previous:official');self.assert_old()
    def test_recovery_then_new_update(self):
        self.kill(self.z2,self.h2,'official:previous');self.assertFalse(bank.stage_host_bank(self.z2,self.h2,self.host)['reused']);bank.inspect_bank(self.z2,self.dest,True);self.assertFalse(self.pending())
    def test_bad_duplicate_and_link_marker(self):
        self.kill(self.z2,self.h2,'official:previous');marker=self.pending()[0];marker.write_text('bad')
        with self.assertRaises(ValueError):bank.stage_host_bank(self.old,self.h1,self.host)
        marker.write_bytes(b'AVS-BANK313\n');other=self.host/'avs-bank-recovery-other';other.mkdir();(other/'pending313').write_bytes(marker.read_bytes())
        with self.assertRaises(ValueError):bank.stage_host_bank(self.old,self.h1,self.host)
        (other/'pending313').unlink();other.rmdir();marker.unlink();marker.symlink_to(self.old)
        with self.assertRaises(ValueError):bank.stage_host_bank(self.old,self.h1,self.host)
    def test_success_no_rollback(self):
        self.assertFalse(bank.stage_host_bank(self.z2,self.h2,self.host)['reused']);self.assertFalse(self.pending());self.assertTrue(bank.stage_host_bank(self.z2,self.h2,self.host)['reused']);self.assertEqual(len(list(self.host.glob('avs-bank-recovery-*/previous'))),1)
if __name__=='__main__':unittest.main(verbosity=2)
