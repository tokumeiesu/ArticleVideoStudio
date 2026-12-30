"""Compile the staged iOS tracker Swift module and emit Runner link inputs."""
import json, shutil, subprocess, sys, tempfile
from pathlib import Path
import sdk_probe, native_plugin, engine

def build(root):
    work=root/'ios'; deps=json.loads((work/'mediapipe/dependencies.json').read_text()); out=work/'mediapipe-swift'; out.mkdir(exist_ok=True)
    receipt=out/'link.json'; receipt.unlink(missing_ok=True)
    if deps['status']=='DISABLED': receipt.write_text(json.dumps({'status':'DISABLED'})); return
    if deps['status']!='DEPENDENCIES_STAGED': raise ValueError('MediaPipe dependencies not staged')
    sources=sorted((work/'avs_niji_ios705/ios/Classes').glob('*.swift'))
    if not sources: raise ValueError('Missing tracker Swift sources')
    flags=[]; resources=[]
    for folder in deps['framework_search_paths']: flags+=['-F',str(root/folder)]
    for pod in deps['pods'].values():
        for item in pod['frameworks']:
            fw=root/item['path']; binary=fw/fw.stem
            if engine.sha(binary)!=item['binary_sha256']: raise ValueError('MediaPipe binary mismatch')
            resources.extend(str(p.relative_to(root)) for p in fw.rglob('*.bundle') if p.is_dir())
    with tempfile.TemporaryDirectory() as tmp:
        tmp=Path(tmp); probe=sdk_probe.probe(tmp); sdk=probe['targets']['ios']
        if sdk['status']!='PASS': raise RuntimeError('iOS SDK probe failed')
        native_plugin.prepare_headers(root,'ios',tmp)
        swift=shutil.which('swiftc')
        if not swift: raise RuntimeError('swiftc unavailable')
        # The pinned MPPDelegate NS_ENUM is CPU=0, GPU=1. Swift on Linux
        # imports the acronym cases differently from Apple's Swift frontend.
        for i,src in enumerate(sources):
            if src.name=='AvsNijiTracker705.swift':
                staged=tmp/src.name
                staged.write_text(src.read_text().replace('delegate = gpu ? .gpu : .cpu','delegate = Delegate(rawValue: gpu ? 1 : 0)!'))
                sources[i]=staged
        lib=out/'libavs_niji_ios705.a'; module=out/'avs_niji_ios705.swiftmodule'; header=out/'avs_niji_ios705-Swift.h'
        for p in (lib,module,header): p.unlink(missing_ok=True)
        subprocess.run([swift,*sdk_probe.swift_resources(sdk['sdk']['path']),'-target','arm64-apple-ios16.0','-sdk',sdk['sdk']['path'],'-swift-version','5','-parse-as-library','-whole-module-optimization','-emit-object','-emit-module','-emit-module-path',str(module),'-emit-objc-header','-emit-objc-header-path',str(header),'-module-name','avs_niji_ios705','-F',str(tmp),*flags,*map(str,sources),'-o',str(tmp/'tracker.o')],check=True)
        subprocess.run(['llvm-ar','rcs',lib,tmp/'tracker.o'],check=True)
        for p in (lib,module,header):
            if not p.is_file() or not p.stat().st_size: raise ValueError('Missing Swift output: '+str(p))
        receipt.write_text(json.dumps({'status':'SWIFT_COMPILED','library':str(lib.relative_to(root)),'sha256':engine.sha(lib),'module':str(module.relative_to(root)),'header':str(header.relative_to(root)),'framework_search_paths':deps['framework_search_paths'],'link_args':deps['link_args']+['-ObjC','-framework','AVFoundation','-framework','CoreVideo','-framework','CoreMedia','-framework','UIKit','-framework','CryptoKit'],'resource_bundles':resources,'appLinked':False},indent=2))
if __name__=='__main__': build(Path(sys.argv[1]).resolve())
