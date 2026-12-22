
import ast
import ctypes as C
from pathlib import Path
import unittest

ROOT=Path(__file__).resolve().parents[1]
HELPER=ROOT/'Adapters/Linux/avs_pulse_capture780.py'
class PulseWindow(unittest.TestCase):
    def test_real_packet_function_on_large_fragment_and_holes(self):
        code=ast.parse(HELPER.read_text(encoding='utf8'))
        nodes=[n for n in code.body if isinstance(n,ast.FunctionDef) and n.name=='bounded_pcm'
               or isinstance(n,ast.Assign) and any(isinstance(t,ast.Name) and t.id=='PCM_WINDOW_BYTES' for t in n.targets)]
        ns={'C':C}
        exec(compile(ast.Module(body=nodes,type_ignores=[]),str(HELPER),'exec'),ns)
        process=ns['bounded_pcm']
        size=23040
        before=b'\x01\x02\x03\x04'*(size//4)
        after=b'\x11\x12\x13\x14'*(size//4)
        buf=C.create_string_buffer(before+after)
        self.assertEqual(process(C.c_void_p(C.addressof(buf)),len(before+after)),after)
        self.assertEqual(process(C.c_void_p(C.addressof(buf)),20),before[:20])
        self.assertEqual(process(C.c_void_p(),100*size),bytes(size))
        self.assertEqual(process(C.c_void_p(),0),b'')
        with self.assertRaisesRegex(RuntimeError,'alignment'):
            process(C.c_void_p(),7)

    def test_source_identity_still_pinned(self):
        body=HELPER.read_text(encoding='utf8')
        self.assertIn('device_name(stream) == endpoint and device_index(stream) == expected_index',body)
        self.assertIn('record(loop, context, endpoint, sources[endpoint])',body)
        self.assertIn('C.byref(attrs), 0x0200',body)
        self.assertIn('list_sources(loop, context).get(endpoint) != expected_index',body)

if __name__=='__main__':unittest.main()

