"""Find a real Android SDK/NDK without changing user profiles or installing SDKs."""
import os
import platform
import re
from pathlib import Path

ANDROID_PLATFORM = 36
NDK_REVISION = '28.2.13676358'
HOST_TAGS = {
    'Windows': ('windows-x86_64',),
    'Linux': ('linux-x86_64',),
    'Darwin': ('darwin-arm64', 'darwin-x86_64'),
}

def _first_directory(candidates):
    seen = set()
    for item in candidates:
        if not item:
            continue
        path = Path(item).expanduser()
        if path.is_absolute() and path.is_dir():
            path = path.resolve()
            if path not in seen:
                seen.add(path)
                yield path

def sdk_candidates(environ, host, home, supplied=()):
    yield from supplied
    yield environ.get('ANDROID_HOME')
    yield environ.get('ANDROID_SDK_ROOT')
    # A side-by-side NDK path may be the only existing setting.
    for key in ('ANDROID_NDK_HOME', 'ANDROID_NDK_ROOT'):
        if (value := environ.get(key)):
            n = Path(value).expanduser()
            if n.is_absolute() and n.parent.name == 'ndk':
                yield n.parent.parent
    if host == 'Windows':
        if (local := environ.get('LOCALAPPDATA')):
            yield Path(local) / 'Android' / 'Sdk'
        yield home / 'AppData' / 'Local' / 'Android' / 'Sdk'
    elif host == 'Darwin':
        yield home / 'Library' / 'Android' / 'sdk'
    elif host == 'Linux':
        yield home / 'Android' / 'Sdk'
    yield home / 'android-sdk'

def _ndk_revision(path):
    try:
        data = (path/'source.properties').read_text(encoding='utf-8-sig')
    except (OSError, UnicodeError):
        return None
    m = re.search(r'^\s*Pkg\.Revision\s*=\s*([\d.]+)\s*$', data, re.MULTILINE)
    return m[1] if m else None

def find_android_toolchain(environ=None, *, sdk_dirs=(), host=None, home=None):
    env = os.environ if environ is None else environ
    host = platform.system() if host is None else host
    home = Path.home() if home is None else Path(home)
    if host not in HOST_TAGS:
        raise RuntimeError(f'Unsupported Android SDK host: {host}')
    suffix = '.exe' if host == 'Windows' else ''
    complete_sdk = False
    for sdk in _first_directory(sdk_candidates(env, host, home, sdk_dirs)):
        if not (sdk/'platform-tools'/('adb'+suffix)).is_file():
            continue
        if not (sdk/'platforms'/f'android-{ANDROID_PLATFORM}'/'android.jar').is_file():
            continue
        complete_sdk = True
        # Match the pinned Flutter template. Never choose an arbitrary newest
        # local NDK that could differ from the one used by Gradle.
        ndk = sdk/'ndk'/NDK_REVISION
        if _ndk_revision(ndk) != NDK_REVISION:
            continue
        for tag in HOST_TAGS[host]:
            directory = ndk/'toolchains'/'llvm'/'prebuilt'/tag
            clang = directory/'bin'/('clang++'+suffix)
            if (clang.is_file() and
                    (directory/'sysroot'/'usr'/'include'/'jni.h').is_file()):
                return sdk, ndk.resolve(), clang
    requirements = f'Android SDK Platform {ANDROID_PLATFORM} / Platform-Tools / NDK (Side by side) {NDK_REVISION}'
    if complete_sdk:
        raise RuntimeError(f'Android NDK {NDK_REVISION} is missing, incomplete or for the wrong host. Install {requirements} in the same SDK.')
    raise RuntimeError(f'Android SDK for {host} was not found or is incomplete. Set ANDROID_HOME or install {requirements} with Android Studio SDK Manager.')

def configure_android_toolchain(environ=None, **kwargs):
    """Keep SDK/NDK/cargo-ndk/Flutter on the same validated SDK for this process."""
    env = os.environ if environ is None else environ
    sdk, ndk, clang = find_android_toolchain(env, **kwargs)
    env.update(ANDROID_HOME=str(sdk), ANDROID_SDK_ROOT=str(sdk),
               ANDROID_NDK_HOME=str(ndk), ANDROID_NDK_ROOT=str(ndk))
    return sdk, ndk, clang
