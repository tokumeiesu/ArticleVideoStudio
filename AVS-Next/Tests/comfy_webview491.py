"""SDK-free regression checks of real build prerequisite and adapter staging functions."""
import sys, tempfile, unittest
from pathlib import Path
from unittest.mock import patch, Mock
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'Tools'))
import build
_,_,linux=build.load_adapter('linux')
_,_,mac=build.load_adapter('macos')
class WebViewBuild(unittest.TestCase):
    def test_installed_no_changes(self):
        ctx=Mock()
        with patch.object(linux,'webview_available491',return_value=True):linux.ensure_webview491(ctx)
        ctx.run.assert_not_called()
    def test_select_package(self):
        for manager,pkg in [('apt-get','libwebkit2gtk-4.1-dev'),('dnf','webkit2gtk4.1-devel'),('pacman','webkit2gtk-4.1')]:
            with patch.object(linux.shutil,'which',side_effect=lambda n:'/bin/'+n if n==manager else None):
                self.assertEqual(linux.webview_install491()[0],'/bin/'+manager)
                self.assertEqual(linux.webview_install491()[-1],pkg)
    def test_authorized_install_and_recheck(self):
        ctx=Mock()
        with patch.object(linux,'webview_available491',side_effect=[False,True]),patch.object(linux,'webview_install491',return_value=['/bin/apt-get','install','-y','libwebkit2gtk-4.1-dev']),patch.object(linux.os,'geteuid',return_value=1000,create=True),patch.object(linux.shutil,'which',return_value='/bin/pkexec'):
            linux.ensure_webview491(ctx)
        ctx.run.assert_called_once_with('/bin/pkexec','/bin/apt-get','install','-y','libwebkit2gtk-4.1-dev')
    def test_failed_recheck_is_not_success(self):
        ctx=Mock()
        with patch.object(linux,'webview_available491',return_value=False),patch.object(linux,'webview_install491',return_value=['/bin/apt-get','install','-y','libwebkit2gtk-4.1-dev']),patch.object(linux.os,'geteuid',return_value=0,create=True):
            with self.assertRaisesRegex(RuntimeError,'still fails'):linux.ensure_webview491(ctx)
    def test_no_privilege_no_mutation(self):
        ctx=Mock()
        with patch.object(linux,'webview_available491',return_value=False),patch.object(linux,'webview_install491',return_value=['/bin/apt-get','install','-y','libwebkit2gtk-4.1-dev']),patch.object(linux.os,'geteuid',return_value=1000,create=True),patch.object(linux.shutil,'which',return_value=None):
            with self.assertRaisesRegex(RuntimeError,'administrator'):linux.ensure_webview491(ctx)
        ctx.run.assert_not_called()
    def test_macos_target_minimum_and_idempotent(self):
        with tempfile.TemporaryDirectory() as d:
            app=Path(d);project=app/'macos/Runner.xcodeproj/project.pbxproj';project.parent.mkdir(parents=True)
            project.write_text('MACOSX_DEPLOYMENT_TARGET = 10.15;\nMACOSX_DEPLOYMENT_TARGET = 13.2;\n')
            pod=app/'macos/Podfile';pod.write_text("platform :osx, '10.15'\n")
            mac.ensure_webview_deployment491(app);mac.ensure_webview_deployment491(app)
            self.assertEqual(project.read_text(),'MACOSX_DEPLOYMENT_TARGET = 11.0;\nMACOSX_DEPLOYMENT_TARGET = 13.2;\n')
            self.assertEqual(pod.read_text(),"platform :osx, '11.0'\n")
    def test_common_gui_staging(self):
        with tempfile.TemporaryDirectory() as d:
            app=Path(d);app.mkdir(exist_ok=True)
            for osname in ('Windows','Linux','Android','macOS','iOS'):
                build.stage_gui(ROOT,app,ROOT/'Adapters'/osname)
                self.assertIn('webview_all: 1.5.5',(app/'pubspec.yaml').read_text())
                self.assertEqual((app/'lib/comfy_webview491.dart').read_bytes(),(ROOT/'Flutter/lib/comfy_webview491.dart').read_bytes())
if __name__=='__main__':unittest.main()
