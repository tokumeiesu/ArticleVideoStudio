"""Regression for isolated Aivis desktop session and usable WAV admission."""
import io, os, runpy, tempfile, unittest, wave
from pathlib import Path
A=runpy.run_path(str(Path(__file__).resolve().parents[1]/'Flutter/assets/environment/aivis_install.py'))
def wav(frames,rate=24000):
    b=io.BytesIO()
    with wave.open(b,'wb') as w:
        w.setparams((1,2,rate,0,'NONE',''));w.writeframes(frames)
    return b.getvalue()
class Managed(unittest.TestCase):
    def test_isolated_macos_home(self):
        prev=os.environ.get('HOME')
        with tempfile.TemporaryDirectory() as d:
            path=Path(d)
            env=A['managed_environment769'](path,'darwin')
            self.assertEqual(Path(env['HOME']),path.resolve())
            self.assertEqual(A['managed_environment769'](path,'linux').get('HOME'),prev)
            self.assertEqual(os.environ.get('HOME'),prev)
            self.assertEqual(env['XDG_DATA_HOME'],str(path))
    def test_windows_uses_private_known_folders(self):
        keys=('WIN_PD_OVERRIDE_APPDATA','WIN_PD_OVERRIDE_LOCAL_APPDATA')
        prev={k:os.environ.get(k) for k in keys}
        with tempfile.TemporaryDirectory() as d:
            path=Path(d)
            env=A['managed_environment769'](path,'win32')
            self.assertEqual({env[k] for k in keys},{str(path.resolve())})
            self.assertEqual({k:os.environ.get(k) for k in keys},prev)
            env=A['managed_environment769'](path,'linux')
            self.assertEqual({k:env.get(k) for k in keys},prev)
    def test_pcm(self):
        silence=wav(bytes(96000))
        self.assertRaisesRegex(ValueError,'silent',A['validate_wav'],silence)
        A['validate_wav'](silence,allow_silence=True)
        good=wav(bytes(65536)+b'\0\1')
        A['validate_wav'](good)
        self.assertRaisesRegex(ValueError,'truncated',A['validate_wav'],good[:-1])
        self.assertRaises(ValueError,A['validate_wav'],wav(b'\1\0',rate=44100))
if __name__=='__main__':unittest.main(verbosity=2)