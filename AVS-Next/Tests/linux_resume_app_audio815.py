import importlib.util
import sys
import unittest
from pathlib import Path

@unittest.skipUnless(sys.platform.startswith("linux"), "Linux libpulse test")
class PlaybackResume(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        root = Path(__file__).resolve().parents[1]
        spec = importlib.util.spec_from_file_location("avs_pulse815", root / "Adapters/Linux/avs_pulse_capture780.py")
        cls.helper = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(cls.helper)

    def allowed(self, current, identity=9):
        return self.helper.may_resume815(None,None,42,9,(10,20,30),
            identity_of=lambda _:identity,streams_of=lambda *args:current)

    def test_only_a_retired_single_stream_on_the_original_app_can_resume(self):
        self.assertTrue(self.allowed([]))
        self.assertTrue(self.allowed([(11,20,30)]))
        for invalid in [[(10,20,30)],[(10,20,31)],[(11,20,30),(12,20,30)]]:
            self.assertFalse(self.allowed(invalid))
        self.assertFalse(self.allowed([(11,20,30)],10))

    def test_output_never_combines_partial_pcm_from_two_connections(self):
        old=self.helper.PlaybackEpoch815()
        self.assertEqual(old.feed(bytes(3840)+b"old!"),bytes(3840))
        new=self.helper.PlaybackEpoch815()
        self.assertEqual(new.feed(b"new!"*200),b"")
        self.assertEqual(new.feed(b"new!"*760),b"new!"*960)

if __name__=="__main__":
    unittest.main()
