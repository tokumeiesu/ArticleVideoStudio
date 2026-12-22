"""Stage only pinned Android native libraries and data files; no arbitrary archive extraction."""
import argparse, hashlib, io, pathlib, shutil, struct, tarfile, zipfile
from pathlib import Path
CORE_SHA='51357e6804901129e8684f404f00e107b024739cdd7619b367906f9f6f282271'
ORT_SHA='43e6fc2a89ea6412d4cc20215042a3b34da22fdf05c1bb76256a686f82378d46'
# Independently documented digest of the exact release URL (not an upstream-signed checksum).
DICT_SHA='fe6ba0e43542cef98339abdffd903e062008ea170b04e7e2a35da805902f382a'
DICT_DIR='open_jtalk_dic_utf_8-1.11'
DICT_SIZES={'COPYING': 5865, 'char.bin': 262496, 'left-id.def': 77672, 'matrix.bin': 3792262, 'pos-id.def': 1923, 'rewrite.def': 7457, 'right-id.def': 77672, 'sys.dic': 103073776, 'unk.dic': 5690}
def checked(path, sha):
    with path.open('rb') as f: actual=hashlib.file_digest(f,'sha256').hexdigest()
    if actual!=sha: raise ValueError(f'archive SHA256 mismatch: {path}; expected={sha} actual={actual}')
def elf(data):
    if len(data)<64 or data[:6]!=b'\x7fELF\x02\x01' or struct.unpack_from('<HH',data,16)!=(3,183): raise ValueError('Not AArch64 ELF64 shared library')
def unique(rows,name):
    out=[b for n,b in rows if pathlib.PurePosixPath(n).name==name]
    if len(out)!=1: raise ValueError(f'Expected one regular {name}, found {len(out)}')
    return out[0]
def tarrows(path):
    with tarfile.open(path,'r:gz') as t:
        total=0; rows=[]
        for m in t:
            if not m.isfile(): continue
            total+=m.size
            if len(rows)>300 or m.size>150_000_000 or total>250_000_000: raise ValueError('tar size limit')
            f=t.extractfile(m)
            if f is None: raise ValueError('tar missing file')
            rows.append((m.name,f.read()))
        return rows
def ziprows(path):
    with zipfile.ZipFile(path) as z:
        if len(z.infolist())>300 or sum(x.file_size for x in z.infolist())>100_000_000: raise ValueError('zip size limit')
        return [(e.filename,z.read(e)) for e in z.infolist() if not e.is_dir()]
def dictionary(rows):
    out={}
    for n,b in rows:
        # No path extraction, links, nested paths, extra files or duplicate names.
        p=pathlib.PurePosixPath(n)
        if p.parts!=(DICT_DIR,p.name) or n not in (f'{DICT_DIR}/{p.name}',f'./{DICT_DIR}/{p.name}') or p.name not in DICT_SIZES or p.name in out:
            raise ValueError('Unexpected dictionary entry: '+repr(n))
        if len(b)!=DICT_SIZES[p.name]:raise ValueError(f'Dictionary size mismatch: {p.name}: {len(b)} != {DICT_SIZES[p.name]}')
        out[p.name]=b
    if set(out)!=set(DICT_SIZES):raise ValueError('Dictionary incomplete; missing: '+', '.join(sorted(set(DICT_SIZES)-set(out))))
    return out

def dictionary_archive(path):
    checked(path,DICT_SHA)
    # Exact release contains one directory and nine regular files.
    with tarfile.open(path,'r:gz') as t:
        rows=[]; seen_dir=False
        for m in t:
            if m.isdir() and m.name in (DICT_DIR,'./'+DICT_DIR) and not seen_dir:
                seen_dir=True; continue
            if not m.isfile() or len(rows)>=len(DICT_SIZES):raise ValueError('Unexpected dictionary member: '+repr(m.name))
            name=pathlib.PurePosixPath(m.name).name
            if m.size!=DICT_SIZES.get(name):raise ValueError(f'Dictionary member size mismatch: {m.name}: {m.size}')
            f=t.extractfile(m)
            if f is None:raise ValueError('Missing dictionary data: '+m.name)
            with f:rows.append((m.name,f.read(m.size+1)))
        files=dictionary(rows)
    print(f'[PASS] Open JTalk UTF-8 1.11: {len(files)} files; {sum(map(len,files.values()))} bytes; SHA256 verified',flush=True)
    return rows,files
def main():
    p=argparse.ArgumentParser();p.add_argument('--core',type=Path);p.add_argument('--ort',type=Path);p.add_argument('--dict',type=Path,required=True);p.add_argument('--adapter',type=Path);p.add_argument('--dict-only',action='store_true');a=p.parse_args()
    dic,files=dictionary_archive(a.dict)
    if a.dict_only:return
    if not (a.core and a.ort and a.adapter):p.error('--core, --ort and --adapter required unless --dict-only')
    checked(a.core,CORE_SHA);checked(a.ort,ORT_SHA)
    core,ort=ziprows(a.core),tarrows(a.ort)
    libs={name:unique(rows,name) for rows,name in [(core,'libvoicevox_core.so'),(ort,'libvoicevox_onnxruntime.so')]}
    for b in libs.values():elf(b)
    dest=a.adapter/'NativeE10d';native=dest/'arm64-v8a';native.mkdir(parents=True,exist_ok=True)
    for name,data in libs.items():(native/name).write_bytes(data)
    # Retain all upstream notice/license text and dictionary data. Original releases are also referenced.
    notice=io.BytesIO()
    with zipfile.ZipFile(notice,'w',zipfile.ZIP_DEFLATED) as z:
        for prefix,rows in [('core',core),('onnxruntime',ort),('dictionary',dic)]:
            for i,(n,b) in enumerate(rows):
                name=pathlib.PurePosixPath(n).name
                if any(key in name.lower() for key in ('license','notice','copying','copyright','readme','third_party')) and len(b)<5_000_000:z.writestr(f'{prefix}/{i}-{name}',b)
    (dest/'VOICEVOX-LICENSES.zip').write_bytes(notice.getvalue())
    assets=a.adapter/'Assets';assets.mkdir(exist_ok=True)
    with zipfile.ZipFile(assets/'avs-voice-dict-e10d.zip','w',zipfile.ZIP_DEFLATED) as z:
        for n,b in files.items():z.writestr(n,b)
    (dest/'VOICEVOX-LICENSE-SOURCES.txt').write_text('VOICEVOX CORE 0.16.4: https://github.com/VOICEVOX/voicevox_core/releases/tag/0.16.4\nVOICEVOX ONNX Runtime: https://github.com/VOICEVOX/onnxruntime-builder/releases/tag/voicevox_onnxruntime-1.23.2\nOpen JTalk dictionary: https://github.com/r9y9/open_jtalk/releases/tag/v1.11.1\nDictionary archive SHA256 (independently documented release digest, verified locally): '+hashlib.sha256(a.dict.read_bytes()).hexdigest()+'\nReview distribution terms before public APK release.\n',encoding='utf-8')
    print('[PASS] VOICEVOX ARM64 libraries and dictionary staged')
if __name__=='__main__':main()
