from pathlib import Path
import importlib.util
import unittest
p=Path(__file__).resolve().parents[1]/"Adapters/Linux/avs_wayland_capture344.py"
s=importlib.util.spec_from_file_location("cursor793",p)
m=importlib.util.module_from_spec(s);s.loader.exec_module(m)
class Cursor(unittest.TestCase):
    def test_flags(self):
        original=m.portal_property
        try:
            for supported in [1,3,7]:
                m.portal_property=lambda *_: supported
                self.assertEqual(m.cursor_options793(None,"hidden")["cursor_mode"].unpack(),1)
                if supported & 2:
                    self.assertEqual(m.cursor_options793(None,"embedded")["cursor_mode"].unpack(),2)
                else:
                    with self.assertRaisesRegex(m.CaptureFailure,"AVS_PORTAL_CURSOR_UNAVAILABLE"):
                        m.cursor_options793(None,"embedded")
            m.portal_property=lambda *_:0
            self.assertEqual(m.cursor_options793(None,"hidden"),{})
            with self.assertRaises(m.CaptureFailure):m.cursor_options793(None,"embedded")
        finally:m.portal_property=original
    def test_no_support_read(self):
        original=m.portal_property
        try:
            def absent(*_):raise m.GLib.Error("API 1")
            m.portal_property=absent
            self.assertEqual(m.cursor_options793(None,"hidden"),{})
        finally:m.portal_property=original
if __name__=="__main__":unittest.main()
