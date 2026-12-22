"""Startup static contracts + actual Windows adapter preparation in a temp tree.
No Windows or Flutter execution is claimed by this test.
"""
import importlib.util, re, sys, tempfile, unittest
from pathlib import Path
from types import SimpleNamespace
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'Tools'))
class StartupContracts(unittest.TestCase):
    def test_shader_no_dynamic_array_or_control_loop(self):
        s=(ROOT/'Tools/photo_tone402_source.frag').read_text()
        s=re.sub(r'//[^\n]*','',s)
        self.assertNotRegex(s,r'\b(?:for|while|break|continue)\b')
        self.assertNotRegex(s,r'\w+\s*\[')
        self.assertEqual(re.findall(r'delta\+=selectiveTerm414\(c,ink,([0-8]\.0),',s),[f'{i}.0' for i in range(9)])
        self.assertEqual(re.findall(r'uniform sampler2D (\w+);',s),['uImage','uMask','uCurve411'])
        sizes={'float':1,'vec2':2,'vec4':4}
        self.assertEqual(sum(sizes[t] for t in re.findall(r'uniform (float|vec2|vec4) \w+;',s)),19)
    def test_windows_runner_prepare_twice(self):
        spec=importlib.util.spec_from_file_location('windows_adapter',ROOT/'Adapters/Windows/build_adapter.py')
        adapter=importlib.util.module_from_spec(spec);spec.loader.exec_module(adapter)
        with tempfile.TemporaryDirectory() as tmp:
            t=Path(tmp);app=t/'app';core=t/'Core';runner=app/'windows/runner';runner.mkdir(parents=True)
            (core/'target/release').mkdir(parents=True);(core/'target/release/avs_ffi.dll').write_bytes(b'mock')
            window=runner/'flutter_window.cpp';window.write_text('RegisterPlugins(flutter_controller_->engine());\n')
            cmake=runner/'CMakeLists.txt';cmake.write_text('runner\n')
            rootcmake=app/'windows/CMakeLists.txt';original='set(INSTALL_BUNDLE_LIB_DIR something)\n';rootcmake.write_text(original)
            ctx=SimpleNamespace(source=ROOT,app=app,core=core,target='windows')
            adapter.prepare(ctx);first=(window.read_bytes(),cmake.read_bytes(),rootcmake.read_bytes())
            # Manager restores only the top-level CMake template between invocations.
            rootcmake.write_text(original);adapter.prepare(ctx)
            self.assertEqual(first,(window.read_bytes(),cmake.read_bytes(),rootcmake.read_bytes()))
            self.assertEqual(window.read_text().count('RegisterAvsGpuPreview381('),1)
            self.assertEqual(cmake.read_text().count('target_sources('),1)
if __name__=='__main__':unittest.main(verbosity=2)
