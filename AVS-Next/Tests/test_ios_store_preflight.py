# SPDX-License-Identifier: GPL-3.0-only
"""Synthetic local validation fixtures. No fixture is executable or trusted/signed."""
from datetime import date, datetime, timezone, timedelta
import copy
import hashlib
import json
from pathlib import Path
import plistlib
import struct
import subprocess
import sys
import tempfile
import unittest
from zipfile import ZipFile, ZipInfo

NEXT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(NEXT / "Tools"))
import ios_store_preflight as ios

NOW = datetime(2026,12,16,tzinfo=timezone.utc)
TEAM = "ZZZZZZZZZZ"
BID = "org.avs.fixture"
APP = "Payload/AVS.app/"


def der(tag, data):
    n=len(data)
    b=n.to_bytes(max(1,(n.bit_length()+7)//8),"big")
    return bytes([tag])+(bytes([n]) if n<128 else bytes([0x80|len(b)])+b)+data


def cms(content):
    val=der(6,bytes.fromhex("2a864886f70d010701"))+der(0xa0,der(4,plistlib.dumps(content)))
    signed=der(2,b"\x01")+der(0x31,b"")+der(0x30,val)+der(0x31,b"")
    return der(0x30,der(6,bytes.fromhex("2a864886f70d010702"))+der(0xa0,der(0x30,signed)))


def macho(ftype=2, ent=None, cpu=0x100000c, target=2, sdk=27, signature=True):
    xml=plistlib.dumps(ent) if ent else b""
    direct=struct.pack(">2I",0xfade0c02,8)
    wrapper=struct.pack(">2I",0xfade0b01,8)
    pairs=[(0,direct),(0x10000,wrapper)]
    if ent is not None:
        pairs.append((5,struct.pack(">2I",0xfade7171,8+len(xml))+xml))
    offset=12+8*len(pairs)
    index, raw = b"", b""
    for kind, b in pairs:
        index+=struct.pack(">2I",kind,offset+len(raw))
        raw+=b
    blob=struct.pack(">3I",0xfade0cc0,offset+len(raw),len(pairs))+index+raw
    load=struct.pack("<6I",0x32,24,target,16<<16,sdk<<16,0)
    if signature:
        load+=struct.pack("<4I",0x1d,16,32+len(load)+16,len(blob))
    h=struct.pack("<8I",0xfeedfacf,cpu,0,ftype,1+bool(signature),len(load),0,0)
    return h+load+blob


class IOSStoreReadiness(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.work=Path(self.tmp.name)
        self.ipa=self.work/"candidate.ipa"
        self.manifest=self.work/"NEXT-MANIFEST.json"
        self.source=self.work
        self.manifest.write_text(json.dumps({"schema":1,"series":"AVS Next","files":{}}),encoding="utf8")
        self.ent={"application-identifier":TEAM+"."+BID,"com.apple.developer.team-identifier":TEAM,
                  "get-task-allow":False}
        self.profile={"TeamIdentifier":[TEAM],"ApplicationIdentifierPrefix":[TEAM],
                      "ExpirationDate":(NOW+timedelta(days=365)).replace(tzinfo=None),
                      "DeveloperCertificates":[b"fixture-not-a-real-certificate"],
                      "Entitlements":dict(self.ent,**{"beta-reports-active":True})}
        self.info={"CFBundleIdentifier":BID,"CFBundleShortVersionString":"1.0.0","CFBundleVersion":"751",
                   "CFBundleName":"AVS","CFBundlePackageType":"APPL","CFBundleExecutable":"Runner",
                   "CFBundleSupportedPlatforms":["iPhoneOS"],"DTPlatformName":"iphoneos","DTSDKName":"iphoneos27.1",
                   "DTXcode":"2710","MinimumOSVersion":"16.0","UIDeviceFamily":[1,2],
                   "CFBundleIcons":{"CFBundlePrimaryIcon":{"CFBundleIconName":"AppIcon"}},
                   "UILaunchStoryboardName":"LaunchScreen"}
        self.privacy={"NSPrivacyTracking":False,"NSPrivacyCollectedDataTypes":[],
                      "NSPrivacyAccessedAPITypes":[{"NSPrivacyAccessedAPIType":"NSPrivacyAccessedAPICategoryUserDefaults",
                                                   "NSPrivacyAccessedAPITypeReasons":["CA92.1"]}]}
        self.files={"Assets.car":b"fixture-only","_CodeSignature/CodeResources":b"fixture-only"}
        for fw in ("Flutter","App"):
            self.files[f"Frameworks/{fw}.framework/{fw}"]=macho(6)
            self.files[f"Frameworks/{fw}.framework/_CodeSignature/CodeResources"]=b"fixture-only"
        self.setup()

    def setup(self, runner=None, removed=(), extra=None):
        files=dict(self.files,**{"Info.plist":plistlib.dumps(self.info),
                   "Runner":macho(ent=self.ent) if runner is None else runner,
                   "embedded.mobileprovision":cms(self.profile),
                   "PrivacyInfo.xcprivacy":plistlib.dumps(self.privacy)})
        for name in removed:
            files.pop(name)
        files.update(extra or {})
        with ZipFile(self.ipa,"w") as z:
            for name,data in files.items():
                z.writestr(APP+name,data)
        self.record=self.work/"fixture-record.json"
        record=dict(schema=1,route="testflight-internal",reviewerReference="unit test only",
                    ipaSha256=ios.digest(self.ipa),nextManifestSha256=ios.digest(self.manifest),
                    bundleId=self.info["CFBundleIdentifier"],marketingVersion=self.info["CFBundleShortVersionString"],
                    buildNumber=self.info["CFBundleVersion"],privacyPolicyUrl="https://example.org/privacy",
                    supportUrl="https://example.org/support",reviews={name:{"status":"reviewed","reference":"fixture-no-trust"}
                    for name in ios.BASE_REVIEWS})
        self.record.write_text(json.dumps(record), encoding="utf8")

    def report(self, record=True, now=NOW):
        return ios.inspect(self.ipa,self.record if record else None,self.source,now)
    def codes(self, result=None):
        return [b["code"] for b in (result or self.report())["blockers"]]
    def update(self, **changes):
        cfg=json.loads(self.record.read_text())
        cfg.update(changes)
        self.record.write_text(json.dumps(cfg))

    def test_local_report_never_claims_apple_or_signature_approval(self):
        r=self.report()
        self.assertEqual(r["status"],"LOCAL_PREFLIGHT_PASS_APPLE_VALIDATION_REQUIRED")
        self.assertFalse(r["appleApproved"])
        self.assertFalse(r["networkUsed"])
        self.assertFalse(r["uploaded"])
        self.assertFalse(r["signatureCryptographicallyVerified"])

    def test_no_ipa_is_hold(self):
        self.assertIn("noSignedIpa",self.codes(ios.inspect(source=self.source,now=NOW)))

    def test_missing_record_always_holds(self):
        self.assertIn("missingHumanReview",self.codes(self.report(False)))

    def test_record_must_pin_ipa_version_and_manifest(self):
        for field in ("ipaSha256","nextManifestSha256","marketingVersion","bundleId","buildNumber"):
            with self.subTest(field=field):
                self.setup()
                self.update(**{field:"wrong"})
                self.assertIn("evidenceIdentityMismatch",self.codes())

    def test_rights_and_privacy_not_waivable_by_metadata(self):
        self.update(reviews={})
        self.assertIn("reviewPending:appleGplCompatibility",self.codes())
        self.assertIn("reviewPending:correspondingSource",self.codes())
        self.assertIn("reviewPending:dataFlowsAndAppPrivacy",self.codes())
        self.assertIn("reviewPending:runtimeCodePolicy",self.codes())

    def test_public_routes_require_additional_human_reviews(self):
        for route in ("testflight-external","app-store"):
            with self.subTest(route=route):
                self.update(route=route)
                self.assertIn("reviewPending:internalDeviceAndUpgradeTest",self.codes())

    def test_review_does_not_bypass_starting_sdk_minimums(self):
        self.info["DTSDKName"]="iphoneos26.1";self.info["DTXcode"]="2610"
        self.setup(runner=macho(ent=self.ent,sdk=26))
        self.assertEqual(self.codes(),[])
        later=datetime(2027,4,1,tzinfo=timezone.utc)
        self.assertIn("appIdentityAndBuildMetadata",self.codes(self.report(now=later)))

    def test_platform_placeholder_and_missing_compiled_assets(self):
        self.info["CFBundleIdentifier"]="org.articlevideo.next.avs_next"
        self.setup(removed=("Assets.car",))
        self.assertIn("appIdentityAndBuildMetadata",self.codes())

    def test_macho_must_be_device_and_have_signature(self):
        for kw in ({"target":7},{"cpu":0x1000007},{"signature":False}):
            with self.subTest(kw=kw):
                self.setup(runner=macho(ent=self.ent,**kw))
                self.assertIn("localSigningEvidence",self.codes())

    def test_provisioned_devices_and_debug_entitlements_are_rejected(self):
        self.profile["ProvisionedDevices"]=["TESTDEVICEONLY"]
        self.setup()
        self.assertIn("localSigningEvidence",self.codes())
        self.profile.pop("ProvisionedDevices")
        self.setup(runner=macho(ent=dict(self.ent,**{"get-task-allow":True})))
        self.assertIn("localSigningEvidence",self.codes())

    def test_expired_profile_and_mismatched_team(self):
        expired=copy.deepcopy(self.profile)
        expired["ExpirationDate"]=(NOW-timedelta(days=1)).replace(tzinfo=None)
        self.setup(extra={"embedded.mobileprovision":cms(expired)})
        self.assertIn("localSigningEvidence",self.codes())
        self.setup(runner=macho(ent=dict(self.ent,**{"com.apple.developer.team-identifier":"AAAAAAAAAA"})))
        self.assertIn("localSigningEvidence",self.codes())

    def test_missing_and_malformed_privacy_manifests(self):
        self.setup(removed=("PrivacyInfo.xcprivacy",))
        self.assertIn("appPrivacyManifest",self.codes())
        self.privacy["NSPrivacyTrackingDomains"]=["tracking.example.org"]
        self.setup()
        self.assertIn("privacyManifestSchema",self.codes())

    def test_authorized_data_not_treated_as_executable_but_scripts_are_blocked(self):
        self.setup(extra={"assets/model.task":b"fixture data"})
        self.assertEqual(self.codes(),[])
        self.setup(extra={"assets/hello.py":b"# fixture", "assets/nested.zip":b"fake"})
        self.assertIn("scriptOrArchivePayload",self.codes())
        self.assertEqual(self.report()["scriptPayloadCount"],1)
        self.assertEqual(self.report()["nestedCodeContainerCount"],1)

    def test_omitted_required_flutter_framework(self):
        self.setup(removed=("Frameworks/Flutter.framework/Flutter",))
        self.assertIn("embeddedFrameworks",self.codes())

    def test_preserve_private_filename_details_and_reject_archive_traversal(self):
        self.setup(extra={"secrets/test.p12":b"not-a-real-key"})
        r=self.report()
        self.assertIn("privateFileInIpa", self.codes(r))
        self.assertNotIn("secrets/test.p12", json.dumps(r))
        with ZipFile(self.ipa,"a") as z:
            z.writestr("../escape",b"fixture")
        with self.assertRaisesRegex(ValueError,"unsafe path"):
            self.report(record=False)

    def test_holds_extra_app_and_invalid_urls(self):
        self.update(privacyPolicyUrl="file:///private/notes")
        self.assertIn("policyAndSupportUrls",self.codes())
        with ZipFile(self.ipa,"a") as z:
            z.writestr("Payload/Other.app/Info.plist",b"fake")
        with self.assertRaisesRegex(ValueError,"exactly one"):
            self.report(record=False)

    def test_shape_and_exit_code_are_stable_for_manager(self):
        run=subprocess.run([sys.executable,"-B",str(NEXT/"Tools/ios_store_preflight.py"),"--source",str(self.source)],
                           capture_output=True,text=True)
        self.assertEqual(run.returncode,2)
        self.assertEqual(json.loads(run.stdout)["status"],"HOLD")


if __name__=="__main__":
    unittest.main()
