# SPDX-License-Identifier: GPL-3.0-only
"""Offline, read-only App Store/TestFlight preflight. Never upload or sign."""
import argparse
import datetime as dt
import hashlib
import json
from pathlib import Path, PurePosixPath
import plistlib
import re
import stat
import struct
import sys
import unicodedata
import zipfile

BUNDLE = re.compile(r"[A-Za-z0-9][A-Za-z0-9-]*(?:\.[A-Za-z0-9][A-Za-z0-9-]*){2,}\Z")
MARKETING = re.compile(r"[0-9]+\.[0-9]+\.[0-9]+\Z")
BUILD = re.compile(r"[0-9]+(?:\.[0-9]+){0,2}\Z")
ROUTES = ("testflight-internal", "testflight-external", "app-store")
BASE_REVIEWS = ("appleGplCompatibility", "correspondingSource", "thirdPartyRights",
                "runtimeCodePolicy", "dataFlowsAndAppPrivacy", "requiredReasonApisAndSdks",
                "exportCompliance", "appleSigningAndProfileTrust", "appStoreConnectIdentity")
PUBLIC_REVIEWS = ("ageRatingAndContentRights", "supportAndReviewMetadata", "internalDeviceAndUpgradeTest")
PRIVATE_TYPES = {".jks", ".keystore", ".key", ".p12", ".pfx", ".pem"}
SCRIPT_TYPES = {".py", ".pyc", ".pyo", ".whl", ".sh", ".ps1", ".jar", ".dex", ".apk", ".dll"}
CODE_CONTAINERS = {".zip", ".tar", ".gz", ".tgz", ".xz", ".7z"}
MIB = 1024 * 1024
SOURCES = {
    "apple-sdk": "https://developer.apple.com/app-store/submitting/",
    "apple-review": "https://developer.apple.com/app-store/review/guidelines/",
    "apple-agreement": "https://developer.apple.com/support/terms/apple-developer-program-license-agreement/",
    "apple-sdk-privacy": "https://developer.apple.com/support/third-party-SDK-requirements/",
    "apple-export": "https://developer.apple.com/help/app-store-connect/manage-app-information/overview-of-export-compliance/",
}
SOURCE_RISKS = {
    "Tools/build.py": "generated Flutter project identity is a development input, not an App Store registration",
    "Adapters/iOS/build_adapter.py": "normal Next route produces unsigned .app and stages Python/native runtimes",
    "Adapters/iOS/ios_python_bundle.py": "embedded interpreter: installed runtime / writable import paths require review",
    "Flutter/assets/embedded_python/comfy_source480.py": "ComfyUI source acquisition: evaluate App Review 2.5.2",
    "Flutter/assets/embedded_python/comfy_dependencies484.py": "Python dependency acquisition: not an approved App Store capability",
    "Flutter/assets/environment/niji_tracker697_source.zip": "bundled source/model archive needs rights and executable-content review",
    "Flutter/lib/comfy_upstream_service479.dart": "upstream release integration: check actual Store-build reachability",
    "Flutter/lib/platform/web_capture_adapter.dart": "web inputs: verify WKWebView route, remote sharing and source permissions",
    "Flutter/pubspec.yaml": "Flutter/path_provider and resolved SDK/package privacy obligations",
}


def require(ok, msg):
    if not ok:
        raise ValueError(msg)


def today():
    return dt.datetime.now(dt.timezone.utc)


def sdk_floor(now):
    # Apple states "starting April 2027"; begin our conservative local gate April 1.
    return 27 if now.date() >= dt.date(2027, 4, 1) else 26


def digest(file):
    with file.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def local_json(path):
    require(path.is_file() and path.stat().st_size <= 2 * MIB, "Evidence JSON missing/too large")
    def unique(pairs):
        result = dict(pairs)
        require(len(result) == len(pairs), "Duplicate JSON key")
        return result
    result = json.loads(path.read_text(encoding="utf8"), object_pairs_hook=unique)
    require(isinstance(result, dict), "Evidence JSON must be an object")
    return result


def secure_names(z):
    items = {}
    canonical = set()
    require(len(z.infolist()) <= 50000, "Archive exceeds member cap")
    total = 0
    for item in z.infolist():
        name = item.orig_filename
        stripped = name[:-1] if item.is_dir() else name
        parts = stripped.split("/")
        require(all(p not in ("", ".", "..") and not p.endswith((".", " "))
                    and "\\" not in p and ":" not in p and all(ord(c) >= 32 for c in p)
                    for p in parts), "Archive has unsafe path")
        key = unicodedata.normalize("NFC", stripped).casefold()
        require(key not in canonical, "Archive has duplicate/aliased path")
        canonical.add(key)
        flag = stat.S_IFMT(item.external_attr >> 16)
        require(flag in (0, stat.S_IFDIR if item.is_dir() else stat.S_IFREG)
                and not item.flag_bits & 1, "Archive contains linked, encrypted, or special member")
        if not item.is_dir():
            items[name] = item
        total += item.file_size
        require(total <= 8 * 1024**3, "Archive exceeds local inspection byte cap")
    require(all(not any(str(parent) in items for parent in PurePosixPath(name).parents)
                for name in items), "Archive contains file/directory conflict")
    return items


def read(z, files, name, limit=2 * MIB):
    item = files.get(name)
    require(item is not None and 0 < item.file_size <= limit, "Missing/invalid member: " + name)
    return z.read(item)


def plist(data):
    obj = plistlib.loads(data)
    require(isinstance(obj, dict), "Property list is not a dictionary")
    return obj


def rd_tlv(data, cursor):
    require(cursor + 2 <= len(data), "Truncated CMS DER")
    tag, length = data[cursor:cursor + 2]
    cursor += 2
    if length & 128:
        count = length & 127
        require(0 < count <= 4 and cursor + count <= len(data), "Invalid CMS length")
        length = int.from_bytes(data[cursor:cursor + count], "big")
        cursor += count
    end = cursor + length
    require(end <= len(data), "Truncated CMS content")
    return tag, data[cursor:end], end


def child(data, pos, expected):
    tag, value, end = rd_tlv(data, pos)
    require(tag == expected, "Invalid CMS eContent structure")
    return value, end


def profile_content(data):
    """Decode CMS payload *without* establishing chain/signer trust."""
    whole, end = child(data, 0, 0x30)
    require(end == len(data), "Trailing CMS bytes")
    oid, p = child(whole, 0, 6)
    require(oid == bytes.fromhex("2a864886f70d010702"), "Provision profile is not CMS SignedData")
    signed, end = child(whole, p, 0xa0)
    require(end == len(whole), "Malformed CMS SignedData wrapper")
    fields, end = child(signed, 0, 0x30)
    require(end == len(signed), "Malformed CMS SignedData")
    _, p = child(fields, 0, 2)
    _, p = child(fields, p, 0x31)
    encapsulated, _ = child(fields, p, 0x30)
    oid, p = child(encapsulated, 0, 6)
    require(oid == bytes.fromhex("2a864886f70d010701"), "Unexpected CMS eContent type")
    wrapped, end = child(encapsulated, p, 0xa0)
    require(end == len(encapsulated), "Trailing CMS eContent")
    content, end = child(wrapped, 0, 4)
    require(end == len(wrapped), "Malformed CMS plist payload")
    return plist(content)


def verify_profile(data, bundle_id, now):
    p = profile_content(data)
    ent = p.get("Entitlements")
    teams = p.get("TeamIdentifier")
    expiry = p.get("ExpirationDate")
    require(isinstance(teams, list) and len(teams) == 1 and isinstance(teams[0], str)
            and re.fullmatch("[A-Z0-9]{10}", teams[0]) and isinstance(ent, dict), "Profile team/entitlements incomplete")
    require(not p.get("ProvisionedDevices") and not p.get("ProvisionsAllDevices")
            and ent.get("get-task-allow", False) is False and ent.get("beta-reports-active") is True,
            "Profile is not an App Store/TestFlight distribution profile")
    require(isinstance(expiry, dt.datetime), "Missing expiration date")
    expiry = expiry if expiry.tzinfo else expiry.replace(tzinfo=dt.timezone.utc)
    require(expiry > now, "Provisioning profile has expired")
    app_id = ent.get("application-identifier")
    prefixes = p.get("ApplicationIdentifierPrefix")
    require(isinstance(prefixes, list) and len(prefixes) == 1 and text(prefixes[0])
            and app_id == prefixes[0] + "." + bundle_id and ent.get("com.apple.developer.team-identifier") == teams[0],
            "Profile app identifier/team does not match explicit bundle ID")
    require(isinstance(p.get("DeveloperCertificates"), list) and p["DeveloperCertificates"]
            and all(isinstance(cert, bytes) for cert in p["DeveloperCertificates"]),
            "No distribution certificates in profile")
    return app_id, teams[0]


def code_entitlements(blob):
    require(len(blob) >= 12, "Code signature too short")
    magic, length, count = struct.unpack_from(">III", blob)
    require(magic == 0xfade0cc0 and 12 + count * 8 <= length <= len(blob) and count <= 512,
            "Missing or malformed embedded signature")
    seen = set()
    xml = None
    for ii in range(count):
        kind, offset = struct.unpack_from(">II", blob, 12 + 8 * ii)
        require(kind not in seen and 12 + count * 8 <= offset <= length - 8,
                "Invalid blob index in embedded signature")
        seen.add(kind)
        if kind == 5: # CSSLOT_ENTITLEMENTS (XML); verification is structural only.
            magic, size = struct.unpack_from(">II", blob, offset)
            require(magic == 0xfade7171 and 8 < size <= length - offset, "Invalid signed entitlement payload")
            xml = plist(blob[offset + 8:offset + size])
    require(0 in seen and 0x10000 in seen, "No CodeDirectory/signature wrapper")
    return xml


def read_macho(z, item, need_entitlements=False):
    with z.open(item) as f:
        header = f.read(32)
        require(len(header) == 32, "Truncated Mach-O header")
        magic, cpu, _, ftype, ncmd, nbytes, _, _ = struct.unpack("<8I", header)
        require(magic == 0xfeedfacf and cpu == 0x0100000c and ftype in (2, 6),
                "Expected thin ARM64 iOS Mach-O executable or dylib")
        require(0 < ncmd <= 2000 and 0 < nbytes <= 2 * MIB, "Invalid Mach-O load commands")
        commands = f.read(nbytes)
        require(len(commands) == nbytes, "Truncated Mach-O load commands")
        off = 0
        build = None
        sig = None
        for _ in range(ncmd):
            require(off + 8 <= nbytes, "Mach-O command truncated")
            cmd, size = struct.unpack_from("<2I", commands, off)
            require(size >= 8 and size % 8 == 0 and off + size <= nbytes, "Malformed Mach-O command")
            if cmd == 0x32:
                require(size >= 24 and build is None, "Invalid LC_BUILD_VERSION")
                target, min_ver, sdk = struct.unpack_from("<3I", commands, off + 8)
                require(target == 2, "Expected physical iOS, not simulator/another platform")
                build = (min_ver, sdk)
            if cmd == 0x1d:
                require(size == 16 and sig is None, "Invalid LC_CODE_SIGNATURE")
                sig = struct.unpack_from("<2I", commands, off + 8)
            off += size
        require(off == nbytes and build is not None, "Missing iOS LC_BUILD_VERSION")
        require(sig is not None and 12 <= sig[1] <= 24 * MIB and 32 + nbytes <= sig[0]
                and sig[0] + sig[1] <= item.file_size, "Missing/out-of-range Mach-O signature load command")
        signed = None
        if need_entitlements:
            f.seek(sig[0])
            signed = code_entitlements(f.read(sig[1]))
            require(isinstance(signed, dict), "XML signed entitlements not available; official verification required")
        return ftype, build, signed


def text(v):
    return isinstance(v, str) and bool(v.strip())


def privacy_manifest(data):
    p = plist(data)
    require(set(p) <= {"NSPrivacyTracking", "NSPrivacyTrackingDomains", "NSPrivacyCollectedDataTypes",
                        "NSPrivacyAccessedAPITypes"} and p and
            type(p.get("NSPrivacyTracking", False)) is bool, "Invalid privacy manifest keys")
    domains = p.get("NSPrivacyTrackingDomains", [])
    require(isinstance(domains, list) and all(text(v) for v in domains)
            and (not domains or p.get("NSPrivacyTracking") is True), "Invalid tracking domains")
    accessed = p.get("NSPrivacyAccessedAPITypes", [])
    require(isinstance(accessed, list) and all(
        isinstance(row, dict) and text(row.get("NSPrivacyAccessedAPIType"))
        and isinstance(row.get("NSPrivacyAccessedAPITypeReasons"), list)
        and row["NSPrivacyAccessedAPITypeReasons"]
        and all(isinstance(v,str) and re.fullmatch(r"[A-Z0-9]{4}\.[1-9][0-9]*", v)
                for v in row["NSPrivacyAccessedAPITypeReasons"])
        for row in accessed), "Invalid Required Reason API declarations")
    collected = p.get("NSPrivacyCollectedDataTypes", [])
    require(isinstance(collected, list) and all(
        isinstance(row,dict) and text(row.get("NSPrivacyCollectedDataType"))
        and type(row.get("NSPrivacyCollectedDataTypeLinked")) is bool
        and type(row.get("NSPrivacyCollectedDataTypeTracking")) is bool
        and isinstance(row.get("NSPrivacyCollectedDataTypePurposes"), list)
        and row["NSPrivacyCollectedDataTypePurposes"] and all(text(v) for v in row["NSPrivacyCollectedDataTypePurposes"])
        for row in collected), "Invalid data collection declarations")


def private_member(path):
    p = PurePosixPath(path)
    low = p.name.lower()
    return p.suffix.lower() in PRIVATE_TYPES or low in {".env", "authorized_keys", "id_rsa", "id_ed25519"} or low.startswith(".env.")


def source_notes(root):
    manifest = root / "NEXT-MANIFEST.json"
    require(manifest.is_file() and not manifest.is_symlink() and not root.is_symlink(), "Next manifest is missing or linked")
    identity = digest(manifest)
    info = local_json(manifest)
    files = info.get("files")
    require(info.get("series") == "AVS Next" and info.get("schema") == 1 and isinstance(files,dict),
            "Not an AVS Next canonical manifest")
    # Only inspect a fixed list of canonical, in-tree inputs. Manager validates the full source separately.
    notes = []
    for name, why in SOURCE_RISKS.items():
        if name not in files:
            continue
        p = root/name
        require(p.is_file() and not p.is_symlink() and p.resolve().is_relative_to(root.resolve())
                and digest(p) == files[name], "Canonical risk input changed: " + name)
        notes.append({"path": name, "review": why, "sha256": files[name]})
    require(digest(manifest)==identity, "Next manifest changed during preflight")
    return {"nextManifestSha256": identity, "knownSourceReviewItems": notes}


def inspect(ipa=None, record=None, source=None, now=None):
    now = now or today()
    result = {"schema": 1, "asOf": now.date().isoformat(), "status": "HOLD", "networkUsed": False,
              "uploaded": False, "signatureCryptographicallyVerified": False, "appleApproved": False,
              "currentLocalMinimumSdkMajor": sdk_floor(now), "officialReferences": SOURCES, "blockers": []}
    hold = lambda code, why: result["blockers"].append({"code": code, "detail": why})
    if source is not None:
        result.update(source_notes(source))
    if ipa is None:
        hold("noSignedIpa", "Select the actual App Store-distribution IPA, not an unsigned .app/.app.partial.")
        return result
    require(ipa.is_file() and not ipa.is_symlink() and ipa.suffix.lower() == ".ipa", "Select a local .ipa regular file")
    stamped = ipa.stat()
    require(stamped.st_size <= 8 * 1024**3, "IPA exceeds local inspect cap")
    checksum = digest(ipa)
    result["ipaSha256"] = checksum
    with zipfile.ZipFile(ipa) as z:
        files = secure_names(z)
        apps = {"/".join(n.split("/")[:2]) for n in files if
                re.match(r"Payload/[^/]+\.app/.+", n)}
        require(len(apps) == 1, "IPA must contain exactly one top-level Payload/*.app")
        root = apps.pop() + "/"
        info = plist(read(z, files, root+"Info.plist"))
        bid, vn, bn, exe = [info.get(x) for x in
                            ("CFBundleIdentifier", "CFBundleShortVersionString", "CFBundleVersion", "CFBundleExecutable")]
        result["identity"] = {"bundleId": bid, "marketingVersion": vn, "buildNumber": bn}
        def valid(action, code):
            try:
                return action()
            except (KeyError, OverflowError, TypeError, ValueError, OSError, RuntimeError,
                    struct.error, plistlib.InvalidFileException, zipfile.BadZipFile) as e:
                hold(code, str(e))
        def validate_info():
            require(isinstance(bid,str) and BUNDLE.fullmatch(bid)
                    and not bid.lower().startswith(("com.example.", "org.articlevideo.next.", "com.yourcompany.")),
                    "Use the explicit registered bundle ID, not the development template")
            require(isinstance(vn,str) and MARKETING.fullmatch(vn) and isinstance(bn,str)
                    and BUILD.fullmatch(bn), "Invalid App Store marketing/build versions")
            require(info.get("CFBundlePackageType") == "APPL" and
                    isinstance(info.get("CFBundleSupportedPlatforms"),list) and
                    "iPhoneOS" in info["CFBundleSupportedPlatforms"], "Not an iPhoneOS app bundle")
            require(info.get("DTPlatformName") == "iphoneos" and re.fullmatch(
                r"iphoneos[0-9]+(?:\.[0-9]+){0,2}", str(info.get("DTSDKName",""))), "Missing actual Xcode device SDK metadata")
            xcode, declared_sdk = info.get("DTXcode"), int(re.search(r"\d+",info["DTSDKName"]).group())
            require(isinstance(xcode,str) and re.fullmatch(r"[0-9]{4,5}",xcode)
                    and int(xcode)//100 >= sdk_floor(now) and declared_sdk >= sdk_floor(now),
                    "IPA does not meet current local Xcode/iOS SDK minimum")
            min_os = str(info.get("MinimumOSVersion",""))
            require(BUILD.fullmatch(min_os) and (sdk_floor(now)<27 or int(min_os.split(".")[0])>=15),
                    "Missing/unacceptable MinimumOSVersion")
            require(isinstance(info.get("UIDeviceFamily"),list)
                    and info["UIDeviceFamily"] and set(info["UIDeviceFamily"])<={1,2},
                    "Missing iPhone/iPad device family")
            require(isinstance(exe,str) and re.fullmatch(r"[A-Za-z0-9_.-]+",exe) and exe not in (".",".."),
                    "Invalid main executable")
            display = info.get("CFBundleDisplayName") or info.get("CFBundleName")
            require(text(display) and display.casefold() not in {"avs_next","runner"}, "Missing store display name")
            require(any(k in info for k in ("CFBundleIcons","CFBundleIconName")), "Missing packaged icon metadata")
            require(any(k in info for k in ("UILaunchStoryboardName","UILaunchScreen")), "Missing launch screen metadata")
            require("Assets.car" in {n.removeprefix(root) for n in files if n.startswith(root)}, "Missing compiled asset catalog")
            # Pasteboard, privacy claims or purpose strings cannot be inferred from SDK manifest.
            for key in ("NSCameraUsageDescription","NSMicrophoneUsageDescription",
                        "NSPhotoLibraryUsageDescription","NSPhotoLibraryAddUsageDescription"):
                if key in info:
                    require(text(info[key]) and info[key].count("$(")==0, "Unresolved purpose string: "+key)
            return declared_sdk
        declared_sdk = valid(validate_info, "appIdentityAndBuildMetadata")
        if declared_sdk is not None:
            result["sdkMajorFromInfo"] = declared_sdk
        def verify_runner():
            require(isinstance(exe,str) and "/" not in exe and root+exe in files, "Missing Runner executable")
            ftype, (min_v, sdk), ent = read_macho(z, files[root+exe], True)
            require(ftype == 2 and sdk>>16 >= sdk_floor(now) and
                    (declared_sdk is None or sdk>>16 == declared_sdk) and min_v>0, "Main Runner SDK load command mismatch")
            require(ent.get("get-task-allow", False) is False, "Development get-task-allow")
            app_id, team = verify_profile(read(z, files, root+"embedded.mobileprovision", 8 * MIB),bid,now)
            require(ent.get("application-identifier") == app_id and ent.get("com.apple.developer.team-identifier") == team,
                    "Signed entitlements do not match distribution profile")
            require(root+"_CodeSignature/CodeResources" in files, "App is unsigned or missing CodeResources")
        valid(verify_runner, "localSigningEvidence")
        def packaged_frameworks():
            for fn in sorted(files):
                if not fn.startswith(root+"Frameworks/"):
                    continue
                rel = PurePosixPath(fn.removeprefix(root))
                if (len(rel.parts)==3 and rel.parts[1].endswith(".framework")
                    and rel.parts[2]==rel.parts[1].removesuffix(".framework")) or rel.suffix==".dylib":
                    ftype, _, _ = read_macho(z,files[fn])
                    require(ftype==6,"Framework binary is not an iOS dylib: "+fn)
                    if rel.parts[1].endswith(".framework"):
                        require(root+"Frameworks/"+rel.parts[1]+"/_CodeSignature/CodeResources" in files,
                                "Framework bundle has no CodeResources: "+rel.parts[1])
            for fw in ("App","Flutter"):
                require(root+f"Frameworks/{fw}.framework/{fw}" in files,"Missing core Flutter framework: "+fw)
            require(not any(n.startswith(root+"PlugIns/") for n in files),
                    "App extension present; requires its own identity, entitlements, privacy and signature inspection")
        valid(packaged_frameworks, "embeddedFrameworks")
        manifests = [n for n in files if n.startswith(root) and PurePosixPath(n).name == "PrivacyInfo.xcprivacy"]
        result["privacyManifests"] = sorted(n.removeprefix(root) for n in manifests)
        if root+"PrivacyInfo.xcprivacy" not in manifests:
            hold("appPrivacyManifest", "This AVS release gate requires the app's reviewed PrivacyInfo.xcprivacy.")
        for name in sorted(manifests):
            valid(lambda name=name:privacy_manifest(read(z,files,name)), "privacyManifestSchema")
        scripts = []
        containers = []
        for name in files:
            p = PurePosixPath(name)
            if private_member(name):
                hold("privateFileInIpa","A private-key/config candidate occurs in the IPA; do not share it.")
                break
            if not name.startswith(root):
                continue
            if p.suffix.lower() in SCRIPT_TYPES or any(part in {"__pycache__", "site-packages"} for part in p.parts):
                scripts.append(name.removeprefix(root))
            elif p.suffix.lower() in CODE_CONTAINERS:
                containers.append(name.removeprefix(root))
        result["scriptPayloadCount"] = len(scripts)
        result["scriptExamples"] = sorted(scripts)[:12]
        result["nestedCodeContainerCount"] = len(containers)
        result["containerExamples"] = sorted(containers)[:12]
        if scripts or containers:
            hold("scriptOrArchivePayload", "AVS's first App Store profile does not accept scripts/code archives. Separate build-only/bootstrap assets, pin reviewable bundled native code, and keep model downloads data-only.")
    finish = ipa.stat()
    require((finish.st_size, finish.st_mtime_ns, finish.st_ino)==(stamped.st_size,stamped.st_mtime_ns,stamped.st_ino),
            "IPA changed during inspection")
    if not result.get("nextManifestSha256"):
        hold("missingCanonicalSource", "Review must be bound to the canonical Next manifest; use --source.")
    if record is None:
        hold("missingHumanReview", "No hash-bound App Store/TestFlight rights and privacy evidence supplied.")
        return result
    e = local_json(record)
    result["route"] = e.get("route")
    expected = dict(result["identity"], ipaSha256=checksum,
                    nextManifestSha256=result.get("nextManifestSha256"))
    if e.get("schema")!=1 or e.get("route") not in ROUTES or not expected["nextManifestSha256"] or any(
        e.get(key)!=value for key,value in expected.items()
    ) or not text(e.get("reviewerReference")):
        hold("evidenceIdentityMismatch", "Evidence does not match this canonical Next revision, IPA, App Store identity, and route.")
        return result
    url = e.get("privacyPolicyUrl")
    support = e.get("supportUrl")
    if not all(isinstance(v,str) and re.fullmatch(r"https://[^/\s?#]+/[^\s]+",v) for v in (url,support)):
        hold("policyAndSupportUrls", "Add reviewed public HTTPS privacy policy and support URLs in App Store Connect; in-app privacy link required.")
    reviews = e.get("reviews")
    needed = BASE_REVIEWS + (PUBLIC_REVIEWS if e["route"]!="testflight-internal" else ())
    for name in needed:
        review = reviews.get(name) if isinstance(reviews,dict) else None
        if not isinstance(review,dict) or review.get("status")!="reviewed" or not text(review.get("reference")):
            hold("reviewPending:"+name,"Missing human-reviewed evidence for this binary and distribution route.")
    if not result["blockers"]:
        result["status"] = "LOCAL_PREFLIGHT_PASS_APPLE_VALIDATION_REQUIRED"
    return result


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("ipa", type=Path, nargs="?")
    p.add_argument("--record", type=Path)
    p.add_argument("--source", type=Path)
    args = p.parse_args()
    try:
        report = inspect(args.ipa,args.record,args.source)
    except (OSError, ValueError, TypeError, RuntimeError, struct.error, plistlib.InvalidFileException, zipfile.BadZipFile) as e:
        report = {"schema":1,"status":"HOLD","networkUsed":False,"uploaded":False,"appleApproved":False,
                  "blockers":[{"code":"invalidInput","detail":str(e)}]}
    print(json.dumps(report,ensure_ascii=True,sort_keys=True,indent=2))
    return 2 if report["status"]=="HOLD" else 0


if __name__=="__main__":
    raise SystemExit(main())
