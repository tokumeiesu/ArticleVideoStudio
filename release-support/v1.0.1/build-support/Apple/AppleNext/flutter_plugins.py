"""Stage resolved pub packages on Windows; compile simple native plugins in WSL.
Unsupported pod constructs and native asset hooks remain explicit blockers.
"""
import json, os, re, shutil, subprocess, sys, tempfile
import pod_resources, sdk_probe
from pathlib import Path
from urllib.parse import urljoin, urlsplit
from urllib.request import url2pathname


def disk_path(path):
    """Keep Win32 path limits out of package staging, but not in Dart URIs."""
    path=Path(path).absolute()
    if os.name!='nt':return path
    value=str(path)
    prefix=chr(92)*2+'?'+chr(92)
    if value.startswith(prefix):return path
    if value.startswith(chr(92)*2):
        value=prefix+'UNC'+chr(92)+value[2:]
    else:value=prefix+value
    return Path(value)


def copy_package(src,dest, *, full_hook=False, library=None):
    if full_hook:
        # Reviewed native hooks use package-root sources as well as lib/.
        # Only developer artefacts and unrelated examples are excluded.
        excluded={'.git','.dart_tool','build','example','examples','benchmark','benchmarks'}
        def ignore(folder,names):
            return [n for n in names if n in {'.git','.dart_tool','__pycache__'} or
                    (Path(folder)==disk_path(src) and n in excluded)]
        shutil.copytree(disk_path(src),disk_path(dest),ignore=ignore)
    else:
        dest.mkdir(parents=True,exist_ok=True)
        if library is not None and disk_path(src/library).is_dir():
            shutil.copytree(disk_path(src/library),disk_path(dest/library),
                            ignore=shutil.ignore_patterns('.dart_tool','__pycache__'))


def stage(root,target):
    if target not in ('ios','macos'):raise ValueError('Invalid Apple plugin target')
    work=root/target
    app=work/'app'; config=app/'.dart_tool/package_config.json'
    packages=json.loads(config.read_text(encoding='utf8'))['packages']
    from apple_assets import linked, read_json
    kernel=read_json(work/'flutter_kernel/kernel.json')
    if kernel.get('target')!=target or kernel.get('nativeAssetsMode') not in ('sdk','wsl'):
        raise ValueError('Missing matched release kernel for Apple plugin staging')
    declared=kernel['pendingNativeCodeHooks']
    if not isinstance(declared,list) or len(set(declared))!=len(declared):
        raise ValueError('Invalid Apple hook declaration')
    found=set()
    resolved=[]
    seen=set()
    for package in packages:
        name=package['name']
        if not re.fullmatch(r'[a-zA-Z0-9_]+',name) or name.casefold() in seen:raise ValueError('Invalid or duplicate package: '+name)
        seen.add(name.casefold())
        uri=urlsplit(urljoin(config.as_uri(),package['rootUri']))
        if uri.scheme!='file' or uri.netloc not in ('','localhost'):raise ValueError('Non-local package: '+name)
        src=Path(url2pathname(uri.path)).absolute()
        if (disk_path(src)/'hook/build.dart').is_file():
            found.add(name)
        lib=package.get('packageUri','lib/')
        # Pub emits a package-relative URI (normally lib/); it cannot reach a
        # different package or trigger a full dependency tree copy.
        if not isinstance(lib,str) or not re.fullmatch(r'[A-Za-z0-9_./-]+/',lib) or '\\' in lib:
            raise ValueError('Invalid package library path: '+name)
        lib=lib.rstrip('/')
        if any(c in ('','.','..') for c in lib.split('/')):
            raise ValueError('Invalid package library path: '+name)
        resolved.append((package, name, src, lib))
    if found!=set(declared):
        raise ValueError('Flutter kernel and staged Apple build hooks differ')
    copy_hook_packages=bool(found) and kernel['nativeAssetsMode']=='wsl'
    dest=work/'pub-native'
    if linked(dest):raise ValueError('Linked Apple plugin stage')
    with tempfile.TemporaryDirectory(dir=disk_path(work),prefix='.pn-') as p:
        temp=Path(p); stage=temp/'new'; stage.mkdir()
        hook_config=[]
        for package,name,src,library in resolved:
            platform=src/target
            if not platform.is_dir() and (src/'darwin'/(name+'.podspec')).is_file():
                platform=src/'darwin'
            if copy_hook_packages:
                copy_package(src,stage/'hook-packages'/name,full_hook=name in found,library=library)
                hook_config.append(dict(package,rootUri=name+'/'))
            if disk_path(platform).is_dir():
                shutil.copytree(disk_path(platform),disk_path(stage/name),
                                ignore=shutil.ignore_patterns('.git','.dart_tool','__pycache__'))
            if name in found:
                (stage/(name+'.native-hook')).write_text('Native asset hook requires target-specific build',encoding='utf8')
        if copy_hook_packages:
            (stage/'hook-packages/package_config.json').write_text(
                json.dumps({'configVersion':2,'packages':hook_config},indent=2),encoding='utf8')
        saved=temp/'previous'
        if dest.exists():disk_path(dest).rename(disk_path(saved))
        try:disk_path(stage).rename(disk_path(dest))
        except OSError:
            if saved.exists():disk_path(saved).rename(disk_path(dest))
            raise
    print(f'[PASS] {target}: {len(found)} Apple hooks; dependency staging: '+
          ('library imports + hook sources' if copy_hook_packages else 'no WSL hook package copy'),flush=True)


def run(*args): subprocess.run(list(map(str,args)),check=True)


def build(root,target,modules,arch,tmp,sdk,swift,clang,framework):
    staged=root/target/'pub-native'; triple=arch+'-apple-'+target+('16.0' if target=='ios' else '12.0')
    out=tmp/('pub-'+arch); out.mkdir(); includes=[]; links=[]; swiftflags=[]
    for name in sorted(modules):
        src=staged/name; specs=list(src.glob('*.podspec'))
        if len(specs)!=1: raise ValueError('Missing or ambiguous podspec: '+name)
        spec=specs[0].read_text();
        pod_resources.collect(src,spec,root/target/'plugin-resources'/name,target)
        if re.search(r'\.(vendored_frameworks|vendored_libraries|script_phase[s]?|prepare_command|subspec)\b',spec):
            raise ValueError('Complex pod requires explicit integration: '+name)
        deps=re.findall(r"\.dependency\s+['\"]([^'\"]+)",spec)
        if set(deps)-{'Flutter','FlutterMacOS'}: raise ValueError('Unresolved pod dependencies: '+name+': '+str(deps))
        spec=re.sub(r'(?s)(\.source_files\s*=\s*)\[([^]]*)\]',lambda m:m[1].strip()+' '+m[2].replace('\n',' '),spec)
        patterns=[]
        for line in spec.splitlines():
            if re.search(r'\.source_files\s*=',line): patterns+=re.findall(r"['\"]([^'\"]+)['\"]",line)
        sources=set()
        for pattern in patterns:
            match=re.search(r'\{([^}]+)\}',pattern)
            variants=[pattern] if not match else [pattern[:match.start()]+x+pattern[match.end():] for x in match[1].split(',')]
            for v in variants: sources.update(p for p in src.glob(v) if p.is_file())
        if not sources: raise ValueError('No pod source files: '+name)
        if any(p.suffix not in {'.h','.m','.mm','.c','.cc','.cpp','.swift','.hpp'} for p in sources): raise ValueError('Unsupported source type: '+name)
        folder=out/name; folder.mkdir(); headers=folder/'include'; headers.mkdir()
        hs=sorted(p for p in sources if p.suffix=='.h')
        for h in hs:
            if (headers/h.name).exists(): raise ValueError('Duplicate header: '+h.name)
            shutil.copy2(h,headers/h.name)
        flags=['-target',triple,'-isysroot',sdk,'-F',str(framework),'-I',str(headers)]
        if name=='flutter_soloud':
            flags+=['-I',str(staged/'hook-packages/flutter_soloud/src')]
        objects=[]; ss=sorted(p for p in sources if p.suffix=='.swift')
        for i,p in enumerate(sorted(sources)):
            if p.suffix not in {'.m','.mm','.c','.cc','.cpp'}: continue
            obj=folder/(str(i)+'.o'); run(clang,*flags,'-I',p.parent,*(['-fobjc-arc','-fmodules'] if p.suffix in {'.m','.mm'} else []),'-c',p,'-o',obj); objects.append(obj)
        if ss:
            obj=folder/'swift.o'; h=headers/(name+'-Swift.h')
            run(swift,*sdk_probe.swift_resources(sdk),'-target',triple,'-sdk',sdk,'-F',framework,'-module-name',name,'-whole-module-optimization','-emit-object','-emit-module','-emit-module-path',folder/(name+'.swiftmodule'),'-emit-objc-header-path',h,*ss,'-o',obj)
            objects.append(obj); swiftflags+=['-I',str(folder)]
        if not objects: raise ValueError('No compiled objects: '+name)
        (headers/'module.modulemap').write_text('module '+name+' { umbrella "." export * }\n')
        lib=folder/('lib'+name+'.a'); run('llvm-ar','--format=darwin','rcsD',lib,*objects)
        includes+=['-I',str(headers)]; links+=['-force_load',str(lib)]
        for line in spec.splitlines():
            match=re.search(r'\.(weak_frameworks|frameworks|libraries)\s*=',line)
            if match:
                for value in re.findall(r"['\"]([^'\"]+)['\"]",line):
                    links+=(['-l'+value] if match[1]=='libraries' else ['-weak_framework' if match[1]=='weak_frameworks' else '-framework',value])
    return includes,swiftflags,links

if __name__=='__main__': stage(Path(sys.argv[1]).resolve(),sys.argv[2])
