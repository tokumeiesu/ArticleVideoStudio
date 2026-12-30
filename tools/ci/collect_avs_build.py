"""Require a packaged candidate from this checkout; never publish a release."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil

EXTENSIONS = {
    "windows": "-Setup.exe",
    "linux": ".AppImage",
    "android": ".apk",
    "macos": ".dmg",
    "ios": "-RESIGN-REQUIRED.ipa",
}


def sha256(path):
    with path.open("rb") as file:
        return hashlib.file_digest(file, "sha256").hexdigest()


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def collect(root, target):
    jobs = list((root / "BuildWork").glob(f"{target}-*/candidate.json"))
    if len(jobs) != 1:
        raise ValueError(f"Expected exactly one fresh {target} build receipt, got {len(jobs)}")
    receipt = jobs[0]
    record = read(receipt)
    manifest = sha256(root / "AVS-Next" / "NEXT-MANIFEST.json")
    if record.get("target") != target or record.get("source_manifest_sha256") != manifest:
        raise ValueError("Candidate target/source mismatch")
    package = record.get("distribution", {})
    status = "GENERATED_RESIGN_REQUIRED" if target == "ios" else "GENERATED_LOCAL_CANDIDATE"
    if package.get("status") != status:
        raise ValueError(f"Distribution package was not created: {package.get('reason', package.get('status'))}")
    if any(package.get(key) is not False for key in ("runtimeVerified", "storeReady", "uploaded")):
        raise ValueError("Unexpected distribution verification status")
    if target == "ios" and package.get("signature") != "unsigned-resign-required":
        raise ValueError("Expected explicit unsigned iOS candidate")
    directory = receipt.parent / "Distribution"
    product = receipt.parent / package["path"]
    if product.is_symlink() or product.resolve().parent != directory.resolve():
        raise ValueError("Invalid package location")
    if not product.name.endswith(EXTENSIONS[target]) or not product.is_file():
        raise ValueError("Unexpected package type or missing file")
    if not product.stat().st_size or package.get("bytes") != product.stat().st_size:
        raise ValueError("Package size mismatch")
    checksum = sha256(product)
    if checksum != package.get("sha256"):
        raise ValueError("Package SHA-256 mismatch")
    out = root / "CIArtifacts"
    out.mkdir(exist_ok=False)
    copied = out / product.name
    shutil.copy2(product, copied)
    if sha256(copied) != checksum:
        raise ValueError("Package changed during collection")
    (out / "SHA256SUMS").write_text(f"{checksum}  {product.name}\n", encoding="utf-8")
    shutil.copy2(receipt, out / "candidate.json")
    return copied


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("target", choices=EXTENSIONS)
    args = parser.parse_args()
    print(collect(Path.cwd(), args.target))
