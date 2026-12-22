"""Independent camera ABI and neutral-angle reference, not Dart execution."""
import ctypes as c, math, random, shutil, subprocess, tempfile, unittest, zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class Test(unittest.TestCase):
    @unittest.skipUnless(shutil.which('cc'),'C compiler unavailable')
    def test_device_abi(self):
        with tempfile.TemporaryDirectory() as td:
            so=Path(td)/'fixture.so'
            subprocess.run(['cc','-shared','-fPIC',str(ROOT/'Tests/niji698_fixture.c'),'-o',str(so)],check=True,capture_output=True)
            d=c.CDLL(str(so));cb=c.CFUNCTYPE(None,c.c_int,c.c_char_p,c.c_void_p)
            d.nt_devices.argtypes=[cb,c.c_void_p,c.POINTER(c.c_char),c.c_int];d.nt_devices.restype=c.c_int
            d.SDL_InitSubSystem.argtypes=[c.c_uint32];d.SDL_InitSubSystem.restype=c.c_bool
            d.SDL_QuitSubSystem.argtypes=[c.c_uint32]
            for cycle in range(100):
                mode=cycle%4;d.fixture_mode(mode);devices=[];err=c.create_string_buffer(4096)
                callback=cb(lambda i,n,_:devices.append((i,n.decode())))
                self.assertTrue(d.SDL_InitSubSystem(0x14000))
                try:
                    result=d.nt_devices(callback,None,err,len(err))
                    if mode==0:self.assertEqual(devices,[(1,'USB Camera'),(0,'Integrated Camera')]);self.assertEqual(result,1)
                    elif mode==1:self.assertEqual(devices,[]);self.assertEqual(result,1)
                    elif mode==2:self.assertEqual(result,0);self.assertIn(b'enumeration failure',err.value)
                    else:self.assertEqual([i for i,_ in devices],[1,1]);self.assertEqual(result,1)
                finally:d.SDL_QuitSubSystem(0x14000)
                self.assertEqual(d.fixture_refs(),0)
            self.assertEqual(d.fixture_calls(),100)
            print('100 native fixture enumeration cycles (normal/empty/error/duplicate)')
    def test_neutral_reference(self):
        rng=random.Random(698)
        for _ in range(2000):
            a,b=[rng.uniform(-180,180) for _ in range(2)];delta=(a-b+180)%360-180
            reference=math.degrees(math.atan2(math.sin(math.radians(a-b)),math.cos(math.radians(a-b))))
            self.assertAlmostEqual(delta,reference,places=10)
        self.assertEqual(((-179-179)+180)%360-180,2)
        print('2000 independent angular difference comparisons')
    def test_source_connections(self):
        with zipfile.ZipFile(ROOT/'Flutter/assets/environment/niji_tracker697_source.zip') as z:
            header=z.read('native/tracker/embedded.h').decode();up=z.read('native/tracker/embedded.cpp').decode()
            self.assertIn('nt_devices(void(*)(int,const char*,void*)',header)
            self.assertIn('callback(device.id,device.name.c_str(),context)',up)
        a=(ROOT/'Flutter/lib/niji_camera698.dart').read_text();b=(ROOT/'Flutter/lib/niji_embedded696.dart').read_text();g=(ROOT/'Flutter/lib/niji_live607.dart').read_text();e=(ROOT/'Flutter/lib/environment_niji_tracker697.dart').read_text()
        for token in ['NativeCallable<_DeviceCallback698>.isolateLocal','callback?.close()','seen.add(index)','quit(flags)','nt_devices','NijiHeadNeutral698']:self.assertIn(token,a)
        for token in ['_listing698=true','finally{_listing698=false;}','_validatedSdk698()','expectedName698','NijiHeadNeutral698.apply','if(!receiving)return false','_neutral698={};clear()']:self.assertIn(token,b)
        for token in ['DropdownButton<int>','Refresh cameras','No cameras found','Calibrate head','Reset calibration','expectedName698:selected.name','session.reset()']:self.assertIn(token,g)
        self.assertIn('NijiEmbedded696.listing698',e)
if __name__=='__main__':unittest.main(verbosity=2)
