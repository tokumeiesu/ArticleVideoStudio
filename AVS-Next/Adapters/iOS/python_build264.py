"""Build-time only iOS CPython assembly using Avalonia's device XCFramework layout.
No executable downloads or wheel imports on the device. Final app requires signing.
"""
import json,plistlib,re,shutil,zipfile
from pathlib import Path
import ios_python_bundle as legacy
import ios_ditto as ditto
import ios_native496
import torch_acquire503
MINOR='3.15'
VENDOR_SHA='1fa7d13c59c6bc7ee8b22ade97c7e6de1bec706acb409b656f34ea8746a1c204'
MANIFEST='avs-python-resources.json'

def add_shared(stage,assets):
    std=stage/'python/lib'/('python'+MINOR)
    for name in ('avs_dependencies_e11c.py','avs_graph_e11c4c.py','avs_japanese_frontend343.py'):
        legacy.copy_checked(assets/name,std/name,assets)
    vendor=assets/'Packaging-E11c-25.0.zip'
    if legacy.digest(vendor)!=VENDOR_SHA:raise ValueError('Vendored packaging SHA256 mismatch')
    with zipfile.ZipFile(vendor) as z:
        for f in z.infolist():
            name=f.filename
            if not (re.fullmatch(r'_avs_packaging_e11c/[a-zA-Z0-9_]+\.py',name) or re.fullmatch(r'licenses/packaging-25\.0/LICENSE(?:\.APACHE|\.BSD)?',name)):raise ValueError('Unexpected vendor entry')
            target=(stage/'python' if name.startswith('licenses/') else std)/name
            target.parent.mkdir(parents=True,exist_ok=True)
            with target.open('xb') as out:out.write(z.read(f))
    # Resources are immutable after signing. Do not hash framework binaries here:
    # signing rewrites Mach-O signatures. The OS verifies their signatures.
    files={p.relative_to(stage/'python').as_posix():legacy.digest(p) for p in sorted((stage/'python').rglob('*')) if p.is_file()}
    (stage/'python'/MANIFEST).write_text(json.dumps({'version':legacy.VERSION,'files':files},sort_keys=True),encoding='utf8')

def verify_resources(app):
    home=app/'python';m=json.loads((home/MANIFEST).read_text());files=m['files']
    actual={p.relative_to(home).as_posix():legacy.digest(p) for p in home.rglob('*') if p.is_file() and p.name!=MANIFEST}
    if m['version']!=legacy.VERSION or actual!=files:raise ValueError('iOS Python resource manifest mismatch')
    for p in home.rglob('*.fwork'):
        target=app/p.read_text();name=target.name
        if not target.resolve().is_relative_to((app/'Frameworks').resolve()) or not target.is_file() or (target.parent/(name+'.origin')).read_text()!=p.relative_to(app).as_posix():raise ValueError('iOS Python extension marker mismatch')
    for name in ('Python','AvsPythonBridge'):
        if not (app/'Frameworks'/f'{name}.framework'/name).is_file():raise ValueError('iOS Python framework missing: '+name)
    return len(files)

def prepare(ctx):
    archive=legacy.acquire(ctx.source.parent/'RuntimeCache/iOSPython264');extract=ctx.work/'PythonArchive';stage=ctx.work/'PythonBundle'
    legacy.unpack(archive,extract);sl,fw,report=legacy.stage_python(extract,stage)
    headers=fw/'Headers'
    if not (headers/'Python.h').is_file():
        candidates=list((sl/'include').rglob('Python.h'))
        if len(candidates)!=1:raise ValueError('CPython headers missing')
        headers=candidates[0].parent
    bridge=ctx.work/'AvsPythonBridge'
    ctx.run('xcrun','--sdk','iphoneos','clang','-arch','arm64','-miphoneos-version-min=16.0','-dynamiclib','-fvisibility=hidden','-O2','-I',headers,'-F',sl,ctx.source/'Adapters/iOS/ApplePythonBridge264.c','-framework','Python','-Wl,-install_name,@rpath/AvsPythonBridge.framework/AvsPythonBridge','-Wl,-rpath,@loader_path/..','-o',bridge,cwd=ctx.work)
    legacy.framework(stage,'AvsPythonBridge',bridge)
    report['native_wheel_stage496']=ios_native496.prepare(ctx,stage)
    report['torch503']=torch_acquire503.prepare(ctx,stage)
    std=stage/'python/lib'/('python'+MINOR)
    legacy.copy_checked(ctx.source/'Adapters/iOS/ios_torch_load505.py',std/'_avs_ios_torch_load505.py',ctx.source/'Adapters/iOS')
    add_shared(stage,ctx.source/'Flutter/assets/embedded_python')
    report['native']=ditto.verify_bundle(stage);verify_resources(stage)
    for entry in report['native']['native_images'].values():
        for dep in entry['dependencies']:
            if not dep.startswith(('/usr/lib/','/System/Library/Frameworks/','@rpath/')):raise ValueError('Unexpected Python native dependency: '+dep)
            if dep.startswith('@rpath/') and not (stage/'Frameworks'/dep[7:]).is_file():raise ValueError('Unresolved Python dependency: '+dep)
    (ctx.work/'PythonBundle.json').write_text(json.dumps(report,indent=2))
    # CPython's supported minimum is iOS 16; raise build target rather than
    # silently allowing an incompatible device build.
    project=ctx.app/'ios/Runner.xcodeproj/project.pbxproj';text=project.read_text();text,count=re.subn(r'IPHONEOS_DEPLOYMENT_TARGET\s*=\s*(?:1[0-5](?:\.\d+)?)\s*;', 'IPHONEOS_DEPLOYMENT_TARGET = 16.0;',text);project.write_text(text)
    pod=ctx.app/'ios/Podfile'
    if pod.exists():
        text=pod.read_text();text,count=re.subn(r"(?m)^\s*#?\s*platform\s+:ios,\s*['\"][^'\"]+['\"]\s*$","platform :ios, '16.0'",text,count=1)
        if not count:text="platform :ios, '16.0'\n"+text
        pod.write_text(text)
    print('[PASS] iOS device Python stage (requires actual SDK link/signing/device verification)')

def attach(ctx,bundle):
    stage=ctx.work/'PythonBundle';legacy.attach(stage,bundle);verify_resources(bundle)
    # The final candidate remains unsigned, matching the existing Next iOS
    # contract. The user's signing pipeline must sign every nested framework.
    print('[PASS] iOS CPython resources/frameworks attached before signing')
