"""Link the verified native archives and a Swift ABI bridge into an Apple dylib.
This is a native link gate, not a complete Flutter Runner executable.
"""
import json, re, shutil, subprocess, sys, tempfile, zipfile
from pathlib import Path
import engine, sdk_probe, rust_archive

def run(*args):
    subprocess.run(list(map(str,args)),check=True)

def checked(root,entry):
    p=(root/entry['path']).resolve()
    if not p.is_relative_to(root) or engine.sha(p)!=entry['sha256']:
        raise ValueError('Archive receipt mismatch: '+str(p))
    return p

def build(root,target):
    work=root/target; out=work/'native-link'; out.mkdir(exist_ok=True)
    receipt=out/'link.json'; receipt.unlink(missing_ok=True)
    rust=json.loads((root/'rust-cross.json').read_text())
    native=json.loads((root/'native-plugin.json').read_text())['targets'][target]
    sdk=json.loads((root/'sdk-probe.json').read_text()); selected=sdk['targets'][target]
    if native['status']!='PASS' or selected['status']!='PASS': raise ValueError('Native prerequisites failed')
    sdk_probe.setup_path(); swift=shutil.which('swiftc'); linker=sdk['ld64_lld']['path']
    if not swift: raise ValueError('swiftc missing')
    sdkpath=selected['sdk']['path']; sdkversion=selected['sdk']['version']
    plugin=work/'avs_native'; spec=(plugin/target/'avs_native.podspec').read_text()
    required=sorted(set(re.findall(r'-Wl,-u,(_\w+)',spec)))
    frameworks=[]
    for weak in (False,True):
        match=re.search(r's\.'+('weak_frameworks' if weak else 'frameworks')+r'\s*=([^\n]+)',spec)
        if match:
            for name in re.findall(r"'([^']+)'",match[1]): frameworks += ['-weak_framework' if weak else '-framework',name]
    if not required or not frameworks: raise ValueError('Missing podspec link contract')
    arches=['arm64'] if target=='ios' else ['arm64','x86_64']; results={}
    with tempfile.TemporaryDirectory() as tmp:
        tmp=Path(tmp); name=engine.SOURCES[target][-1]; meta=json.loads((work/'engine/engine.json').read_text()); archive=work/'engine'/meta['package']
        if meta['revision']!=engine.REV or engine.sha(archive)!=meta['sha256']: raise ValueError('Engine receipt mismatch')
        fw=tmp/(name+'.framework'); fw.mkdir()
        prefix=name+'.framework/'+('Versions/A/' if target=='macos' else '')
        with zipfile.ZipFile(archive) as z: (fw/name).write_bytes(z.read(prefix+name))
        engine.verify_macho((fw/name).read_bytes(),target,arches)
        bridge=tmp/'AVSNativeBridge.swift'
        bridge.write_text('@_silgen_name("avs_next_abi_version") private func nativeABI() -> UInt32\n@_cdecl("avs_swift_native_abi_version") public func avsSwiftNativeABI() -> UInt32 { nativeABI() }\n')
        for arch in arches:
            triple=('aarch64' if arch=='arm64' else 'x86_64')+'-apple-'+('ios' if target=='ios' else 'darwin')
            minimum='16.0' if target=='ios' else '12.0'; swift_target=arch+'-apple-'+target+minimum
            r=checked(root,rust['targets'][triple]); rust_archive.verify_archive(r,triple)
            n=checked(root,native['libraries'][arch]); obj=tmp/(arch+'.o')
            run(swift,*sdk_probe.swift_resources(sdkpath),'-target',swift_target,'-sdk',sdkpath,'-parse-as-library','-O','-emit-object',bridge,'-o',obj)
            folder=out/arch; folder.mkdir(exist_ok=True); binary=folder/'libAVSNativeLinked.dylib'; binary.unlink(missing_ok=True)
            flags=[linker,'-dylib','-arch',arch,'-platform_version',target,minimum,sdkversion,'-syslibroot',sdkpath,'-install_name','@rpath/libAVSNativeLinked.dylib','-F',tmp,'-framework',name,'-force_load',r,'-force_load',n,obj,'-lSystem','-lc++','-lobjc',*frameworks]
            if target=='macos':
                compat=Path(sdk_probe.swift_resources(sdkpath)[1])/'macosx/libswiftCompatibility56.a'
                flags.extend([compat,'-L',Path(sdkpath)/'usr/lib/swift','-lswiftCore'])
            for symbol in required: flags += ['-u',symbol]
            run(*flags,'-o',binary)
            engine.verify_macho(binary.read_bytes(),target,[arch])
            symbols=subprocess.check_output(['llvm-nm','--defined-only','--extern-only',str(binary)],text=True)
            actual={line.split()[-1] for line in symbols.splitlines() if line.split()}
            missing=(set(required)|{'_avs_swift_native_abi_version'})-actual
            if missing: raise ValueError('Missing linked exports: '+str(sorted(missing)))
            results[arch]={'path':binary.relative_to(root).as_posix(),'sha256':engine.sha(binary),'exports':len(required)+1}
    receipt.write_text(json.dumps({'status':'NATIVE_LINKED','target':target,'architectures':results,'appLinked':False,'signed':False},indent=2))

if __name__=='__main__': build(Path(sys.argv[1]).resolve(),sys.argv[2])
