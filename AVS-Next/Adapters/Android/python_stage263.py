"""Stage the official, SHA-256 pinned CPython package without executing its code."""
import argparse, hashlib, pathlib, tarfile, zipfile, re, struct
from pathlib import Path, PurePosixPath
URL='https://www.python.org/ftp/python/3.14.10/python-3.14.10-aarch64-linux-android.tar.gz'
SHA='423c80b957330cf0ebb92b9b20f2294c292144a441bdb0ceb8c69d14928e569b'
def elf(data):
    return len(data)>=64 and data[:6]==b'\x7fELF\x02\x01' and struct.unpack_from('<HH',data,16)==(3,183)
def dependencies(worker):
    worker=worker.resolve()
    root=Path(__file__).resolve().parents[2]
    if worker != root/'Adapters/Android/avs_worker_e10a.py' or not worker.is_file():
        raise ValueError('worker must be in the selected canonical Android adapter')
    shared=root/'Flutter/assets/embedded_python/avs_dependencies_e11c.py'
    graph=shared.with_name('avs_graph_e11c4c.py')
    vendor=shared.with_name('Packaging-E11c-25.0.zip')
    if not shared.is_file() or not graph.is_file() or not shared.with_name('avs_japanese_frontend343.py').is_file():raise ValueError('canonical resolver/graph/Japanese frontend missing')
    if not vendor.is_file() or hashlib.sha256(vendor.read_bytes()).hexdigest()!='1fa7d13c59c6bc7ee8b22ade97c7e6de1bec706acb409b656f34ea8746a1c204':raise ValueError('packaging vendor missing or SHA256 mismatch')
    return shared,graph,vendor

def stage(archive, out, worker, expected=SHA):
    shared,graph,vendor=dependencies(worker)
    with open(archive,'rb') as source:
        if hashlib.file_digest(source,'sha256').hexdigest()!=expected: raise ValueError('CPython archive SHA256 mismatch')
    out.mkdir(parents=True,exist_ok=False)
    with tarfile.open(archive,'r:gz') as tf, zipfile.ZipFile(out/'avs-python-e10a.zip','w',zipfile.ZIP_DEFLATED,compresslevel=6) as z:
        seen=set(); total=0; native=set(); std=set(); headers=set(); licenses=set()
        for member in tf:
            # A tar created from '.' may contain the root directory itself.
            # Ignore only that exact directory marker; never ignore a root file/link.
            raw=member.name
            if member.isdir() and raw in ('.','./'): continue
            name=raw.removeprefix('./'); parts=PurePosixPath(name).parts
            if not parts or any(p in ('..','.') or '\\' in p or ':' in p for p in parts) or name.startswith('/') or '\x00' in name:
                raise ValueError(f'unsafe tar path: name={raw!r}, parts={parts!r}')
            if member.isdir(): continue
            # Official tar is pinned; only named prefix files are read, never extract links to disk.
            if 'prefix' in parts:
                i=parts.index('prefix'); rel='/'.join(parts[i+1:])
            else: rel=''
            lib=re.fullmatch(r'lib/(libpython3\.14\.so|lib[^/]+_python\.so)',rel)
            is_std=rel.startswith('lib/python3.14/') and '/__pycache__/' not in rel and not rel.endswith(('.pyc','.pyo'))
            is_header=rel.startswith('include/python3.14/')
            is_license=(len(parts)<=2 and parts[-1].lower().startswith(('license','copying','notice'))) or (rel.startswith('lib/') and parts[-1].lower().startswith(('license','copying','notice')))
            if not (lib or is_std or is_header or is_license):continue
            if not (member.isfile() or member.issym() or member.islnk()):raise ValueError('unexpected archive entry '+name)
            f=tf.extractfile(member)
            if f is None:raise ValueError('missing entry '+name)
            with f: data=f.read(32*1024*1024+1)
            total+=len(data)
            if len(data)>32*1024*1024 or total>256*1024*1024:raise ValueError('archive size limit')
            if lib:
                filename=lib.group(1)
                if not elf(data):raise ValueError('invalid AArch64 ELF '+name)
                target=out/'lib'/filename;target.parent.mkdir(exist_ok=True)
                if filename in native:raise ValueError('duplicate native library '+filename)
                target.write_bytes(data);native.add(filename)
            elif is_std:
                if rel.endswith('.so') and not elf(data):raise ValueError('invalid extension ELF '+name)
                if rel in seen:raise ValueError('duplicate '+rel)
                z.writestr(rel,data);seen.add(rel);std.add(rel)
            elif is_header:
                target=out/rel;target.parent.mkdir(parents=True,exist_ok=True)
                if rel in headers:raise ValueError('duplicate header '+rel)
                target.write_bytes(data);headers.add(rel)
            if is_license:
                key='licenses/'+name.replace('/','_');
                if key not in seen:z.writestr(key,data);seen.add(key);licenses.add(key)
        key='lib/python3.14/avs_worker_e10a.py'
        if key in seen:raise ValueError('worker collision')
        z.writestr(key,worker.read_bytes())
        # Package the same resolver source that desktop adapters can consume.
        key='lib/python3.14/avs_dependencies_e11c.py'
        if key in seen:raise ValueError('resolver collision')
        z.writestr(key,shared.read_bytes());seen.add(key)
        key='lib/python3.14/avs_graph_e11c4c.py'
        if key in seen or not graph.is_file():raise ValueError('shared graph engine missing or collision')
        z.writestr(key,graph.read_bytes());seen.add(key)
        key="lib/python3.14/avs_japanese_frontend343.py"
        japanese=shared.with_name("avs_japanese_frontend343.py")
        if key in seen or not japanese.is_file():raise ValueError("shared Japanese frontend missing or collision")
        z.writestr(key,japanese.read_bytes());seen.add(key)
        with zipfile.ZipFile(vendor) as vz:
            for f in vz.infolist():
                name=f.filename
                if not (re.fullmatch(r'_avs_packaging_e11c/[a-zA-Z0-9_]+\.py',name) or re.fullmatch(r'licenses/packaging-25\.0/LICENSE(?:\.APACHE|\.BSD)?',name)):raise ValueError('unexpected vendored path')
                key=name if name.startswith('licenses/') else 'lib/python3.14/'+name
                if key in seen:raise ValueError('vendor collision')
                z.writestr(key,vz.read(f));seen.add(key)

        if 'libpython3.14.so' not in native or 'include/python3.14/Python.h' not in headers or 'lib/python3.14/encodings/__init__.py' not in std or not any('/lib-dynload/_ssl.' in s for s in std) or not licenses:raise ValueError('official Android package incomplete (headers, ssl, native library or license)')
    print('Staged',len(std),'stdlib files;',len(headers),'headers;',len(native),'native libraries;',len(licenses),'license entries')
if __name__=='__main__':
    if __import__('sys').argv[1:2]==['--preflight']:
        if len(__import__('sys').argv)!=3:raise SystemExit('Expected --preflight WORKER')
        dependencies(Path(__import__('sys').argv[2]));print('[PASS] Canonical CPython resolver, graph and vendored packaging verified');raise SystemExit(0)
    p=argparse.ArgumentParser();p.add_argument('archive',type=Path);p.add_argument('out',type=Path);p.add_argument('worker',type=Path);a=p.parse_args();stage(a.archive,a.out,a.worker)
