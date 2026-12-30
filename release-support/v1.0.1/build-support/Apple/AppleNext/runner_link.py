"""Compile canonical Flutter Runner and registrant; reject unresolved plugins."""
import json, re, shutil, struct, subprocess, sys, tempfile, zipfile
from pathlib import Path
import engine, sdk_probe, native_plugin, native_link, flutter_plugins


def run(*args):
    subprocess.run(list(map(str,args)),check=True)


def verify_executable(path,target,arch):
    data=path.read_bytes()
    magic,cpu,_,kind,count,size,_,_=struct.unpack_from('<8I',data)
    if (magic,cpu,kind)!=(0xfeedfacf,{'arm64':0x100000c,'x86_64':0x1000007}[arch],2) or 32+size>len(data):
        raise ValueError('Not a target executable')
    pos=32; platforms=[]
    for _ in range(count):
        cmd,n=struct.unpack_from('<II',data,pos)
        if n<8 or pos+n>32+size: raise ValueError('Invalid load command')
        if cmd==50:
            if n<24: raise ValueError('Invalid build version')
            platforms.append(struct.unpack_from('<I',data,pos+8)[0])
        pos+=n
    if pos!=32+size or platforms!=[sdk_probe.TARGETS[target][1]]: raise ValueError('Wrong executable platform')


def registrant(app,target):
    p=app/target/('Runner/GeneratedPluginRegistrant.m' if target=='ios' else 'Flutter/GeneratedPluginRegistrant.swift')
    if not p.is_file(): raise ValueError('Flutter generated registrant missing: '+str(p))
    text=p.read_text()
    modules=set(re.findall(r'@import\s+(\w+)\s*;',text) if target=='ios' else re.findall(r'^import\s+(\w+)',text,re.M))
    modules.discard('Flutter'); modules.discard('FlutterMacOS'); modules.discard('Foundation')
    return p,modules


def build(root,target):
    work=root/target; app=work/'app'; out=work/'runner-link'; out.mkdir(exist_ok=True)
    receipt=out/'runner.json'; receipt.unlink(missing_ok=True)
    result={'status':'STOP','target':target,'appLinked':False,'signed':False,'architectures':{}}
    try:
        reg,modules=registrant(app,target)
        result['plugins']=sorted(modules)
        supported={'avs_native'}|({'avs_niji_ios705'} if target=='ios' else set())
        unknown=modules-supported
        result['pubPlugins']=sorted(unknown)
        sdk_probe.setup_path(); sdk=json.loads((root/'sdk-probe.json').read_text()); selected=sdk['targets'][target]
        if selected['status']!='PASS': raise ValueError('SDK not ready')
        swift=shutil.which('swiftc'); clang=sdk['clang']['path']; linker=sdk['ld64_lld']['path']
        if not swift: raise ValueError('swiftc unavailable')
        native=json.loads((root/'native-plugin.json').read_text())['targets'][target]
        rust=json.loads((root/'rust-cross.json').read_text())['targets']
        fwreceipt=json.loads((work/'app-framework/framework.json').read_text()); fw=work/'app-framework/App.framework'
        if fwreceipt['status']!='FRAMEWORK_STAGED' or any(engine.sha(fw/k)!=v for k,v in fwreceipt['files'].items()): raise ValueError('AOT framework mismatch')
        runner=app/target/'Runner'; sources=sorted(runner.glob('*.swift'))
        if not sources: raise ValueError('Missing canonical Swift Runner')
        spec=(work/'avs_native'/target/'avs_native.podspec').read_text(); required=sorted(set(re.findall(r'-Wl,-u,(_\w+)',spec)))
        minimum='16.0' if target=='ios' else '12.0'; sdkpath=selected['sdk']['path']
        with tempfile.TemporaryDirectory() as tmp:
            tmp=Path(tmp); native_plugin.prepare_headers(root,target,tmp)
            name=engine.SOURCES[target][-1]; meta=json.loads((work/'engine/engine.json').read_text()); archive=work/'engine'/meta['package']
            prefix=name+'.framework/'+('Versions/A/' if target=='macos' else '')
            with zipfile.ZipFile(archive) as z: (tmp/(name+'.framework')/name).write_bytes(z.read(prefix+name))
            headers=tmp/'include'; headers.mkdir(); mod=headers/'avs_native'; mod.mkdir()
            shutil.copy2(work/'avs_native'/target/'Classes/AvsPreview381Plugin.h',mod)
            (mod/'module.modulemap').write_text('module avs_native { header "AvsPreview381Plugin.h" export * }\n')
            extra=[]; search=[]
            if 'avs_niji_ios705' in modules:
                mp=json.loads((work/'mediapipe-swift/link.json').read_text()); lib=root/mp['library']
                if mp['status']!='SWIFT_COMPILED' or engine.sha(lib)!=mp['sha256']: raise ValueError('Tracker receipt mismatch')
                h=headers/'avs_niji_ios705'; h.mkdir(); shutil.copy2(root/mp['header'],h/'avs_niji_ios705-Swift.h')
                (h/'module.modulemap').write_text('module avs_niji_ios705 { header "avs_niji_ios705-Swift.h" export * }\n')
                from mediapipe import GRAPH_SHA
                graph=work/'mediapipe/MediaPipeTasksCommon/libMediaPipeTasksCommon_device_graph.a'
                if engine.sha(graph)!=GRAPH_SHA:raise ValueError('Missing or changed MediaPipe device graph')
                extra+=['-force_load',str(lib),'-force_load',str(graph),*mp['link_args']]
                for p in mp['framework_search_paths']: search+=['-F',str(root/p)]
            from native_asset_pre_aot import checked
            pre_aot = checked(root,target)
            for arch in (['arm64'] if target=='ios' else ['arm64','x86_64']):
                triple=arch+'-apple-'+target+minimum; folder=tmp/arch; folder.mkdir(); objects=[]
                flags=['-target',triple,'-sdk',sdkpath,'-F',str(tmp),'-I',str(headers),'-I',str(mod),*search]
                inc, swiftinc, pluginlinks=flutter_plugins.build(root,target,unknown,arch,tmp,sdkpath,swift,clang,tmp)
                flags+=inc+swiftinc
                import cross_window
                swift_sources=cross_window.stage(runner,target,folder)
                if target=='ios':
                    obj=folder/'registrant.o'; run(clang,'-target',triple,'-isysroot',sdkpath,'-F',tmp,'-I',headers,'-fobjc-arc','-fmodules','-I',mod,*(['-I',headers/'avs_niji_ios705'] if 'avs_niji_ios705' in modules else []),*search,*inc,'-c',reg,'-o',obj); objects.append(obj)
                    flags+=['-import-objc-header',str(runner/'Runner-Bridging-Header.h')]
                else: swift_sources.append(reg)
                obj=folder/'runner.o'; run(swift,*sdk_probe.swift_resources(sdkpath),*flags,'-module-name','Runner','-whole-module-optimization','-emit-object',*swift_sources,'-o',obj); objects.append(obj)
                rt=('aarch64' if arch=='arm64' else arch)+'-apple-'+('ios' if target=='ios' else 'darwin')
                r=native_link.checked(root,rust[rt]); n=native_link.checked(root,native['libraries'][arch]); binary=folder/'Runner'
                linkflags=[]
                for weak in (False,True):
                    m=re.search(r's\.'+('weak_frameworks' if weak else 'frameworks')+r'\s*=([^\n]+)',spec)
                    if m:
                        for f in re.findall(r"'([^']+)'",m[1]): linkflags+=['-weak_framework' if weak else '-framework',f]
                args=['-arch',arch,'-platform_version',target,minimum,selected['sdk']['version'],'-syslibroot',sdkpath,'-F',str(tmp),*search,'-framework',name,'-force_load',str(r),'-force_load',str(n),*map(str,objects),*extra,*pluginlinks,*linkflags,'-lSystem','-lc++','-lobjc','-rpath','@executable_path/'+('Frameworks' if target=='ios' else '../Frameworks'),'-export_dynamic']
                # The lifecycle plugin calls into the actual native hook framework.
                if 'flutter_soloud' in modules:
                    runtime=(root/pre_aot['runtime']).parent/'Frameworks'
                    matches=[]
                    for binary_file in runtime.glob('*.framework/*'):
                        if binary_file.name!=binary_file.parent.stem:continue
                        exports=subprocess.check_output(['llvm-nm','-gU',binary_file],text=True)
                        if 'requestEngineTeardownForEngine' in exports:matches.append(binary_file)
                    if len(matches)!=1:raise ValueError('Missing or ambiguous SoLoud lifecycle provider')
                    args+=[str(matches[0])]
                for sym in required: args+=['-u',sym]
                # Swift driver supplies target runtime libraries and autolink processing.
                driver=['-target',triple,'-sdk',sdkpath,'-use-ld='+linker,*map(str,objects)]
                # Pass raw ld flags individually, excluding objects already supplied to Swift.
                # Clang with the xtool linker omits LC_BUILD_VERSION arguments.
                for a in args[2:]:
                    if a not in set(map(str,objects)): driver+=['-Xlinker',a]
                run(swift,*sdk_probe.swift_resources(sdkpath),*driver,'-o',binary); verify_executable(binary,target,arch)
                symbols=subprocess.check_output(['llvm-nm','--defined-only','--extern-only',str(binary)],text=True)
                missing=set(required)-{line.split()[-1] for line in symbols.splitlines() if line.split()}
                if missing: raise ValueError('Missing Runner FFI exports: '+str(sorted(missing)))
                dest=out/arch; dest.mkdir(exist_ok=True); shutil.copy2(binary,dest/'Runner')
                result['architectures'][arch]={'path':str((dest/'Runner').relative_to(root)),'sha256':engine.sha(dest/'Runner')}
            if pre_aot['runtime']:
                runtime = root / pre_aot['runtime']
                from app_bundle_stage import stage as stage_bundle
                bundle = stage_bundle(root, target, runtime, result['architectures'])
                result.update(bundleReceipt=bundle.relative_to(root).as_posix(),
                              bundleStatus='BUNDLE_COMPONENTS_STAGED',
                              nativeManifestSHA256=pre_aot['officialManifestSHA256'])
                print('[PASS] Unsigned bundle components with NativeAssetsManifest.json:', bundle)
        result.update(status='RUNNER_EXECUTABLE_LINKED',runnerLinked=True)
    except Exception as e:
        result['error']=str(e); raise
    finally: receipt.write_text(json.dumps(result,indent=2))

if __name__=='__main__': build(Path(sys.argv[1]).resolve(),sys.argv[2])
