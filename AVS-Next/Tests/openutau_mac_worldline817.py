import pathlib
import runpy
import struct
import tempfile
import unittest
import wave

source=pathlib.Path(__file__).resolve().parents[1]/'Flutter/assets/daw_runtime/openutau_install.py'
probe=runpy.run_path(str(source))['require_sung_wav817']

class SetupProbe(unittest.TestCase):
    def output(self, p, frames, level):
        with wave.open(str(p),'wb') as w:
            w.setparams((1,2,44100,0,'NONE','not compressed'))
            w.writeframes(struct.pack('<h',level)*frames)

    def test_require_real_sung_signal_length_and_format(self):
        with tempfile.TemporaryDirectory() as d:
            good=pathlib.Path(d)/'good.wav'
            self.output(good,44100,500)
            self.assertEqual(probe(good)['frames'],44100)
            for name,frames,amplitude in [('quiet',44100,1),('short',100,500),('long',44100*5,500)]:
                p=pathlib.Path(d)/(name+'.wav')
                self.output(p,frames,amplitude)
                with self.assertRaises(ValueError):probe(p)

if __name__=='__main__':
    unittest.main()
