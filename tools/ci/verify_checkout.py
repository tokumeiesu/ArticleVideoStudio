"""Validate the files and bytes of the checked-out public AVS build input."""
from hashlib import sha256
import json
from pathlib import Path, PurePosixPath
import sys


def digest(data):
    return sha256(data).hexdigest()


def validate(root):
    manifest_name = "NEXT-MANIFEST.json"
    sums_name = "SOURCE-SNAPSHOT.sha256"
    manifest = json.loads((root / manifest_name).read_bytes())
    index = manifest["files"]
    if digest(json.dumps(index, sort_keys=True, separators=(",", ":"),
                         ensure_ascii=False).encode()) != manifest["source_sha256"]:
        raise ValueError("Source manifest index digest mismatch")
    found = set()
    for entry in root.rglob("*"):
        rel = entry.relative_to(root).as_posix()
        if entry.is_symlink():
            raise ValueError(f"Symlink in AVS source: {rel}")
        if entry.is_file() and rel != manifest_name:
            found.add(rel)
    if found != index.keys():
        raise ValueError(f"Unexpected AVS inventory: missing {sorted(index.keys() - found)[:8]}, "
                         f"extra {sorted(found - index.keys())[:8]}")
    for name, expected in index.items():
        rel = PurePosixPath(name)
        if rel.is_absolute() or rel.as_posix() != name or ".." in rel.parts or "\\" in name:
            raise ValueError(f"Unsafe source path: {name}")
        if digest((root / name).read_bytes()) != expected:
            raise ValueError(f"Source manifest does not match this checkout: {name}")
    sums = "".join(f"{h}  {name}\n" for name, h in sorted(index.items()) if name != sums_name)
    if sums.encode() != (root / sums_name).read_bytes():
        raise ValueError("Source snapshot checksums do not match source manifest")
    return len(index)


if __name__ == "__main__":
    print(f"Verified {validate(Path(sys.argv[1]))} source files")
