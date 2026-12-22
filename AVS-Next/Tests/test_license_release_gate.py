# SPDX-License-Identifier: GPL-3.0-only
import hashlib
import json
from pathlib import Path
import shutil
import stat
import subprocess
import sys
import tempfile
import unittest
from zipfile import ZipFile, ZipInfo

NEXT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(NEXT / "Tools"))
import license_release_gate as gate


def dump(path, data):
    path.write_text(json.dumps(data, indent=2), encoding="utf-8")


class ReleaseRightsTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.work = Path(self.tmp.name)
        self.root = self.work / "next"
        self.root.mkdir()
        self.release = dict(schema=1, series="AVS Next", revision="fixture", versionCode=750)
        dump(self.root / "NEXT-RELEASE.json", self.release)
        for name in gate.REQUIRED | {"Core/source.rs", "Flutter/assets/model.task", "private/secret.jks"}:
            path = self.root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            if name == gate.LEGAL_TEXT:
                shutil.copyfile(NEXT / name, path)
            else:
                path.write_text(name, encoding="utf-8")
        self.manifest()
        self.record = {
            "schema": 1, "nextManifestSha256": gate.digest(self.root / "NEXT-MANIFEST.json"),
            "reviewer": "fixture reviewer", "reviewReference": "record A", "files": {}
        }
        for name in gate.REQUIRED:
            self.record["files"][name] = self.row(name, "license-text" if name == gate.LEGAL_TEXT else "avs-original")
        self.review = self.work / "approval.json"
        self.out = self.work / "source.zip"

    def manifest(self):
        files = {p.relative_to(self.root).as_posix(): gate.digest(p) for p in self.root.rglob("*")
                 if p.is_file() and p.name != "NEXT-MANIFEST.json"}
        encoded = json.dumps(files, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode()
        dump(self.root / "NEXT-MANIFEST.json", dict(self.release, files=files,
             source_sha256=hashlib.sha256(encoded).hexdigest()))

    def row(self, name, kind="avs-original", **extra):
        fields = dict(sha256=gate.digest(self.root / name), kind=kind, provenance="fixture provenance",
                      rightsHolder="fixture holder", terms=gate.LICENSE, noticeFiles=[gate.LEGAL_TEXT])
        if kind == "license-text":
            fields["terms"] = "FSF-verbatim-license-text"
        return dict(fields, **extra)

    def check(self, items=None, overrides=None):
        dump(self.review, self.record)
        with ZipFile(self.out, "w") as stream:
            for name in sorted(self.record["files"]) if items is None else items:
                if name in (overrides or {}):
                    stream.writestr(name, overrides[name])
                else:
                    stream.write(self.root / name, name)
        return gate.check_source(self.root, self.review, self.out)

    def test_initial_inventory_separates_scope(self):
        _, _, categories = gate.inventory(self.root)
        self.assertEqual(categories["private/secret.jks"], "excluded")
        self.assertEqual(categories["Flutter/assets/model.task"], "asset-or-packaged-code-review")
        self.assertEqual(categories["Core/source.rs"], "origin-review")
        self.assertEqual(categories[gate.TOOL], "new-original-policy")
        self.assertEqual(categories[gate.LEGAL_TEXT], "fsf-license-text")

    def test_source_zip_with_review(self):
        result = self.check()
        self.assertEqual(result["reviewedPaths"], 5)
        self.assertFalse(result["binaryReleaseCleared"])

    def test_checked_original_can_be_added_individually(self):
        self.record["files"]["Core/source.rs"] = self.row("Core/source.rs")
        self.assertEqual(self.check()["reviewedPaths"], 6)

    def test_notices_remain_with_third_party_asset(self):
        self.record["files"]["Flutter/assets/model.task"] = self.row(
            "Flutter/assets/model.task", "third-party", terms="Apache-2.0")
        with self.assertRaisesRegex(ValueError, "third-party terms"):
            self.check()
        self.record["files"]["Flutter/assets/model.task"]["upstream"] = "https://example.org/model"
        with self.assertRaisesRegex(ValueError, "matching third-party notice terms"):
            self.check()
        # Separate literal license/notice file; a third-party component cannot merely point to the AVS GPL.
        notice = b"fixture third party notice"
        name = "release-support/LICENSE.Apache"
        self.record["files"][name] = dict(kind="third-party", rightsHolder="fixture holder", provenance="reviewed license",
            upstream="https://example.org/LICENSE", sha256=hashlib.sha256(notice).hexdigest(),
            bytes=len(notice), supplemental=True, terms="Apache-2.0", noticeFiles=[name])
        row = self.record["files"]["Flutter/assets/model.task"]
        row.update(upstream="https://example.org/model", noticeFiles=[name])
        self.assertEqual(self.check(overrides={name: notice})["reviewedPaths"], 7)

    def test_cannot_label_model_as_original(self):
        name = "Flutter/assets/model.task"
        self.record["files"][name] = self.row(name)
        with self.assertRaisesRegex(ValueError, "No automatic GPL"):
            self.check()

    def test_excluded_signing_file_cannot_be_approved(self):
        name = "private/secret.jks"
        self.record["files"][name] = self.row(name)
        with self.assertRaisesRegex(ValueError, "excluded"):
            self.check()

    def test_unlisted_path_in_zip(self):
        with self.assertRaisesRegex(ValueError, "Unreviewed ZIP path"):
            self.check([*self.record["files"], "Core/source.rs"])

    def test_archived_missing_license(self):
        with self.assertRaisesRegex(ValueError, "missing an approved path"):
            self.check(set(self.record["files"]) - {gate.LEGAL_TEXT})

    def test_exact_path_stale_approval(self):
        self.record["nextManifestSha256"] = "0" * 64
        with self.assertRaisesRegex(ValueError, "exact Next manifest"):
            self.check()

    def test_modified_offline_source(self):
        (self.root / "Core/source.rs").write_text("changed")
        with self.assertRaisesRegex(ValueError, "Source SHA mismatch"):
            gate.inventory(self.root)

    def test_modified_archive_same_size(self):
        name = gate.TOOL
        with self.assertRaisesRegex(ValueError, "ZIP SHA mismatch"):
            self.check(overrides={name: b"x" * (self.root / name).stat().st_size})

    def test_new_manifest_does_not_permit_modified_license_text(self):
        (self.root / gate.LEGAL_TEXT).write_text("changed")
        self.manifest()
        with self.assertRaisesRegex(ValueError, "GPL verbatim text changed"):
            gate.inventory(self.root)

    def test_case_link_and_traversal_paths_rejected(self):
        self.check()
        for illegal in ("../escape", "dir/NUL.txt", "dir\\escape", "/absolute", "."):
            with self.assertRaisesRegex(ValueError, "Unsafe path"):
                gate.canonical_path(illegal)
        with ZipFile(self.out, "a") as stream:
            link = ZipInfo("Core/source.rs")
            link.external_attr = (stat.S_IFLNK | 0o777) << 16
            stream.writestr(link, "../outside")
        with self.assertRaisesRegex(ValueError, "Special"):
            gate.check_source(self.root, self.review, self.out)

    def test_binary_evidence_binds_artifact_and_holds_ios(self):
        source = self.check()
        app = self.work / "avs.exe"
        app.write_bytes(b"fixture executable")
        evidence = self.work / "windows-review.json"
        record = {key: "fixture evidence" for key in (
            "signedReviewReference", "resolvedDependencyInventoryReference", "buildRecipeAndLocksReference",
            "cleanBuildLogReference", "correspondingSourceCompletenessReference", "noticesAuditReference",
            "distributionTermsReviewReference", "installationInformationDecision")}
        record.update(schema=1, target="windows", sourceDownloadUrl="https://example.org/avs-source.zip",
                      binarySha256=gate.digest(app), sourceZipSha256=source["sourceZipSha256"],
                      nextManifestSha256=source["nextManifestSha256"])
        dump(evidence, record)
        self.assertTrue(gate.check_binary_record(source, evidence, app)["binaryReviewRecordConsistent"])
        self.assertFalse(gate.check_binary_record(source, evidence, app)["binaryReleaseCleared"])
        for key, value, error in [
            ("target", "ios", "App Store is on hold"),
            ("binarySha256", "0"*64, "evidence hash mismatch"),
            ("cleanBuildLogReference", "", "Missing binary review evidence")
        ]:
            dump(evidence, dict(record, **{key: value}))
            with self.assertRaisesRegex(ValueError, error):
                gate.check_binary_record(source, evidence, app)

    def test_cli_default_reports_no_clearance(self):
        run = subprocess.run([sys.executable, "-B", str(NEXT / gate.TOOL), str(self.root)],
                             check=True, capture_output=True, text=True)
        self.assertFalse(json.loads(run.stdout)["binaryReleaseCleared"])
        dump(self.review, {})
        failed = subprocess.run([sys.executable, "-B", str(NEXT / gate.TOOL), str(self.root),
                                 "--record", str(self.review), "--source-zip", str(self.out)],
                                capture_output=True, text=True)
        self.assertEqual(failed.returncode, 2)
        self.assertIn("HOLD", failed.stderr)


if __name__ == "__main__":
    unittest.main()
