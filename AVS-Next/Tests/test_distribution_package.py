# SPDX-License-Identifier: GPL-3.0-only
import json
import pathlib
import plistlib
import stat
import struct
import sys
import tempfile
import unittest
from unittest.mock import patch
from zipfile import ZipFile

sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]/"Tools"))
import distribution_package as d


class Distribution(unittest.TestCase):
    def setUp(self):
        self.fixture=tempfile.TemporaryDirectory()
        self.addCleanup(self.fixture.cleanup)
        self.root=pathlib.Path(self.fixture.name)

    def apple(self,target):
        bundle=self.root/"Fixture.app"
        body=bundle/("Contents" if target=="macos" else "")
        body.mkdir(parents=True)
        p={"CFBundlePackageType":"APPL","CFBundleExecutable":"Runner",
           "CFBundleSupportedPlatforms":["iPhoneOS"],"UILaunchScreen":{"UIColorName":"AppBackground"}}
        (body/"Info.plist").write_bytes(plistlib.dumps(p))
        runner=body/("MacOS/Runner" if target=="macos" else "Runner")
        runner.parent.mkdir(exist_ok=True,parents=True)
        lc=struct.pack("<6I",0x32,24,2,16<<16,27<<16,0)
        runner.write_bytes(struct.pack("<8I",0xfeedfacf,0x0100000c,0,2,1,len(lc),0,0)+lc)
        runner.chmod(0o755)
        (body/"Assets.car").write_bytes(b"fixture, not an Apple asset catalog")
        for fw in ("App","Flutter" if target=="ios" else "FlutterMacOS"):
            binary=body/"Frameworks"/(fw+".framework")/fw
            binary.parent.mkdir(exist_ok=True,parents=True);binary.write_bytes(b"fixture")
        return bundle

    def test_missing_ios_signature_does_not_make_signed_ipa(self):
        out=self.root/"deliver"
        p=d.create("ios",self.apple("ios"),out,"1.0.0",run=lambda *a,**kw:self.fail("Signing called"))
        self.assertEqual(p["status"],"NOT_GENERATED")
        self.assertNotIn("path",p)
        self.assertFalse(list(out.glob("*.ipa")))

    def test_repeatable_development_ipa_resign_label_has_real_payload(self):
        app=self.apple("ios")
        out=self.root/"deliver"
        p=d.create("ios",app,out,"1.0.0",unsigned_ios_development=True)
        self.assertEqual(p["status"],"GENERATED_RESIGN_REQUIRED")
        self.assertFalse(p["storeReady"])
        self.assertTrue(p["path"].endswith("-RESIGN-REQUIRED.ipa"))
        with ZipFile(out/p["path"]) as z:
            self.assertEqual(z.read("Payload/Fixture.app/Info.plist"),(app/"Info.plist").read_bytes())
            self.assertEqual(stat.S_IMODE(z.getinfo("Payload/Fixture.app/Runner").external_attr>>16),0o755)

    def test_missing_assets_and_simulator_prevent_ipa(self):
        app=self.apple("ios")
        (app/"Assets.car").unlink()
        out=self.root/"deliver"
        p=d.create("ios",app,out,"1.0.0",unsigned_ios_development=True)
        self.assertEqual(p["status"],"NOT_GENERATED")
        self.assertFalse(list(out.glob("*.ipa")))

    def test_macos_mock_external_udif_and_verify(self):
        def tool(args,**kw):
            if args[1]=="create":args[-1].write_bytes(b"koly"+b"\0"*508)
        with patch.object(d.platform,"system",return_value="Darwin"), \
             patch.object(d,"find_tool",return_value="mock-hdiutil"):
            p=d.create("macos",self.apple("macos"),self.root/"deliver","1.0.0",run=tool)
        self.assertEqual(p["status"],"GENERATED_LOCAL_CANDIDATE")

    def test_android_never_renames_unrelated_zip(self):
        apk=self.root/"wrong.apk"
        with ZipFile(apk,"w") as z:z.writestr("NotAManifest",b"fake")
        p=d.create("android",apk,self.root/"deliver","1.0.0")
        self.assertEqual(p["status"],"NOT_GENERATED")

    def test_android_requires_original_identical_bits(self):
        apk=self.root/"fixture.apk"
        with ZipFile(apk,"w") as z:
            for n in ("AndroidManifest.xml","classes.dex","lib/arm64-v8a/libavs_ffi.so"):z.writestr(n,b"fixture")
        p=d.create("android",apk,self.root/"deliver","1.0.0")
        self.assertEqual(p["sha256"],d.digest(apk))
        self.assertFalse(p["storeReady"])

    def test_partial_or_unsafe_bundle_does_not_trigger_packager(self):
        p=self.apple("macos")
        p=p.rename(p.with_suffix(".app.partial"))
        r=d.create("macos",p,self.root/"deliver","1.0.0",run=lambda *a,**k:self.fail("packaged partial"))
        self.assertEqual(r["status"],"NOT_GENERATED")

    def test_packager_never_overwrites_directory(self):
        app=self.apple("ios")
        out=self.root/"deliver";out.mkdir();keep=out/"previous";keep.write_text("leave alone")
        with self.assertRaises(FileExistsError):d.create("ios",app,out,"1.0.0",unsigned_ios_development=True)
        self.assertEqual(keep.read_text(),"leave alone")

    def test_icon_is_rgba_png(self):
        p=d.icon_png()
        self.assertEqual(p[:8],b"\x89PNG\r\n\x1a\n")
        self.assertEqual(struct.unpack_from(">II",p,16),(256,256))


if __name__=="__main__":
    unittest.main()

