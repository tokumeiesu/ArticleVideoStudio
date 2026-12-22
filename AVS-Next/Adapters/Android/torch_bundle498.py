"""Opt-in build-time Android Python wheelhouse integration; never builds or executes PyTorch.
A trusted builder provides exact Android CPython wheels (not an AAR or ExecuTorch).
The APK's normal resource verification covers the isolated site. No runtime-ready claim.
"""
import argparse, hashlib, json, os, re, sys, tempfile, zipfile
from pathlib import Path
from contextlib import contextmanager

TARGET=dict(os='android',arch='arm64_v8a',api=26,python=[3,14],abi='cp314',python_full_version='3.14.10',policy='apk-build')
PREFIX='lib/python3.14/avs_torch498/'
LOCK_ENV='AVS_NEXT_ANDROID_TORCH_LOCK498'
VENDOR_SHA='1fa7d13c59c6bc7ee8b22ade97c7e6de1bec706acb409b656f34ea8746a1c204'


def digest(p):
    with p.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()


def stable(obj):return hashlib.sha256(json.dumps(obj,sort_keys=True,separators=(',',':'),ensure_ascii=True).encode()).hexdigest()


@contextmanager
def helpers(assets):
    vendor=assets/'Packaging-E11c-25.0.zip'
    if digest(vendor)!=VENDOR_SHA:raise ValueError('packaging vendor mismatch')
    paths=[str(assets),str(vendor)];old=list(sys.path);prev=sys.dont_write_bytecode
    sys.path[:0]=paths;sys.dont_write_bytecode=True
    try:
        import comfy_native495 as c
        yield c
    finally:sys.path[:]=old;sys.dont_write_bytecode=prev


def descriptor(path,c):
    if path.is_symlink() or not path.is_file() or not re.fullmatch(r'[A-Za-z0-9_.+!-]{1,200}\.whl',path.name):raise ValueError('invalid local wheel path')
    name,ver,_,tags=c.parse_wheel_filename(path.name)
    native=any(c.compatible494(t,TARGET) for t in tags)
    pure=any(t.abi=='none' and t.platform=='any' and t.interpreter in ('py3','py314') for t in tags)
    if not native and not pure:raise ValueError('wheel is not Android CPython 3.14 ARM64 or pure Python: '+path.name)
    size=path.stat().st_size
    if not 0<size<=c.WHEEL493:raise ValueError('wheel size limit')
    return dict(name=name,version=str(ver),filename=path.name,size=size,sha256=digest(path),kind='native' if native else 'pure')


def create_lock(wheelhouse,assets):
    wheelhouse=Path(wheelhouse)
    if wheelhouse.is_symlink() or not wheelhouse.is_dir():raise ValueError('invalid wheelhouse')
    with helpers(assets) as c:
        rows=[descriptor(p,c) for p in sorted(wheelhouse.glob('*.whl'))]
        validate_rows(rows,c)
    return dict(schema=1,target=TARGET,wheels=rows)


def validate_rows(rows,c):
    if not isinstance(rows,list) or not 0<len(rows)<=256 or len({w['name'] for w in rows})!=len(rows):raise ValueError('empty or duplicate wheel lock')
    if sum(w['size'] for w in rows)>c.TOTAL493:raise ValueError('wheelhouse size limit')
    if not any(w['name']=='torch' and w['kind']=='native' for w in rows):raise ValueError('native Python torch wheel required (not LibTorch/AAR)')


def stage(lock_path,archive,assets):
    lock_path=Path(lock_path)
    if not lock_path.is_absolute() or lock_path.is_symlink() or not lock_path.is_file() or lock_path.stat().st_size>1024**2:raise ValueError('explicit absolute wheel lock required')
    lock=json.loads(lock_path.read_text(encoding='utf8'))
    if lock.get('schema')!=1 or lock.get('target')!=TARGET:raise ValueError('wrong Android Python build target')
    with helpers(assets) as c, tempfile.TemporaryDirectory(dir=archive.parent) as work:
        rows=lock['wheels'];validate_rows(rows,c);site=Path(work)/'site';site.mkdir();owners={};meta={};audits={};total=0
        with zipfile.ZipFile(archive) as z:
            names=z.namelist();reserved={n[len('lib/python3.14/'):].split('/')[0].split('.')[0].casefold() for n in names if n.startswith('lib/python3.14/')}
            if any(n.startswith(PREFIX) for n in names):raise ValueError('existing torch bundle')
        for w in rows:
            fn=w['filename']
            if not isinstance(fn,str) or not re.fullmatch(r'[A-Za-z0-9_.+!-]{1,200}\.whl',fn):raise ValueError('invalid wheel filename')
            p=lock_path.parent/fn
            if descriptor(p,c)!=w:raise ValueError('wheel lock hash/identity mismatch: '+fn)
            item=c.extract495(p,w,w['kind'],TARGET,site,owners,reserved|{'avs_torch498'})
            if not c.SpecifierSet(item['metadata']['requires_python']).contains(TARGET['python_full_version'],prereleases=True):raise ValueError('wheel Python version mismatch: '+fn)
            total+=item['expanded_bytes'];meta[w['name']]=item['metadata'];audits[w['name']]=item
            if total>c.TOTAL493:raise ValueError('expanded wheelhouse limit')
        # A full Python binding, not a lightweight mobile C++ runtime.
        torch=audits['torch']['binaries'];base={n.rsplit('/',1)[-1] for n in torch}
        if not (site/'torch/__init__.py').is_file() or not any(re.fullmatch(r'torch/_C(?:\.cpython-314-aarch64-linux-android|\.abi3)?\.so',n) for n in torch) or not {'libtorch_cpu.so','libtorch_python.so'}<=base:raise ValueError('wheel does not contain full Python torch binding and core libraries')
        if any(not b['page16k_segments'] for a in audits.values() for b in a['binaries'].values()):raise ValueError('native wheel lacks 16KiB segment alignment')
        # Validate all default dependencies for the target, not the build host.
        from _avs_packaging_e11c.markers import default_environment
        from _avs_packaging_e11c.requirements import Requirement
        env=default_environment();env.update(sys_platform='android',platform_system='Android',platform_machine='aarch64',python_version='3.14',python_full_version=TARGET['python_full_version'],os_name='posix',extra='')
        versions={w['name']:w['version'] for w in rows}
        pending=[(n,'') for n in versions];seen=set()
        while pending:
            n,extra=pending.pop()
            if (n,extra) in seen:continue
            seen.add((n,extra));env['extra']=extra
            for raw in meta[n]['requires_dist']:
                req=Requirement(raw)
                if req.marker and not req.marker.evaluate(env):continue
                dep=c.canonicalize_name(req.name)
                if req.url or dep not in versions or not req.specifier.contains(versions[dep],prereleases=True):raise ValueError('unresolved wheelhouse requirement: '+n+' -> '+raw)
                for e in req.extras:
                    if c.canonicalize_name(e) not in meta[dep]['provides_extra']:raise ValueError('unknown dependency extra: '+e)
                    pending.append((dep,c.canonicalize_name(e)))
        report=dict(schema=1,target=TARGET,id=stable(lock),wheels=rows,files=c.inventory(site),link_report=c.link_report495(audits),runtime_ready=False)
        # Rewrite rather than append so a failed assembly cannot damage the original.
        output=Path(work)/'merged.zip'
        with zipfile.ZipFile(archive) as old,zipfile.ZipFile(output,'w',zipfile.ZIP_DEFLATED,compresslevel=6,allowZip64=True) as z:
            for n in old.namelist():
                with old.open(n) as src,z.open(n,'w',force_zip64=True) as dst:
                    import shutil
                    shutil.copyfileobj(src,dst,1024**2)
            for n in report['files']:z.write(site/n,PREFIX+'site/'+n)
            z.writestr(PREFIX+'receipt.json',json.dumps(report,sort_keys=True,separators=(',',':')))
        # Bound total extracted Python home to the matching app-side policy.
        with zipfile.ZipFile(output) as z:
            if sum(i.file_size for i in z.infolist())>2*1024**3 or len(z.infolist())>30000 or output.stat().st_size>2*1024**3 or sum(67+len(n.encode('utf8')) for n in z.namelist())+65>4*1024**2:raise ValueError('APK Python asset aggregate limit')
        os.replace(output,archive)
        return report


def prepare(ctx,archive):
    raw=os.environ.get(LOCK_ENV)
    if not raw:return None
    result=stage(Path(raw),archive,ctx.source/'Flutter/assets/embedded_python')
    print('[PASS] Android Python torch wheelhouse embedded for device probe; no inference verification')
    return result


if __name__=='__main__':
    p=argparse.ArgumentParser(description='Lock explicitly trusted, already-built Android Python wheels; no source build or download')
    p.add_argument('wheelhouse',type=Path);a=p.parse_args();folder=a.wheelhouse.resolve();lock=folder/'lock498.json'
    data=create_lock(folder,Path(__file__).resolve().parents[2]/'Flutter/assets/embedded_python')
    with lock.open('x',encoding='utf8') as f:json.dump(data,f,indent=2,sort_keys=True)
    print(lock)
