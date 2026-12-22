"""Test real prerequisite planning and control flow without root, network, or apt."""
import importlib.util, pathlib, tempfile, unittest, subprocess
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('niji701_install',ROOT/'Flutter/assets/environment/niji_tracker697_install.py');m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
class Test(unittest.TestCase):
    def test_missing_dedup_and_plan(self):
        tools={'clang','clang++','cc','c++','javac','ninja','pkg-config','cmake'}
        self.assertEqual(m.linux_missing701(None,lambda n:None if n in tools else '/usr/bin/'+n,lambda n:False),['cmake','ninja-build','clang','pkg-config','default-jdk','build-essential','libx11-dev','libxtst-dev'])
        self.assertEqual(m.linux_missing701('/managed/cmake',lambda n:'/usr/bin/'+n,lambda n:True),[])
        for osid in ('ID=debian','ID=ubuntu','ID=linuxmint\nID_LIKE="ubuntu debian"'):
            for root in (False,True):
                plan=m.linux_plan701(['clang','libxtst-dev'],osid,root=root,exists=lambda _:True)
                prefix=[] if root else ['/usr/bin/pkexec']
                self.assertEqual(plan,[prefix+['/usr/bin/apt-get','update'],prefix+['/usr/bin/apt-get','install','-y','clang','libxtst-dev']])
        for packages in ([],['--allow-unauthenticated'],['https://example.invalid/foo.deb'],['clang;sh']):
            with self.assertRaises(ValueError):m.linux_plan701(packages,'ID=ubuntu',root=False,exists=lambda _:True)
        for release in ('ID=arch','ID=fedora','ID="ubuntu;exec"','ID=notubuntu'):
            with self.assertRaises(RuntimeError):m.linux_plan701(['clang'],release,root=True,exists=lambda _:True)
        with self.assertRaises(RuntimeError):m.linux_plan701(['clang'],'ID=debian',root=False,exists=lambda p:p.name=='apt-get')
    def test_transaction_recheck_and_cancel(self):
        with tempfile.TemporaryDirectory() as td:
            base=pathlib.Path(td);log=base/'log';cancel=base/'cancel';plan=[['/usr/bin/pkexec','/usr/bin/apt-get','update'],['/usr/bin/pkexec','/usr/bin/apt-get','install','-y','clang']]
            with patch.object(m,'linux_missing701',side_effect=[['clang'],[]]),patch.object(m,'linux_plan701',return_value=plan),patch.object(m.subprocess,'run') as run:
                m.linux_prepare701(None,log,cancel);self.assertEqual([x.args[0] for x in run.call_args_list],plan);self.assertTrue(all(x.kwargs['check'] for x in run.call_args_list))
            def cancel_after(*a,**kw):cancel.touch()
            with patch.object(m,'linux_missing701',return_value=['clang']),patch.object(m,'linux_plan701',return_value=plan),patch.object(m.subprocess,'run',side_effect=cancel_after) as run:
                with self.assertRaises(InterruptedError):m.linux_prepare701(None,log,cancel)
                self.assertEqual(run.call_count,1)
            cancel.unlink()
            with patch.object(m,'linux_missing701',return_value=['clang']),patch.object(m,'linux_plan701',return_value=plan),patch.object(m.subprocess,'run') as run:
                with self.assertRaisesRegex(RuntimeError,'still missing'):m.linux_prepare701(None,log,cancel)
                self.assertEqual(run.call_count,2)
            with patch.object(m,'linux_missing701',return_value=['clang']),patch.object(m,'linux_plan701',return_value=plan),patch.object(m.subprocess,'run',side_effect=subprocess.CalledProcessError(1,plan[0])) as run:
                with self.assertRaises(subprocess.CalledProcessError):m.linux_prepare701(None,log,cancel)
                self.assertEqual(run.call_count,1)
            with patch.object(m,'linux_missing701',return_value=[]),patch.object(m.subprocess,'run') as run:
                m.linux_prepare701(None,log,cancel);run.assert_not_called()
    def test_integration(self):
        d=ROOT/'Flutter/lib';a=(d/'environment_niji_tracker697.dart').read_text();b=(d/'niji_live607.dart').read_text();c=(d/'niji_embedded696.dart').read_text()
        self.assertIn("if(Platform.isLinux)'--install-linux-deps'",a);self.assertIn('管理者承認',a)
        for token in ['WidgetsBinding.instance.addObserver(this)','WidgetsBinding.instance.removeObserver(this)','didChangeAppLifecycleState','if(embedded696.active)','!_cameraAllowed701','stopEmbedded696();','AppLifecycleState.detached','AppLifecycleState.hidden','AppLifecycleState.paused']:self.assertIn(token,b)
        self.assertIn("_commands?.send('stop')",c);self.assertIn('if(_stopping||_closed){_finish();return;}',c)
if __name__=='__main__':unittest.main(verbosity=2)
