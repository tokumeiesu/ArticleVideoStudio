"""Run the production wait rule without system audio or time delays."""
import importlib.util
import sys
import unittest
from pathlib import Path

@unittest.skipUnless(sys.platform.startswith("linux"), "Linux libpulse test")
class PlaybackWait(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        path = Path(__file__).resolve().parents[1] / "Adapters/Linux/avs_pulse_capture780.py"
        spec = importlib.util.spec_from_file_location("avs_pulse814", path)
        cls.helper = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(cls.helper)

    def test_silence_longer_than_old_deadline(self):
        requests = iter([[]]*12+[[(11, 22, 33)]])
        pauses = []
        item = self.helper.wait_playback814(None, None, 101, 9,
            identity_of=lambda pid: 9, streams_of=lambda *args: next(requests), pause=pauses.append)
        self.assertEqual(item, (11, 22, 33))
        self.assertAlmostEqual(sum(pauses), 4.8)

    def test_pid_reuse_or_ambiguous_stream_is_not_selected(self):
        with self.assertRaisesRegex(RuntimeError, "changed"):
            checks=iter([9,10])
            self.helper.wait_playback814(None, None, 101, 9,
                identity_of=lambda pid: next(checks), streams_of=lambda *args: [(1,2,3)], pause=lambda _:None)
        with self.assertRaisesRegex(RuntimeError, "exactly one"):
            self.helper.wait_playback814(None, None, 101, 9,
                identity_of=lambda pid: 9, streams_of=lambda *args: [(1,2,3),(4,5,6)], pause=lambda _:None)

if __name__ == "__main__":
    unittest.main()
