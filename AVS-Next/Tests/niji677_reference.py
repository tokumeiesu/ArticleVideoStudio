"""Independent VMC option reference and source wiring checks, not Dart execution."""
import unittest,zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def port(s):
    if not 1<=len(s)<=5 or any(not '0'<=c<='9' for c in s):return None
    n=int(s)
    return n if 1<=n<=65535 else None
class Test(unittest.TestCase):
    def test_port(self):
        for n in range(1,65536):self.assertEqual(port(str(n)),n)
        for s in ('','0','65536','-1','+1','1.0',' 39540','39540 ','１２３','39540\n','9'*30):self.assertIsNone(port(s))
        self.assertEqual(port('00001'),1)
    def test_wiring(self):
        a=(ROOT/'Flutter/lib/niji_vmc676.dart').read_text();b=(ROOT/'Flutter/lib/niji_live607.dart').read_text()
        for word in ('parsePort','c<48||c>57','n<=65535'):self.assertIn(word,a)
        for word in ('final port=vmcPort;if(port==null)return','InternetAddress.loopbackIPv4,port','source.vmcPort==null?null','enabled:!source.vmcRunning&&!source.vmcStarting','vmcRunning&&vmcSignals.isNotEmpty','Waiting for mapped signals','onChanged:source.setVmcPortText'):self.assertIn(word,b)
    def test_upstream(self):
        with zipfile.ZipFile('/mnt/data/nijiexpose-main.zip') as z:
            a=z.read('nijiexpose-main/native/src/tracking/ext/exvmc.cpp').decode();b=z.read('nijiexpose-main/native/src/tracking/ext/exvmc.hpp').decode()
        self.assertIn('options.contains("port")',a);self.assertIn('value>65535',a);self.assertIn('port=39540',b);self.assertIn('return {"port","address"}',b)
if __name__=='__main__':unittest.main(verbosity=2)
