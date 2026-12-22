from pathlib import Path
from types import SimpleNamespace as N
import importlib.util
import os
import unittest

P=Path(__file__).resolve().parents[1]/"Adapters/Linux/avs_wayland_capture344.py"
S=importlib.util.spec_from_file_location("portal791",P)
h=importlib.util.module_from_spec(S)
S.loader.exec_module(h)

class Target791(unittest.TestCase):
    def setUp(self):
        h.Gst=N(Structure=N(new_from_string=lambda s:s))
        self.calls={}
    def source(self, *properties):
        return N(find_property=lambda k:k in properties,set_property=lambda k,v:self.calls.update({k:v}))
    def test_serial_pins_policy_and_does_not_use_recycled_node_id(self):
        h.pin_source791(self.source("target-object","dont-reconnect","stream-properties"),4,30,42,8192)
        self.assertEqual(self.calls["target-object"],"8192")
        self.assertTrue(self.calls["dont-reconnect"])
        self.assertFalse(self.calls["resend-last"])
        self.assertNotIn("path",self.calls)
        self.assertIn("node.dont-fallback=(string)true",self.calls["stream-properties"])
        self.assertIn("node.dont-move=(string)true",self.calls["stream-properties"])
    def test_incompatible_client_refuses_to_substitute_node_id(self):
        with self.assertRaisesRegex(h.CaptureFailure,"AVS_PORTAL_TARGET_UNSUPPORTED"):
            h.pin_source791(self.source(),4,30,42,244)
        self.assertNotIn("path",self.calls)
    def test_legacy_node_is_specific_and_invalid_wildcard_refused(self):
        h.pin_source791(self.source(),4,30,42,None)
        self.assertEqual(self.calls["path"],"42")
        for bad in (0,-1,0xffffffff,True,"90"):
            with self.assertRaisesRegex(h.CaptureFailure,"AVS_PORTAL_STREAM_ERROR"):
                h.pin_source791(self.source(),4,30,bad,None)
    def test_closed_during_fd_reply_prevents_pipeline_and_closes_fd(self):
        r,w=os.pipe();events=[]
        class Bus:
            def signal_subscribe(self,*args):
                self.cb=args[-1];events.append("subscribe");return 5
            def call_with_unix_fd_list_sync(self,*args):
                events.append("open")
                return N(unpack=lambda:(0,)),N(get=lambda _:r)
            def signal_unsubscribe(self,i):events.append(i)
        conn=Bus()
        def pending():return "closed" not in events
        def iterate(_):
            events.append("closed");conn.cb()
        real=h.GLib
        h.GLib=N(Variant=real.Variant,VariantType=real.VariantType,
                  MainContext=N(default=lambda:N(pending=pending,iteration=iterate)))
        try:
            with self.assertRaisesRegex(h.CaptureFailure,"AVS_PORTAL_SESSION_CLOSED"):
                h.pipe_frames(conn,"/session",160,120,30,42,None)
            self.assertEqual(events,["subscribe","open","closed",5])
            with self.assertRaises(OSError):os.fstat(r)
        finally:
            h.GLib=real;os.close(w)
if __name__=="__main__":unittest.main()
