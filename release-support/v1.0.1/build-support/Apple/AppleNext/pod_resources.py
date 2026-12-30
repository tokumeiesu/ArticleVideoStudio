"""Stage literal CocoaPods resource declarations; reject dynamic expressions."""
import re, shutil, json, hashlib
from pathlib import Path

def collect(src,spec,dest,target):
    entries=[]
    for line in spec.splitlines():
        if not re.search(r'\.resources?\s*=',line): continue
        rhs=line.split('=',1)[1].strip()
        if not re.fullmatch(r"[\[\]\s,]*(?:['\"][^'\"]+['\"][\[\]\s,]*)+",rhs):
            raise ValueError('Unsupported resource expression: '+line)
        entries.extend(re.findall(r"['\"]([^'\"]+)['\"]",rhs))
    records={}
    declarations=re.findall(r'\.resource_bundles\b',spec)
    privacy=re.findall(r'''(?s)\.resource_bundles\s*=\s*\{\s*['"](\w+_privacy)['"]\s*=>\s*\[\s*['"]([A-Za-z0-9_./-]+/PrivacyInfo\.xcprivacy)['"]\s*\]\s*,?\s*\}''',spec)
    if len(privacy)!=len(declarations):raise ValueError('Unsupported named resources: '+str(src))
    for bundle,rel in privacy:
        import plistlib
        f=(src/rel).resolve(strict=True)
        if not f.is_relative_to(src.resolve()) or not isinstance(plistlib.loads(f.read_bytes()),dict):
            raise ValueError('Invalid privacy manifest')
        folder=dest/(bundle+'.bundle')
        if target=='macos':folder=folder/'Contents'/'Resources'
        folder.mkdir(parents=True,exist_ok=True)
        out=folder/f.name
        shutil.copyfile(f,out)
        info=folder.parent/'Info.plist' if target=='macos' else folder/'Info.plist'
        info.write_bytes(plistlib.dumps(dict(CFBundleIdentifier='org.articlevideo.next.'+bundle.replace('_','-'),CFBundlePackageType='BNDL',CFBundleVersion='1')))
        for file in (out,info):records[file.relative_to(dest).as_posix()]=hashlib.sha256(file.read_bytes()).hexdigest()
    for pattern in entries:
        if Path(pattern).is_absolute() or '..' in Path(pattern).parts: raise ValueError('Unsafe resource path')
        matches=list(src.glob(pattern))
        if not matches: raise ValueError('Missing resource: '+pattern)
        for item in matches:
            for f in ([item] if item.is_file() else sorted(item.rglob('*'))):
                if not f.is_file(): continue
                if not f.resolve().is_relative_to(src.resolve()): raise ValueError('Resource escapes package')
                if f.suffix in {'.storyboard','.xib','.xcassets'} or any(x.endswith('.xcassets') for x in f.parts): raise ValueError('Resource needs Apple compiler: '+str(f))
                rel=f.relative_to(src); out=dest/rel; out.parent.mkdir(parents=True,exist_ok=True); shutil.copy2(f,out)
                records[rel.as_posix()]=hashlib.sha256(out.read_bytes()).hexdigest()
    dest.mkdir(parents=True,exist_ok=True)
    (dest/'resource-receipt.json').write_text(json.dumps({'target':target,'files':records},indent=2))
