import json
from pathlib import Path
import tempfile
import unittest

from collect_avs_build import EXTENSIONS, collect, sha256


class CollectionTests(unittest.TestCase):
    def setUp(self):
        self.sandbox = tempfile.TemporaryDirectory()
        self.addCleanup(self.sandbox.cleanup)
        self.root = Path(self.sandbox.name)
        source = self.root / "AVS-Next"
        source.mkdir()
        self.manifest = source / "NEXT-MANIFEST.json"
        self.manifest.write_text("{}", encoding="utf-8")

    def stage(self, target, status=None):
        work = self.root / "BuildWork" / (target + "-one")
        dist = work / "Distribution"
        dist.mkdir(parents=True)
        product = dist / ("AVS-Next-1.0.0" + EXTENSIONS[target])
        product.write_bytes(b"fixture, not a real build")
        item = {
            "target": target,
            "source_manifest_sha256": sha256(self.manifest),
            "distribution": {
                "status": status or (
                    "GENERATED_RESIGN_REQUIRED" if target == "ios" else "GENERATED_LOCAL_CANDIDATE"
                ),
                "runtimeVerified": False,
                "storeReady": False,
                "uploaded": False,
                "path": str(product.relative_to(work)),
                "bytes": product.stat().st_size,
                "sha256": sha256(product),
                "signature": "unsigned-resign-required" if target == "ios" else "not-attested",
            },
        }
        receipt = work / "candidate.json"
        receipt.write_text(json.dumps(item), encoding="utf-8")
        return receipt, product

    def test_all_targets_collect(self):
        for target in EXTENSIONS:
            with self.subTest(target=target):
                self.setUp()
                receipt, product = self.stage(target)
                result = collect(self.root, target)
                self.assertEqual(result.read_bytes(), product.read_bytes())
                self.assertEqual((result.parent / "candidate.json").read_bytes(), receipt.read_bytes())

    def test_rejects_missing_record_and_skipped_packaging(self):
        with self.assertRaisesRegex(ValueError, "fresh"):
            collect(self.root, "linux")
        self.stage("linux", "NOT_GENERATED")
        with self.assertRaisesRegex(ValueError, "was not created"):
            collect(self.root, "linux")

    def test_rejects_wrong_source_and_changed_package(self):
        receipt, product = self.stage("macos")
        product.write_bytes(b"!" * product.stat().st_size)
        with self.assertRaisesRegex(ValueError, "SHA-256"):
            collect(self.root, "macos")
        self.manifest.write_bytes(b"not the manifest for this job")
        with self.assertRaisesRegex(ValueError, "source mismatch"):
            collect(self.root, "macos")

    def test_rejects_unexpected_ios_signing_state_and_escaping_path(self):
        receipt, _ = self.stage("ios")
        item = json.loads(receipt.read_text(encoding="utf-8"))
        item["distribution"]["signature"] = "claimed-signed"
        receipt.write_text(json.dumps(item), encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "unsigned"):
            collect(self.root, "ios")
        item["distribution"]["signature"] = "unsigned-resign-required"
        item["distribution"]["path"] = "../outside-RESIGN-REQUIRED.ipa"
        receipt.write_text(json.dumps(item), encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "location"):
            collect(self.root, "ios")


if __name__ == "__main__":
    unittest.main()
