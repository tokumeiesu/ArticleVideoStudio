"""SDK-free tests: approved host package plan and pure-wheel syntax preflight."""
import pathlib,runpy,unittest,tempfile,os,sys,subprocess
from types import SimpleNamespace
from unittest.mock import patch,Mock
ROOT=pathlib.Path(__file__).resolve().parents[1]
A=runpy.run_path(str(ROOT/'Adapters/Android/diffusion_build291.py'));G=A['ensure_tools'].__globals__
W=runpy.run_path(str(ROOT/'Tests/environment285_mobile_wheels.py'))
class HostSetup(unittest.TestCase):
 def setUp(self):
    self.ctx=SimpleNamespace(run=Mock(),work=pathlib.Path('/work'));self.ndk=pathlib.Path('/ndk');self.tools={'shader':'glslc'};self.args=['installer','install']
 def test_cpu_does_not_detect_or_install(self):
    with patch.dict(G,{'discover':Mock(side_effect=AssertionError()),'install_plan':Mock(side_effect=AssertionError())}):self.assertIsNone(A['ensure_tools'](self.ctx,self.ndk,'cpu'))
    self.ctx.run.assert_not_called()
 def test_existing_reused(self):
    with patch.dict(G,{'discover':lambda n:self.tools,'install_plan':Mock(side_effect=AssertionError())}):self.assertEqual(A['ensure_tools'](self.ctx,self.ndk,'auto'),self.tools)
    self.ctx.run.assert_not_called()
 def test_missing_ndk_no_host_install(self):
    with patch.dict(G,{'discover':lambda n:None,'loader_tools':lambda n:None,'install_plan':Mock(side_effect=AssertionError())}):self.assertIsNone(A['ensure_tools'](self.ctx,self.ndk,'auto'))
    self.ctx.run.assert_not_called()
 def test_decline(self):
    with patch.dict(G,{'discover':lambda n:None,'loader_tools':lambda n:True,'install_plan':lambda:self.args,'approve_install':lambda a:False}):self.assertIsNone(A['ensure_tools'](self.ctx,self.ndk,'auto'))
    self.ctx.run.assert_not_called()
 def test_approved_then_rediscover(self):
    detect=Mock(side_effect=[None,self.tools])
    with patch.dict(G,{'discover':detect,'loader_tools':lambda n:True,'install_plan':lambda:self.args,'approve_install':lambda a:True}):self.assertEqual(A['ensure_tools'](self.ctx,self.ndk,'vulkan'),self.tools)
    self.ctx.run.assert_called_once_with(*self.args,cwd=self.ctx.work);self.assertEqual(detect.call_count,2)
 def test_failed_or_incomplete_install_fatal(self):
    with patch.dict(G,{'discover':lambda n:None,'loader_tools':lambda n:True,'install_plan':lambda:self.args,'approve_install':lambda a:True}):
      with self.assertRaisesRegex(RuntimeError,'remain unavailable'):A['ensure_tools'](self.ctx,self.ndk,'auto')
      self.ctx.run.side_effect=subprocess.CalledProcessError(1,self.args)
      with self.assertRaises(subprocess.CalledProcessError):A['ensure_tools'](self.ctx,self.ndk,'auto')
 def test_policy(self):
    for value,expected in [('never',False),('approved',True)]:
      with patch.dict(os.environ,{'AVS_ANDROID_VULKAN_SETUP':value}):self.assertEqual(A['approve_install'](self.args),expected)
    with patch.dict(os.environ,{'AVS_ANDROID_VULKAN_SETUP':'bad'}):
      with self.assertRaises(RuntimeError):A['approve_install'](self.args)
 def test_windows_package_id(self):
    with patch.object(G['os'],'name','nt'),patch.object(G['shutil'],'which',return_value='winget.exe'):
      self.assertEqual(A['install_plan'](),['winget.exe','install','--id','KhronosGroup.VulkanSDK','--exact','--source','winget','--architecture','x64','--interactive'])
class WheelPlan(unittest.TestCase):
 def setUp(self):
    self.mobile=W['Mobile']();self.mobile.setUp();self.addCleanup(self.mobile.tearDown)
 def publish(self,extra=None):
    m=self.mobile
    if extra is not None:m.a,m.ad=W['wheel']('avsfixturea','Requires-Dist: avsfixtureb>=1\n',extra);m.lock['packages'][0]=m.a
    m.stage(m.a,m.ad);m.stage(m.b,m.bd);m.good('commit',lock=m.lock)
 def test_module_list_and_compile_no_import(self):
    self.publish({'avsfixturea/sub.py':'raise RuntimeError("never execute")'})
    m=self.mobile;result=m.good('modules');self.assertEqual(result['modules'],[{'module':'avsfixturea','package':'avsfixturea'},{'module':'avsfixtureb','package':'avsfixtureb'}]);self.assertFalse(result['syntax_verified'])
    p=m.good('import_plan',module='avsfixturea');self.assertEqual(p['source_files'],2);self.assertTrue(p['syntax_verified']);self.assertFalse(p['execution_verified']);self.assertNotIn('avsfixturea',sys.modules);self.assertNotIn('avsfixturea.sub',sys.modules);self.assertEqual(list(m.root.glob('.plan-*')),[])
 def test_invalid_syntax(self):
    self.publish({'avsfixturea/sub.py':'return 1'})
    r=self.mobile.call('import_plan',module='avsfixturea');self.assertFalse(r['ok']);self.assertIn('syntax incompatibility',r['error'])
 def test_missing_or_dotted_module(self):
    self.publish()
    for module in ('missing','os','avsfixturea.sub',None):self.assertFalse(self.mobile.call('import_plan',module=module)['ok'])
 def test_corrupt_cache_refused(self):
    self.publish();m=self.mobile;(m.root/(m.a['sha256']+'.whl')).write_bytes(b'bad');self.assertFalse(m.call('modules')['ok']);self.assertFalse(m.call('import_plan',module='avsfixturea')['ok'])
 def test_pyc_refused(self):
    self.publish({'avsfixturea/sub.pyc':'fake'});self.assertFalse(self.mobile.call('modules')['ok'])
 def test_source_wiring(self):
    lib=ROOT/'Flutter/lib';self.assertIn('verifyBundledWheelPlan(context)',(lib/'environment_setup.dart').read_text());s=(lib/'bundled_wheels.dart').read_text();self.assertIn("'op':'import_plan'",s);self.assertIn("result['execution_verified']!=false",s)
if __name__=='__main__':unittest.main(verbosity=2)
