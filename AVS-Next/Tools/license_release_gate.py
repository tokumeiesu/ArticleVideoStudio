# SPDX-License-Identifier: GPL-3.0-only
"""Offline source/rights inventory and release-approval checker for AVS Next.

This is a conservative procedural gate, not a legal opinion or a publisher.
It never extracts/runs archive members, edits the input, or uses the network.
"""
import argparse
import collections
import hashlib
import json
from pathlib import Path, PurePosixPath
import re
import stat
import sys
import unicodedata
import zipfile

LICENSE = "GPL-3.0-only"
DOC = "Docs/licensing/"
LEGAL_TEXT = DOC + "GPL-3.0-only.txt"
GPL_TEXT_SHA256 = "8ceb4b9ee5adedde47b31e975c1d90c73ad27b6b165a1dcd80c7c545eb65b903"
SCOPE = DOC + "SCOPE.md"
TOOL = "Tools/license_release_gate.py"
TEST = "Tests/test_license_release_gate.py"
NEW_POLICY = frozenset({SCOPE, TOOL, TEST, DOC + "CORRESPONDING-SOURCE.md"})
REQUIRED = NEW_POLICY | {LEGAL_TEXT}
BLOCKED_EXT = {".p12", ".pem", ".pfx", ".key", ".jks", ".keystore", ".mobileprovision", ".pyc", ".pyo"}
ASSET_EXT = {".pptx", ".zip", ".tar", ".gz", ".safetensors", ".gguf", ".onnx",
             ".task", ".ttf", ".otf", ".sf2", ".dll", ".so", ".exe", ".a", ".dylib"}
RIGHTS = {"avs-original", "third-party", "license-text"}
RELEASE_TARGETS = {"windows", "linux", "android", "macos"}
SHA = re.compile(r"[0-9a-f]{64}\Z")
SPDX = re.compile(r"[A-Za-z0-9.+() -]{1,110}\Z")


def require(ok, msg):
    if not ok:
        raise ValueError(msg)


def canonical_path(value):
    require(isinstance(value, str), "Path is not text")
    path = PurePosixPath(value)
    # Same path on Windows/macOS and Git; no aliases, unsafe NTFS names or ADS.
    require(value and path.parts and path.as_posix() == value and not path.is_absolute()
            and not any(c in value for c in '\\:<>"|?*') and all(ord(c) >= 32 for c in value) and
            all(part not in {".", ".."} and not part.endswith((".", " "))
                and not re.fullmatch(r"(?i)(con|prn|aux|nul|com[1-9¹²³]|lpt[1-9¹²³])(?:\..*)?", part)
                for part in path.parts), "Unsafe path: " + value)
    return path


def alias(name):
    return unicodedata.normalize("NFC", name).casefold()


def digest(file):
    with file.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def details(path):
    p = canonical_path(path)
    low = path.lower()
    if p.suffix.lower() in BLOCKED_EXT or any(
        x.lower() in {".git", ".env", "signing", "keystore", "__pycache__", ".dart_tool", ".ssh"}
        for x in p.parts
    ) or re.fullmatch(r"\.env\..*", p.name.lower()):
        return "excluded"
    if path in NEW_POLICY:
        return "new-original-policy"
    if path == LEGAL_TEXT:
        return "fsf-license-text"
    if p.suffix.lower() in ASSET_EXT or low.startswith("flutter/assets/"):
        return "asset-or-packaged-code-review"
    if "thirdparty" in low or "third-party" in low or re.search(
        r"niji|inochi|photocraft|openutau|voicevox|aivis|comfy|whisper|llama|ffmpeg", low
    ):
        return "origin-and-notices-review"
    return "origin-review"


def object_json(file):
    def unique(pairs):
        result = {}
        for key, value in pairs:
            require(key not in result, "Duplicate JSON key: " + key)
            result[key] = value
        return result
    with file.open(encoding="utf-8") as stream:
        result = json.load(stream, object_pairs_hook=unique)
    require(isinstance(result, dict), "Expected object: " + str(file))
    return result


def inventory(root):
    manifest = root / "NEXT-MANIFEST.json"
    require(not root.is_symlink() and not manifest.is_symlink() and
            not (root / "NEXT-RELEASE.json").is_symlink(), "Linked source root/release manifest")
    release = object_json(root / "NEXT-RELEASE.json")
    info = object_json(manifest)
    require(info.get("schema") == 1 and info.get("series") == "AVS Next" and
            type(info.get("versionCode")) is int and
            all(release.get(k) == info.get(k) for k in ("series", "schema", "revision", "versionCode")),
            "Next release identity mismatch")
    files = info.get("files")
    require(isinstance(files, dict) and files and "NEXT-RELEASE.json" in files
            and manifest.name not in files, "Invalid manifest inventory")
    for name, checksum in files.items():
        canonical_path(name)
        require(isinstance(checksum, str) and SHA.fullmatch(checksum), "Invalid SHA: " + name)
    encoded = json.dumps(files, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode()
    require(hashlib.sha256(encoded).hexdigest() == info.get("source_sha256"), "Invalid inventory SHA")
    found = set()
    for file in root.rglob("*"):
        require(not file.is_symlink() and not getattr(file, "is_junction", lambda: False)(),
                "Linked source path")
        if file.is_file():
            found.add(file.relative_to(root).as_posix())
        else:
            require(file.is_dir(), "Special source entry")
    require(found == set(files) | {manifest.name}, "Source inventory contains missing or extra files")
    require(len({alias(name) for name in found}) == len(found), "Source names alias in case")
    for name, checksum in files.items():
        require(digest(root / name) == checksum, "Source SHA mismatch: " + name)
    require(LEGAL_TEXT not in files or files[LEGAL_TEXT] == GPL_TEXT_SHA256, "GPL verbatim text changed")
    classified = {name: details(name) for name in sorted(files)}
    return digest(manifest), files, classified


def text(value):
    return isinstance(value, str) and bool(value.strip())


def reviewed_files(approval, manifest_sha, files, classification):
    require(approval.get("schema") == 1 and approval.get("nextManifestSha256") == manifest_sha,
            "Approval not tied to this exact Next manifest")
    require(text(approval.get("reviewer")) and text(approval.get("reviewReference")),
            "Missing explicit rights review reference")
    rows = approval.get("files")
    require(isinstance(rows, dict) and REQUIRED <= set(rows),
            "License text, scope, and new release-policy sources must be listed")
    for name, row in rows.items():
        canonical_path(name)
        classify = classification.get(name, details(name))
        require(classify != "excluded" and isinstance(row, dict), "Out of scope or excluded: " + name)
        if name in files:
            require(row.get("sha256") == files[name], "Approval tied to wrong source bytes: " + name)
        else:
            checksum = row.get("sha256")
            size = row.get("bytes")
            require(name.startswith("release-support/") and row.get("supplemental") is True
                    and isinstance(checksum, str) and SHA.fullmatch(checksum) and type(size) is int
                    and 0 <= size <= 512 * 1024**2, "Unapproved supplementary source path: " + name)
        kind = row.get("kind")
        require(kind in RIGHTS and text(row.get("provenance")) and text(row.get("rightsHolder")),
                "Missing rights classification/evidence: " + name)
        terms = row.get("terms")
        if kind == "avs-original":
            require(terms == LICENSE and name != LEGAL_TEXT and
                    classify not in {"asset-or-packaged-code-review", "origin-and-notices-review"},
                    "No automatic GPL grant for assets or third-party-origin candidates: " + name)
        elif kind == "license-text":
            require(name == LEGAL_TEXT and terms == "FSF-verbatim-license-text", "Wrong license text entry")
        else:
            require(name not in REQUIRED and isinstance(terms, str) and bool(SPDX.fullmatch(terms))
                    and terms not in {"NOASSERTION", "NONE"} and text(row.get("upstream")),
                    "Missing third-party terms/upstream: " + name)
        notices = row.get("noticeFiles")
        require(isinstance(notices, list) and notices and all(
            isinstance(n, str) and isinstance(rows.get(n), dict)
            and rows[n].get("kind") in {"license-text", "third-party"}
            for n in notices
        ), "Missing notice file in release set: " + name)
        if kind == "third-party" and terms != LICENSE:
            require(any(rows[n].get("kind") == "third-party" and rows[n].get("terms") == terms
                        for n in notices), "No matching third-party notice terms: " + name)
    return rows


def check_source(root, approval_path, archive):
    manifest_sha, files, classification = inventory(root)
    rows = reviewed_files(object_json(approval_path), manifest_sha, files, classification)
    with zipfile.ZipFile(archive) as zipped:
        names, folded = set(), set()
        for info in zipped.infolist():
            name = info.filename
            canonical_path(name)
            require(not info.is_dir() and stat.S_IFMT(info.external_attr >> 16) in (0, stat.S_IFREG)
                    and alias(name) not in folded, "Special, directory or duplicate ZIP path: " + name)
            names.add(name)
            folded.add(alias(name))
            require(name in rows, "Unreviewed ZIP path: " + name)
            size = (root / name).stat().st_size if name in files else rows[name]["bytes"]
            require(info.file_size == size, "ZIP size mismatch: " + name)
            with zipped.open(info) as stream:
                require(hashlib.file_digest(stream, "sha256").hexdigest() == rows[name]["sha256"],
                        "ZIP SHA mismatch: " + name)
        require(names == set(rows), "ZIP is missing an approved path")
    return {"sourceZipSha256": digest(archive), "reviewedPaths": len(rows), "nextManifestSha256": manifest_sha,
            "binaryReleaseCleared": False}


def check_binary_record(source_result, evidence_path, binary):
    record = object_json(evidence_path)
    require(record.get("schema") == 1 and record.get("target") in RELEASE_TARGETS,
            "Unknown target or iOS/App Store is on hold")
    require(record.get("nextManifestSha256") == source_result["nextManifestSha256"]
            and record.get("sourceZipSha256") == source_result["sourceZipSha256"]
            and record.get("binarySha256") == digest(binary),
            "Binary/source/manifest evidence hash mismatch")
    for key in ("signedReviewReference", "resolvedDependencyInventoryReference", "buildRecipeAndLocksReference",
                "cleanBuildLogReference", "correspondingSourceCompletenessReference",
                "noticesAuditReference", "distributionTermsReviewReference", "installationInformationDecision"):
        require(text(record.get(key)), "Missing binary review evidence: " + key)
    require(isinstance(record.get("sourceDownloadUrl"), str)
            and re.fullmatch(r"https://[^/\s?#]+/[^\s]+", record["sourceDownloadUrl"]),
            "No HTTPS source delivery URL")
    return dict(source_result, binaryReviewRecordConsistent=True,
                target=record["target"], binarySha256=record["binarySha256"])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("next_root", type=Path)
    parser.add_argument("--record", type=Path)
    parser.add_argument("--source-zip", type=Path)
    parser.add_argument("--binary-evidence", type=Path)
    parser.add_argument("--binary", type=Path)
    parser.add_argument("--details", action="store_true")
    args = parser.parse_args()
    if bool(args.record) != bool(args.source_zip) or bool(args.binary) != bool(args.binary_evidence) or (
        args.binary and not args.source_zip
    ):
        parser.error("--record and --source-zip are paired; --binary-evidence and --binary require both")
    try:
        if args.source_zip:
            output = check_source(args.next_root, args.record, args.source_zip)
            if args.binary:
                output = check_binary_record(output, args.binary_evidence, args.binary)
        else:
            sha, _, rows = inventory(args.next_root)
            output = {"nextManifestSha256": sha, "categories": dict(collections.Counter(rows.values())),
                      "binaryReleaseCleared": False}
            if args.details:
                output["paths"] = rows
    except (OSError, ValueError, TypeError, RuntimeError, zipfile.BadZipFile) as error:
        print("HOLD: " + str(error), file=sys.stderr)
        return 2
    print(json.dumps(output, ensure_ascii=False, sort_keys=True, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
