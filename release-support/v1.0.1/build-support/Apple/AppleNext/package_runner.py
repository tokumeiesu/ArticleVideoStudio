"""Package a linked WSL Runner locally. Never sign or upload it."""
import hashlib,json,os,plistlib,shutil,sys,tempfile,zipfile,struct
from pathlib import Path
from app_bundle_stage import checked_tree,digest
from runner_link import verify_executable
from apple_assets import read_json

def resources(work,app,target):
    dest=app if target=='ios' else app/'Contents/Resources'
    dest.mkdir(exist_ok=True)
    for record in (work/'plugin-resources').glob('*/resource-receipt.json'):
        obj=read_json(record)
        if obj['target']!=target:raise ValueError('Wrong plugin resource platform')
        for rel,h in obj['files'].items():
            src=record.parent/rel
            if not src.resolve().is_relative_to(record.parent.resolve()) or '..' in Path(rel).parts or Path(rel).is_absolute() or digest(src)!=h:
                raise ValueError('Resource mismatch: '+rel)
            out=dest/rel
            out.parent.mkdir(parents=True,exist_ok=True)
            if out.exists():raise ValueError('Resource collision: '+rel)
            shutil.copyfile(src,out)
    if target!='ios':return
    iconset=work/'app/ios/Runner/Assets.xcassets/AppIcon.appiconset'
    plist=app/'Info.plist'
    info=plistlib.loads(plist.read_bytes())
    for idiom,key in [('iphone','CFBundleIcons'),('ipad','CFBundleIcons~ipad')]:
        names=[]
        for entry in read_json(iconset/'Contents.json')['images']:
            if entry['idiom']!=idiom or not entry.get('filename'):continue
            name=entry['filename']
            if Path(name).name!=name or not name.endswith('.png'):raise ValueError('Invalid icon path')
            data=(iconset/name).read_bytes()
            px=int(float(entry['size'].split('x')[0])*int(entry['scale'][0]))
            if data[:8]!=bytes.fromhex('89504e470d0a1a0a') or struct.unpack('>II',data[16:24])!=(px,px):
                raise ValueError('Invalid iOS icon '+name)
            (app/name).write_bytes(data)
            names.append(name)
        if not names:raise ValueError('Missing icons: '+idiom)
        info[key]={'CFBundlePrimaryIcon':{'CFBundleIconFiles':names}}
    plist.write_bytes(plistlib.dumps(info))

def development_ipa(app,out,pack):
    # This launch path uses UIWindowScene and individual PNGs, without actool/ibtool.
    files=pack.apple_bundle(app,'ios')
    info=plistlib.loads((app/'Info.plist').read_bytes())
    verify_executable(app/'Runner','ios','arm64')
    if info['CFBundleSupportedPlatforms']!=['iPhoneOS'] or 'UILaunchScreen' not in info or 'UIMainStoryboardFile' in info:
        raise ValueError('Missing programmatic device launch metadata')
    roles=info.get('UIApplicationSceneManifest',{}).get('UISceneConfigurations',{})
    scenes=roles.get('UIWindowSceneSessionRoleApplication',[])
    if not any(s.get('UISceneDelegateClassName')=='Runner.SceneDelegate' and 'UISceneStoryboardFile' not in s for s in scenes):
        raise ValueError('Missing iOS scene delegate')
    if (app/'embedded.mobileprovision').exists() or (app/'_CodeSignature').exists():
        raise ValueError('Expected unsigned cross build')
    entries={'Payload/AVS.app/'+p.relative_to(app).as_posix():p for p in files}
    with zipfile.ZipFile(out,'x',zipfile.ZIP_DEFLATED,compresslevel=5) as z:
        for name,p in entries.items():z.write(p,name)
    with zipfile.ZipFile(out) as z:
        if set(z.namelist())!=set(entries):raise ValueError('IPA inventory mismatch')
        for name,p in entries.items():
            with z.open(name) as f:
                if hashlib.file_digest(f,'sha256').hexdigest()!=digest(p):raise ValueError('IPA payload mismatch')
        if not z.getinfo('Payload/AVS.app/Runner').external_attr>>16 & 0o111:
            raise ValueError('Executable bit missing')

def build(root,target):
    if target not in ('macos','ios'):raise ValueError(target)
    sys.path.insert(0,str(root/'Source/Tools'))
    import distribution_package as pack
    release=read_json(root/'Source/NEXT-RELEASE.json')
    work=root/target
    runner=read_json(work/'runner-link/runner.json')
    base=work/'bundle-components'
    bundle=read_json(base/'bundle.json')
    if runner['target']!=target or runner['status']!='RUNNER_EXECUTABLE_LINKED' or not runner['runnerLinked'] or not bundle['runnerStaged'] or bundle['target']!=target or runner['bundleReceipt']!=(base/'bundle.json').relative_to(root).as_posix():
        raise ValueError('Incomplete Runner')
    partial=base/'AVS.app.partial'
    checked_tree(partial,bundle['files'])
    links={p.relative_to(partial).as_posix():os.readlink(p) for p in partial.rglob('*') if p.is_symlink()}
    if links!=bundle['symlinks']:raise ValueError('Engine links changed')
    for rel in links:
        if target!='macos' or not (partial/rel).resolve(strict=True).is_relative_to((partial/'Contents/Frameworks/FlutterMacOS.framework').resolve()):
            raise ValueError('Unexpected bundle link')
    dest=work/'Distribution'
    dest.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='avs-package-') as tmp:
        tmp=Path(tmp);app=tmp/'AVS.app'
        # HFS+ addall cannot preserve symlinks. Materialize verified engine aliases.
        shutil.copytree(partial,app,symlinks=False)
        resources(work,app,target)
        for p in app.rglob('*'):
            if p.is_file():
                with p.open('rb') as f:magic=f.read(4)
                p.chmod(0o755 if magic in pack.MACH_HEADERS else 0o644)
        if target=='ios':
            file=tmp/('AVS-Next-'+release['version']+'-RESIGN-REQUIRED.ipa')
            development_ipa(app,file,pack)
            result=dict(format='IPA',status='GENERATED_RESIGN_REQUIRED',signature='unsigned-resign-required')
        else:
            sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'AppleKit'))
            import local_setup
            tools=local_setup.ensure(Path.home()/'.cache/avs-next-apple')
            os.environ.update(AVS_HFSPLUS_HDUTIL=str(tools/'hdutil'),AVS_DMG_TOOL=str(tools/'dmg'))
            result=pack.create('macos',app,tmp/'Distribution',release['version'])
            if result['status']!='GENERATED_LOCAL_CANDIDATE':raise RuntimeError(result.get('reason'))
            file=tmp/'Distribution'/result['path']
        name=file.name
        result.update(path=name,sha256=digest(file),bytes=file.stat().st_size,runtimeVerified=False,storeReady=False,uploaded=False,
                      sourceManifestSHA256=digest(root/'Source/NEXT-MANIFEST.json'))
        with tempfile.TemporaryDirectory(dir=dest) as stage:
            copy=Path(stage)/name
            shutil.copyfile(file,copy)
            if digest(copy)!=result['sha256']:raise ValueError('Package copy mismatch')
            copy.replace(dest/name)
            receipt=Path(stage)/'distribution.json'
            receipt.write_text(json.dumps(result,indent=2))
            receipt.replace(dest/receipt.name)
        print('[PASS]',target,result,flush=True)

if __name__=='__main__':build(Path(sys.argv[1]).resolve(),sys.argv[2])
