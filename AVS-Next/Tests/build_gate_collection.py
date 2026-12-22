"""Synthetic command failures: no SDK needed; never publish failed candidate."""
import importlib.util, tempfile, unittest, subprocess
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch
spec=importlib.util.spec_from_file_location('test_build',Path(__file__).resolve().parents[1]/'Tools/build.py')
b=importlib.util.module_from_spec(spec);spec.loader.exec_module(b)
class Gates(unittest.TestCase):
    def test_independent_errors_collected(self):
        with tempfile.TemporaryDirectory() as td:
            root=Path(td)/'Source';root.mkdir();(root/'Core').mkdir();(root/'Tests').mkdir();calls=[]
            def run(*args,cwd=None):
                calls.append(tuple(map(str,args)))
                if args[0]=='flutter' and args[1]=='create':Path(args[-1]).mkdir()
                if (args[0],args[1]) in [('cargo','test'),('cargo','build'),('flutter','analyze'),('flutter','test')]:raise subprocess.CalledProcessError(1,args)
            adapter=SimpleNamespace(prepare=lambda ctx:self.fail('native failed'),build=lambda ctx:self.fail('gates failed'),verify=lambda ctx:self.fail('gates failed'))
            with patch.object(b,'ROOT',root),patch.object(b,'load_adapter',return_value=(root,{'hosts':[b.OS_HOST[b.platform.system()]]},adapter)),patch.object(b,'executable',side_effect=lambda n:n),patch.object(b,'run',side_effect=run),patch.object(b,'stage_gui'):
                with self.assertRaisesRegex(RuntimeError,'Rust workspace tests.*Rust release library.*Flutter analyzer.*Flutter tests'):b.build('windows','build')
            work=next((root.parent/'BuildWork').iterdir());self.assertTrue((work/'gate-failures.json').is_file());self.assertFalse((work/'candidate.json').exists())
if __name__=='__main__':unittest.main(verbosity=2)
