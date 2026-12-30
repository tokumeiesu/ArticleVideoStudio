"""Install the exact stable Dart SDK used to produce the Flutter kernel."""
import hashlib, json, platform, re, shutil, subprocess, tempfile, urllib.request, zipfile
from pathlib import Path

def ensure(root, target):
    version=json.loads((root/target/'flutter_kernel/kernel.json').read_text())['dartSdkVersion'].split()[0]
    if not re.fullmatch(r'[0-9]+\.[0-9]+\.[0-9]+',version):
        raise ValueError('Unsupported Dart release version: '+version)
    arch={'x86_64':'x64','aarch64':'arm64'}.get(platform.machine())
    if not arch: raise ValueError('Unsupported Linux host architecture')
    cache=Path.home()/'.cache/avs/dart'/version/arch
    dart=cache/'dart-sdk/bin/dart'
    def verify(path):
        result=subprocess.check_output([str(path),'--version'],stderr=subprocess.STDOUT,text=True)
        if not re.search(r'Dart SDK version: '+re.escape(version)+r'\s',result):
            raise ValueError('Dart SDK version mismatch: '+result)
    if dart.is_file():
        verify(dart); return dart
    cache.parent.mkdir(parents=True,exist_ok=True)
    url=f'https://storage.googleapis.com/dart-archive/channels/stable/release/{version}/sdk/dartsdk-linux-{arch}-release.zip'
    with tempfile.TemporaryDirectory(dir=cache.parent) as tmp:
        tmp=Path(tmp); archive=tmp/'sdk.zip'
        with urllib.request.urlopen(url+'.sha256sum',timeout=60) as response:
            expected=response.read(4096).decode().split()[0].lower()
        if not re.fullmatch(r'[0-9a-f]{64}',expected): raise ValueError('Invalid SDK checksum')
        with urllib.request.urlopen(url,timeout=120) as response, archive.open('wb') as out:
            shutil.copyfileobj(response,out)
        with archive.open('rb') as stream:
            if hashlib.file_digest(stream,'sha256').hexdigest()!=expected: raise ValueError('Dart SDK checksum mismatch')
        stage=tmp/'stage'; stage.mkdir()
        with zipfile.ZipFile(archive) as z:
            for item in z.infolist():
                dest=(stage/item.filename).resolve()
                if not dest.is_relative_to(stage) or (item.external_attr>>16)&0o170000==0o120000: raise ValueError('Unsafe SDK archive entry')
                z.extract(item,stage)
                if not item.is_dir(): dest.chmod((item.external_attr>>16)&0o777 or 0o644)
        verify(stage/'dart-sdk/bin/dart')
        if cache.exists(): raise ValueError('Incomplete or concurrent Dart SDK cache: '+str(cache))
        stage.rename(cache)
    return dart
