"""Use the checked SHA-256 and Git blob of the official ORT 1.17.3 header."""
import hashlib,urllib.request,os,tempfile
from pathlib import Path
COMMIT='56b660f36940a919295e6f1e18ad3a9a93a10bf7'
NAME='onnxruntime_c_api.h'
URL=f'https://raw.githubusercontent.com/microsoft/onnxruntime/{COMMIT}/include/onnxruntime/core/session/{NAME}'
BLOB='64095a31ac2b842d2066661b50aba240431338b7'
SHA256='7e47eb78563da119f740dc0ddfda96800e779e0bcbd169a9a49e9c10746c4cd5'
SIZE=206358

def check(data,blob):
    if not 50000<len(data)<1000000 or b'#define ORT_API_VERSION 17' not in data or b'OrtGetApiBase' not in data or hashlib.sha1(b'blob '+str(len(data)).encode()+b'\0'+data).hexdigest()!=blob:raise ValueError('ORT header identity mismatch')

def check_pinned(data):
    if len(data)!=SIZE or hashlib.sha256(data).hexdigest()!=SHA256:raise ValueError('ORT header SHA256 or size mismatch')
    check(data,BLOB)

def prepare(cache):
    cache=Path(cache)/('ort-header-'+COMMIT);cache.mkdir(parents=True,exist_ok=True);p=cache/NAME;r=cache/'blob.txt'
    if p.is_symlink() or r.is_symlink():raise ValueError('ORT header cache contains a symbolic link')
    if p.is_file() and r.is_file():
        try:
            check_pinned(p.read_bytes())
            if r.read_text().strip()==BLOB:return cache
        except ValueError:pass
    req=urllib.request.Request(URL,headers={'User-Agent':'AVS-Next-278'})
    with urllib.request.urlopen(req,timeout=60) as response:
        if response.geturl()!=URL:raise ValueError('unexpected ORT header redirect')
        data=response.read(SIZE+1)
    check_pinned(data)
    for dest,payload in [(p,data),(r,BLOB.encode())]:
        with tempfile.NamedTemporaryFile(dir=cache,delete=False) as f:f.write(payload);temp=Path(f.name)
        os.replace(temp,dest)
    return cache
