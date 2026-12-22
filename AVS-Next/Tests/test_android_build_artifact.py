"""Fixtures: SDK layouts and minimal ZIP structure; not a device build."""
from pathlib import Path
from subprocess import CalledProcessError
from types import SimpleNamespace
from unittest.mock import patch
import sys
import tempfile
import unittest
import zipfile

ADAPTER_DIR = Path(__file__).resolve().parents[1]/'Adapters'/'Android'
sys.path.insert(0, str(ADAPTER_DIR))
import android_toolchain as tc
import build_adapter as adapter

def put(path, payload=b'test fixture'):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(payload)
    return path

def sdk_at(sdk, *, host='Windows', ndk_revision=tc.NDK_REVISION, with_ndk=True):
    tag = tc.HOST_TAGS[host][-1]
    ext = '.exe' if host == 'Windows' else ''
    put(sdk/'platform-tools'/('adb'+ext))
    put(sdk/'platforms'/f'android-{tc.ANDROID_PLATFORM}'/'android.jar')
    ndk = sdk/'ndk'/tc.NDK_REVISION
    clang = ndk/'toolchains'/'llvm'/'prebuilt'/tag/'bin'/('clang++'+ext)
    if with_ndk:
        put(ndk/'source.properties', ('Pkg.Revision = '+ndk_revision+'\n').encode())
        put(clang)
        put(clang.parent.parent/'sysroot'/'usr'/'include'/'jni.h')
    return sdk, ndk, clang

class AndroidBuildArtifact(unittest.TestCase):
    def test_windows_studio_default_after_incomplete_manager_sdk(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            appdata = root/'ユーザー名'/'AppData'/'Local'
            default = sdk_at(appdata/'Android'/'Sdk')
            sdk_at(root/'Manager Cache', with_ndk=False)
            env = {'LOCALAPPDATA':str(appdata)}
            self.assertEqual(tc.configure_android_toolchain(env, sdk_dirs=[root/'Manager Cache'], host='Windows', home=root), default)
            self.assertEqual(env['ANDROID_HOME'], str(default[0]))
            self.assertEqual(env['ANDROID_SDK_ROOT'], env['ANDROID_HOME'])
            self.assertEqual(env['ANDROID_NDK_HOME'], str(default[1]))
            self.assertEqual(env['ANDROID_NDK_ROOT'], env['ANDROID_NDK_HOME'])

    def test_manager_cache_when_installed(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            cache = sdk_at(root/'Manager Cache')
            sdk_at(root/'Studio SDK')
            env = {'ANDROID_HOME':str(root/'Studio SDK')}
            self.assertEqual(tc.find_android_toolchain(env, sdk_dirs=[cache[0]], host='Windows', home=root), cache)

    def test_stale_ndk_environment_does_not_override_valid_sdk(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            sdk, ndk, compiler = sdk_at(root/'Custom SDK')
            env = {'ANDROID_HOME':str(sdk), 'ANDROID_NDK_HOME':str(root/'Wrong')}
            self.assertEqual(tc.find_android_toolchain(env, host='Windows', home=root), (sdk, ndk, compiler))

    def test_explicit_ndk_path_can_discover_its_sdk(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            sdk, ndk, compiler = sdk_at(root/'Custom SDK')
            env = {'ANDROID_NDK_ROOT':str(ndk)}
            self.assertEqual(tc.find_android_toolchain(env, host='Windows', home=root), (sdk, ndk, compiler))

    def test_wrong_revision_fails(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            sdk_at(root/'SDK', ndk_revision='29.0.0')
            with self.assertRaisesRegex(RuntimeError, tc.NDK_REVISION):
                tc.find_android_toolchain({'ANDROID_HOME':str(root/'SDK')}, host='Windows', home=root)

    def test_host_incompatible_ndk_fails(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            sdk, _, _ = sdk_at(root/'Sdk')
            put(sdk/'platform-tools'/'adb')
            with self.assertRaisesRegex(RuntimeError, 'wrong host'):
                tc.find_android_toolchain({'ANDROID_HOME':str(sdk)}, host='Linux', home=root)

    def test_missing_ndk_header_fails(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            sdk, _, compiler = sdk_at(root/'Sdk', host='Linux')
            (compiler.parent.parent/'sysroot'/'usr'/'include'/'jni.h').unlink()
            with self.assertRaisesRegex(RuntimeError, 'incomplete'):
                tc.find_android_toolchain({'ANDROID_HOME':str(sdk)}, host='Linux', home=root)

    def test_missing_sdk_says_packages(self):
        with tempfile.TemporaryDirectory() as d:
            with self.assertRaisesRegex(RuntimeError, 'Android SDK Platform 36 / Platform-Tools'):
                tc.find_android_toolchain({}, host='Windows', home=d)

    def test_flutter_command_requires_real_output_path(self):
        with tempfile.TemporaryDirectory() as d:
            app = Path(d)
            ctx = SimpleNamespace(app=app, flutter='flutter', run=lambda *a,**k: None)
            with self.assertRaisesRegex(RuntimeError, 'did not create'):
                adapter.build(ctx)
            put(app/'build/app/outputs/flutter-apk/app-release.apk')
            with self.assertRaisesRegex(RuntimeError, 'Old Android APK'):
                adapter.build(ctx)

    def test_binary_apk_not_replaced_with_any_zip(self):
        with tempfile.TemporaryDirectory() as d:
            app = Path(d)
            apk = put(app/'build/app/outputs/flutter-apk/app-release.apk')
            with zipfile.ZipFile(apk, 'w') as z:
                z.writestr('AndroidManifest.xml', '<manifest/>')
                z.writestr('classes.dex', 'not binary')
            with self.assertRaisesRegex(RuntimeError, 'invalid binary'):
                adapter.verify(SimpleNamespace(app=app,work=app))

    def test_emitted_apk_still_requires_real_native_libraries(self):
        with tempfile.TemporaryDirectory() as d:
            app = Path(d)
            commands = []
            def flutter(*args,cwd):
                commands.append(args)
                apk = put(cwd/'build/app/outputs/flutter-apk/app-release.apk')
                with zipfile.ZipFile(apk, 'w') as z:
                    z.writestr('AndroidManifest.xml', b'\x03\x00\x08\x00fixture')
                    z.writestr('classes.dex',b'dex\n039\x00fixture')
            ctx = SimpleNamespace(app=app, work=app, flutter='flutter', run=flutter)
            adapter.build(ctx)
            self.assertEqual(commands[0][:4], ('flutter','build','apk','--release'))
            with self.assertRaisesRegex(RuntimeError, 'Missing native library'):
                adapter.verify(ctx)
