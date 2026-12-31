"""Regression for the official notice-free iOS ORT XCFramework."""
from pathlib import Path
import shutil
import sys
import tempfile
import unittest

ADAPTER = Path(__file__).resolve().parents[2] / "AVS-Next" / "Adapters" / "iOS"
sys.path.insert(0, str(ADAPTER))
import apple_voice_bundle as voice


class IosOrtNoticesTest(unittest.TestCase):
    def test_missing_archive_notices_get_verified_official_sources_on_ios(self):
        def archive_files(_):
            return [("Info.plist", b"fixture for notice-free archive")]
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            voice.notices(root / "fixture.zip", archive_files, root / "output", "ort",
                          fixed_ios_ort=True)
            for name in voice.IOS_ORT_SOURCE_NOTICES:
                self.assertEqual((root / "output" / ("ort-source-" + name)).read_bytes(),
                                 (ADAPTER / "VoiceOrtNotices" / name).read_bytes())
            with self.assertRaisesRegex(ValueError, "Upstream notice text missing: ort"):
                voice.notices(root / "fixture.zip", archive_files, root / "other", "ort")

    def test_tampered_notice_cannot_partially_publish_any_notice(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            source = root / "source"
            shutil.copytree(ADAPTER / "VoiceOrtNotices", source)
            path = source / "ONNXRuntime-ThirdPartyNotices.txt"
            data = path.read_bytes()
            path.write_bytes(b"x" + data[1:])
            out = root / "output"
            with self.assertRaisesRegex(ValueError, "notice SHA256 mismatch"):
                voice.ios_ort_source_notices(out, source)
            self.assertFalse(out.exists())
