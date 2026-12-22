
"""Run with dbus-run-session -- python3 Tests/wayland_portal_lifecycle782.py.
The service is internal to this private D-Bus and never opens actual capture.
"""
import importlib.util
import os
from pathlib import Path
import secrets
import unittest

import gi
from gi.repository import Gio, GLib
ROOT=Path(__file__).resolve().parents[1]
f=ROOT/'Adapters/Linux/avs_wayland_capture344.py'
spec=importlib.util.spec_from_file_location('avs_wayland',f)
helper=importlib.util.module_from_spec(spec)
spec.loader.exec_module(helper)
XML="""<node><interface name='org.freedesktop.portal.ScreenCast'>
<method name='CreateSession'><arg type='a{sv}' direction='in'/><arg type='o' direction='out'/></method>
</interface></node>"""

class Lifecycle(unittest.TestCase):
    def setUp(self):
        # A unique name instead of the real desktop portal service.
        self.address=os.environ['DBUS_SESSION_BUS_ADDRESS']
        self.flags=Gio.DBusConnectionFlags.AUTHENTICATION_CLIENT|Gio.DBusConnectionFlags.MESSAGE_BUS_CONNECTION
        self.conn=Gio.DBusConnection.new_for_address_sync(self.address,self.flags,None,None)
        self.bus='org.avs.Test'+secrets.token_hex(8)
        helper.BUS=self.bus

    def tearDown(self):
        self.conn.close_sync(None)

    def serve(self, mode):
        # Separate process dispatches its own GMainContext during the client's sync call.
        import multiprocessing
        ready=multiprocessing.Event()
        p=multiprocessing.Process(target=_server,args=(self.address,self.flags,self.bus,mode,ready))
        p.start()
        self.addCleanup(lambda:(p.terminate(),p.join(4)))
        self.assertTrue(ready.wait(5))

    def request(self, timeout=2):
        return helper.portal_request(self.conn,'CreateSession','(a{sv})',(),{},timeout)

    def test_fast_approved_response_on_alternate_request_path(self):
        self.serve('success')
        self.assertEqual(self.request()['session_handle'],'/org/freedesktop/portal/desktop/session/test/safe')
    def test_cancel_is_not_a_timeout(self):
        self.serve('cancel')
        with self.assertRaisesRegex(helper.CaptureFailure,'AVS_PORTAL_CANCELLED'):
            self.request()
    def test_invalid_signal_is_not_treated_as_approval(self):
        self.serve('invalid')
        with self.assertRaisesRegex(helper.CaptureFailure,'AVS_PORTAL_REQUEST_TIMEOUT'):
            self.request(1)

def _server(address,flags,bus,mode,ready):
    conn=Gio.DBusConnection.new_for_address_sync(address,flags,None,None)
    conn.call_sync('org.freedesktop.DBus','/org/freedesktop/DBus','org.freedesktop.DBus','RequestName',
                   GLib.Variant('(su)',(bus,0)),GLib.VariantType('(u)'),Gio.DBusCallFlags.NONE,3000,None)
    node=Gio.DBusNodeInfo.new_for_xml(XML)
    def method(_conn,sender,path,interface,method,params,invocation):
        path=helper.DESKTOP+'/request/legacy/opaque'
        if mode=='invalid':
            conn.emit_signal(sender,path,helper.REQUEST,'Response',GLib.Variant('(s)',('invalid',)))
        else:
            info={'session_handle':GLib.Variant('o',helper.DESKTOP+'/session/test/safe')}
            conn.emit_signal(sender,path,helper.REQUEST,'Response',GLib.Variant('(ua{sv})',(0 if mode=='success' else 1,info)))
        invocation.return_value(GLib.Variant('(o)',(path,)))
    conn.register_object(helper.DESKTOP,node.interfaces[0],method,None,None)
    ready.set()
    GLib.MainLoop().run()

if __name__=='__main__':
    # Never use the user's D-Bus: allocate an isolated one if needed.
    if os.environ.get('AVS_WAYLAND_ISOLATED782')!='1':
        os.environ['AVS_WAYLAND_ISOLATED782']='1'
        os.execvp('dbus-run-session',['dbus-run-session','--',os.sys.executable,'-B',__file__])
    unittest.main()

