# SPDX-License-Identifier: GPL-3.0-only
import json
from pathlib import Path
import tempfile
from types import SimpleNamespace
import sys
import unittest
from unittest.mock import patch
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'Tools'))
import build_preflight as p

class Readiness(unittest.TestCase):
    def test_all_five_adapters_match_release_source_contract(self):
        p.source_contracts(ROOT)
        self.assertEqual(set(p.TARGETS),{'windows','linux','macos','android','ios'})

    def test_no_wrong_host_or_apple_development_stage_can_become_native(self):
        self.assertEqual(p.route('windows','linux'),'unsupported')
        self.assertEqual(p.route('linux','windows'),'manager-wsl-linux')
        self.assertEqual(p.route('ios','windows'),'manager-wsl-apple')
        self.assertEqual(p.route('macos','windows',True),'apple-stage-only')
        self.assertEqual(p.route('ios','macos'),'native')
        self.assertEqual(p.route('android','linux'),'native')

    def test_windows_lack_of_directory_links_stops_early(self):
        _,_,r=p.inspect('windows',ROOT,host='windows',symlinks=lambda _:False,bundled=True)
        self.assertIn(('STOP','windows-symlinks'),[(x.severity,x.code) for x in r])

    def test_low_storage_is_blocking_and_linux_prereqs_are_diagnostic(self):
        _,_,r=p.inspect('linux',ROOT,host='linux',disk_usage=lambda _:SimpleNamespace(free=38),
                        which=lambda _:None)
        self.assertIn(('STOP','disk-space'),[(x.severity,x.code) for x in r])
        self.assertIn(('WARN','linux-tools'),[(x.severity,x.code) for x in r])

    def test_android_missing_ndk_and_jdk_are_distinct(self):
        _,_,r=p.inspect('android',ROOT,host='linux',environ={'ANDROID_SDK_ROOT':'fixture'},which=lambda _:None)
        self.assertIn(('STOP','android-sdk-ndk'),[(x.severity,x.code) for x in r])
        self.assertIn(('WARN','android-java'),[(x.severity,x.code) for x in r])

    def test_apple_checks_each_sdk_but_does_not_assert_signing(self):
        with tempfile.TemporaryDirectory() as f:
            sdk=Path(f);calls=[]
            def run(args,_):
                calls.append(args)
                return 'Xcode 27.1' if args[0]=='xcodebuild' else str(sdk) if args[2]=='macosx' else ''
            _,_,m=p.inspect('macos',ROOT,host='macos',probe=run,disk_usage=lambda _:SimpleNamespace(free=10*p.GIB))
            _,_,i=p.inspect('ios',ROOT,host='macos',probe=run,disk_usage=lambda _:SimpleNamespace(free=10*p.GIB))
            self.assertTrue(not any(x.severity=='STOP' for x in m))
            self.assertIn(('STOP','apple-sdk'),[(x.severity,x.code) for x in i])
            self.assertIn(('INFO','ios-signing'),[(x.severity,x.code) for x in i])
            self.assertIn(('xcrun','--sdk','macosx','--show-sdk-path'),calls)
            self.assertIn(('xcrun','--sdk','iphoneos','--show-sdk-path'),calls)

    def test_prior_sdk_error_overrides_otherwise_ready(self):
        with tempfile.TemporaryDirectory() as f:
            work=Path(f);report=work/'build-preflight.json'
            with patch.object(p,'inspect',return_value=('linux','native',[])):
                with self.assertRaisesRegex(p.PreflightError,'SDK cannot validate'):
                    p.admit('android',work,report,prior_failure=('android-sdk-admission','SDK cannot validate'))
            checked=json.loads(report.read_bytes())
            self.assertEqual(checked['status'],'STOP')
            self.assertEqual(checked['findings'][0]['code'],'android-sdk-admission')

    def test_report_before_failure_and_never_promotes_artifact(self):
        with tempfile.TemporaryDirectory() as f:
            work=Path(f); report=work/'build-preflight.json'
            with patch.object(p,'inspect',return_value=('windows','native',[p.Finding('STOP','t','bad fixture')])):
                with self.assertRaisesRegex(p.PreflightError,'bad fixture'):p.admit('windows',work,report)
            value=json.loads(report.read_bytes())
            self.assertEqual(value['status'],'STOP')
            self.assertFalse(value['runtimeVerified'] or value['signed'] or value['artifactGenerated'])

if __name__=='__main__':unittest.main()

