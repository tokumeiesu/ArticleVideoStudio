# SPDX-License-Identifier: GPL-3.0-only
import io
import shutil
import struct
import subprocess
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'Tools'))
import android_play_preflight as p


def xml(application_id=p.DEFAULT_NEXT_ID, api=36, version=200, flags=''):
    return (f'<manifest xmlns:android="{p.ANDROID[1:-1]}" package="{application_id}" '
            f'android:versionCode="{version}"><uses-sdk android:targetSdkVersion="{api}"/>'
            f'<application {flags}/></manifest>')


def elf(align=16384, offset=0, addr=0, machine=183, count=1):
    head = bytearray(64)
    head[:6] = b'\x7fELF\x02\x01'
    struct.pack_into('<H', head, 18, machine)
    struct.pack_into('<Q', head, 32, 64)
    struct.pack_into('<HH', head, 54, 56, count)
    return bytes(head) + struct.pack('<IIQQQQQQ', 1, 5, offset, addr, 0, 0, 0, align)


def make_aab(path, so=elf(), name='base/lib/arm64-v8a/libavs.so'):
    with zipfile.ZipFile(path, 'w', zipfile.ZIP_DEFLATED) as z:
        z.writestr('BundleConfig.pb', b'synthetic config fixture')
        z.writestr('base/manifest/AndroidManifest.xml', b'synthetic manifest fixture')
        z.writestr(name, so)


class AndroidPlay(unittest.TestCase):
    def test_manifest_valid(self):
        self.assertEqual(p.manifest_info(xml(), p.DEFAULT_NEXT_ID), (36, 200))

    def test_old_id_cannot_be_used(self):
        with self.assertRaisesRegex(ValueError, 'Preview'):
            p.manifest_info(xml(p.PREVIEW_ID), p.PREVIEW_ID)

    def test_package_mismatch(self):
        with self.assertRaisesRegex(ValueError, 'application ID'):
            p.manifest_info(xml('domain.example.example'), p.DEFAULT_NEXT_ID)

    def test_api_low(self):
        with self.assertRaisesRegex(ValueError, 'API 35'):
            p.manifest_info(xml(api=35), p.DEFAULT_NEXT_ID)

    def test_debuggable(self):
        with self.assertRaisesRegex(ValueError, 'Debuggable'):
            p.manifest_info(xml(flags='android:debuggable="true"'), p.DEFAULT_NEXT_ID)

    def test_elf_valid(self):
        p.elf_check(io.BytesIO(elf()), 'arm64-v8a')

    def test_elf_4k_or_bad_congruence(self):
        for broken in [elf(4096), elf(offset=4096), elf(32768, offset=16384)]:
            with self.assertRaisesRegex(ValueError, '16 KB'):
                p.elf_check(io.BytesIO(broken), 'arm64-v8a')

    def test_elf_wrong_machine(self):
        with self.assertRaisesRegex(ValueError, 'ABI'):
            p.elf_check(io.BytesIO(elf(machine=62)), 'arm64-v8a')

    def test_elf_truncated(self):
        with self.assertRaisesRegex(ValueError, 'Truncated'):
            p.elf_check(io.BytesIO(elf(count=2)), 'arm64-v8a')

    def test_aab_unsafe_entry(self):
        with tempfile.TemporaryDirectory() as d:
            aab = Path(d) / 'test.aab'
            make_aab(aab, name='../lib.so')
            with self.assertRaisesRegex(ValueError, 'unsafe'):
                p.inspect_bundle(aab)

    def test_partial_signing_rejected(self):
        with self.assertRaisesRegex(ValueError, 'not covered'):
            p.signer_present('  ?     1044 Wed Dec 16 12:34:00 GMT 2026 base/hole\n\njar verified.\n')

    def mocked_eval(self, *, floor=None, config='PAGE_ALIGNMENT_16K', recognized_cert=True,
                    signer_subject='CN=Fixture', signed='jar verified.'):
        def run(argv):
            if 'validate' in argv:
                return ''
            if 'manifest' in argv:
                return xml()
            if 'config' in argv:
                return config
            if '-jarfile' in argv:
                return 'Owner: '+signer_subject+'\nSHA256: '+('ab:' * 31 + 'ab' if recognized_cert else 'cd' * 32)
            if '-verify' in argv:
                return signed
            raise AssertionError(argv)
        with tempfile.TemporaryDirectory() as d:
            aab, bt = Path(d) / 'test.aab', Path(d) / 'bundletool.jar'
            make_aab(aab)
            bt.touch()
            with patch.object(p, 'BUNDLETOOL_SHA256', p.bundle_digest(bt)):
                return p.evaluate(aab, bt, 'AB' * 32, p.DEFAULT_NEXT_ID, floor, run=run)

    def test_bundletool_mismatch_rejected_before_execution(self):
        with tempfile.TemporaryDirectory() as d:
            aab, bt = Path(d) / 'test.aab', Path(d) / 'bundletool.jar'
            make_aab(aab)
            bt.write_bytes(b'not the official release asset')
            with self.assertRaisesRegex(ValueError, 'bundletool SHA-256'):
                p.evaluate(aab, bt, 'AB' * 32, p.DEFAULT_NEXT_ID, run=lambda cmd: self.fail(cmd))

    def test_aab_full_mock_flow(self):
        self.assertEqual(self.mocked_eval(floor=199)['nativeLibraries'], 1)

    def test_aab_wrong_version(self):
        with self.assertRaisesRegex(ValueError, 'previous Play upload'):
            self.mocked_eval(floor=200)

    def test_aab_4k_zip_config(self):
        with self.assertRaisesRegex(ValueError, 'PAGE_ALIGNMENT'):
            self.mocked_eval(config='PAGE_ALIGNMENT_4K')

    def test_aab_wrong_certificate(self):
        with self.assertRaisesRegex(ValueError, 'certificate mismatch'):
            self.mocked_eval(recognized_cert=False)

    def test_aab_debug_signer(self):
        with self.assertRaisesRegex(ValueError, 'debug signing'):
            self.mocked_eval(signer_subject='CN=Android Debug, O=Android, C=US')

    @unittest.skipUnless(shutil.which('keytool') and shutil.which('jarsigner'), 'JDK required')
    def test_actual_jar_signer_unsigned_and_signed(self):
        with tempfile.TemporaryDirectory() as d:
            bundle, key = Path(d) / 'fixture.aab', Path(d) / 'temporary.p12'
            make_aab(bundle)
            lang = ['-J-Duser.language=en', '-J-Duser.country=US']
            verify = ['jarsigner', *lang, '-verify', '-verbose', str(bundle)]
            with self.assertRaises((ValueError, subprocess.CalledProcessError)):
                p.signer_present(p.capture(verify))
            pw = 'synthetic-test-password'
            p.capture(['keytool', *lang, '-genkeypair', '-alias', 'fixture', '-keyalg', 'RSA',
                       '-dname', 'CN=AVS Fixture', '-validity', '30', '-storetype', 'PKCS12',
                       '-keystore', str(key), '-storepass', pw])
            p.capture(['jarsigner', *lang, '-keystore', str(key), '-storepass', pw,
                       str(bundle), 'fixture'])
            p.signer_present(p.capture(verify))
            report = p.capture(['keytool', *lang, '-printcert', '-jarfile', str(bundle)])
            self.assertEqual(len(p.fingerprints(report)), 1)
            with zipfile.ZipFile(bundle, 'a') as archive:
                archive.writestr('late-unsigned.txt', b'unsigned')
            with self.assertRaisesRegex(ValueError, 'not covered'):
                p.signer_present(p.capture(verify))

if __name__ == '__main__':
    unittest.main()
