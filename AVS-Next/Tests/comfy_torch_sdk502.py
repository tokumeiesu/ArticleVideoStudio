"""WSL prerequisite command contract and actual SDK fixture extraction."""
import hashlib, os, subprocess, tempfile, unittest, zipfile, sys
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch
import torch_sdk502 as s
import torch_toolchain501 as t

class SDKTests(unittest.TestCase):
    def setUp(self):
        temp=tempfile.TemporaryDirectory();self.addCleanup(temp.cleanup);self.root=Path(temp.name)
    def archive(self,extra=None):
        p=self.root/'sdk.zip'
        with zipfile.ZipFile(p,'w') as z:
            for name,data in [('bin/sdkmanager','#!/bin/sh\nexit 0\n'),('source.properties','Pkg.Revision=19.0'),('lib/a.jar','fixture')]:z.writestr('cmdline-tools/'+name,data)
            if extra:z.writestr(extra,'bad')
        return p
    def test_actual_extract_permissions(self):
        a=self.archive();target=self.root/'sdk/cmdline-tools/19.0';s.unpack(a,target,s.digest(a));self.assertTrue(os.access(target/'bin/sdkmanager',os.X_OK));subprocess.run([str(target/'bin/sdkmanager')],check=True)
    def test_hash_reject(self):
        a=self.archive();target=self.root/'sdk';self.assertRaises(ValueError,s.unpack,a,target,'0'*64);self.assertFalse(target.exists())
    def test_traversal_reject(self):
        a=self.archive('cmdline-tools/../../evil');target=self.root/'sdk';self.assertRaises(ValueError,s.unpack,a,target,s.digest(a));self.assertFalse(target.exists());self.assertFalse((self.root/'evil').exists())
    def test_windows_path_reject(self):
        a=self.archive('cmdline-tools/C:/evil');self.assertRaises(ValueError,s.unpack,a,self.root/'sdk',s.digest(a))
    def test_symlink_reject(self):
        a=self.archive();i=zipfile.ZipInfo('cmdline-tools/link');i.external_attr=0o120777<<16
        with zipfile.ZipFile(a,'a') as z:z.writestr(i,'../../outside')
        self.assertRaises(ValueError,s.unpack,a,self.root/'sdk',s.digest(a))
    def test_reuse_sdk(self):
        sdk=self.root/'sdk';a=self.archive();s.unpack(a,sdk/'cmdline-tools/19.0',s.digest(a));self.assertEqual(s.ensure_sdk(sdk,transfer=lambda p:self.fail('downloaded twice')),sdk)
    def test_missing_packages_only(self):
        prefix=['wsl.exe','-d','Ubuntu-24.04','--exec'];calls=[]
        def run(args,**kw):
            calls.append(args)
            if 'dpkg-query' in args:
                pkgs=s.PACKAGES[:-1] if len(calls)==1 else s.PACKAGES
                return SimpleNamespace(returncode=1 if len(calls)==1 else 0,stdout='\n'.join(p+' install ok installed' for p in pkgs))
            return SimpleNamespace(returncode=0)
        self.assertEqual(s.wsl_packages(prefix,run),['unzip']);self.assertEqual(calls[1][:6],['wsl.exe','-d','Ubuntu-24.04','-u','root','--exec']);self.assertEqual(calls[2][-1],'unzip');self.assertEqual(len(calls),4)
    def test_all_packages_present_no_root(self):
        calls=[]
        def run(args,**kw):calls.append(args);return SimpleNamespace(returncode=0,stdout='\n'.join(p+' install ok installed' for p in s.PACKAGES))
        self.assertEqual(s.wsl_packages(['wsl.exe','--exec'],run),[]);self.assertEqual(len(calls),1)
    def test_package_failure(self):
        with self.assertRaises(RuntimeError):s.wsl_packages(['wsl.exe','--exec'],lambda *a,**k:SimpleNamespace(returncode=127,stdout=''))
    def test_licenses_only_explicit(self):
        sdk=self.root/'sdk';a=self.archive();s.unpack(a,sdk/'cmdline-tools/19.0',s.digest(a));calls=[]
        s.accept_licenses(sdk,{},runner=lambda args,**kw:calls.append((args,kw)))
        self.assertEqual(calls[0][0][-1],'--licenses');self.assertEqual(calls[0][1]['input'],'y\n'*100);self.assertFalse(s.approved({}));self.assertTrue(s.approved({s.SETUP_ENV:'1'}))
    def test_wsl_setup_dispatch(self):
        import json
        calls=[];commit='a'*40
        def run(args,**kw):
            calls.append(args)
            if 'wslpath' in args:return SimpleNamespace(stdout='/mnt/c/test\n')
            dest=self.root/'result';(dest/'torch-fixture.whl').write_bytes(b'fixture');(dest/'builder.json').write_text(json.dumps(dict(commit=commit,cibuildwheel=t.CIBW_VERSION,device_tested=False,toolchain_policy=501)))
            return SimpleNamespace(stdout='')
        with patch.object(t.sys,'platform','win32'),patch.dict(os.environ,{s.SETUP_ENV:'1',t.DISTRO_ENV:'Ubuntu-24.04'}),patch.object(s,'wsl_packages') as packages:
            t.build(commit,self.root,runner=run);packages.assert_called_once()
        self.assertEqual(calls[-1][-1],'--setup');self.assertEqual(calls[-1][2],'Ubuntu-24.04')

if __name__=='__main__':unittest.main(verbosity=2)
