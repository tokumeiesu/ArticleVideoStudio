"""Deterministic receipt tests for Linux per-application PipeWire capture."""
import importlib.util
import sys
import unittest
from pathlib import Path

@unittest.skipUnless(sys.platform.startswith("linux"), "Linux libpulse test")
class DirectPipeWireReceipt(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        script = Path(__file__).resolve().parents[1] / "Adapters/Linux/avs_pulse_capture780.py"
        spec = importlib.util.spec_from_file_location("avs_pulse813", script)
        cls.helper = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(cls.helper)

    def test_alternate_or_unbound_routes_rejected(self):
        correct = (73, 59, 73, 0xffffffff, b"PipeWire", b"59", b"true")
        check = self.helper.pipewire_route813
        self.assertTrue(check(*correct))
        for pos, wrong in [(0, 0xffffffff), (1, 0xffffffff), (2, 74), (3, 23),
                           (4, b"PulseAudio"), (5, b"60"), (5, None), (6, b"false"), (6, None)]:
            with self.subTest(pos=pos, wrong=wrong):
                bad = list(correct)
                bad[pos] = wrong
                self.assertFalse(check(*bad))

if __name__ == "__main__":
    unittest.main()
