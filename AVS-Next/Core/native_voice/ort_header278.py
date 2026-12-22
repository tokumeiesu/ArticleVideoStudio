"""Fetch the official ORT 1.17.3 header from a fixed commit, verify Git blob ID.
Cache validation repeats the recorded blob check. The commit is fixed, but the
initial blob ID comes from GitHub HTTPS (not an independently pinned hash).
"""
import base64,hashlib,json,urllib.request,os,tempfile
from pathlib import Path
COMMIT='56b660f36940a919295e6f1e18ad3a9a93a10bf7'
NAME='onnxruntime_c_api.h'
URL='https://api.github.com/repos/microsoft/onnxruntime/contents/include/onnxruntime/core/session/'+NAME+'?ref='+COMMIT

def check(data,blob):
    if not 50000<len(data)<1000000 or b'#define ORT_API_VERSION 17' not in data or b'OrtGetApiBase' not in data or hashlib.sha1(b'blob '+str(len(data)).encode()+b'\0'+data).hexdigest()!=blob:raise ValueError('ORT header identity mismatch')

def prepare(cache):
    cache=Path(cache)/('ort-header-'+COMMIT);cache.mkdir(parents=True,exist_ok=True);p=cache/NAME;r=cache/'blob.txt'
    if p.is_file() and r.is_file() and not p.is_symlink() and not r.is_symlink():
        try:check(p.read_bytes(),r.read_text().strip());return cache
        except ValueError:pass
    req=urllib.request.Request(URL,headers={'Accept':'application/vnd.github+json','User-Agent':'AVS-Next-278'})
    with urllib.request.urlopen(req,timeout=60) as response:
        if response.geturl()!=URL:raise ValueError('unexpected ORT header redirect')
        raw=response.read(1600001)
    if len(raw)>1600000:raise ValueError('ORT header metadata too large')
    meta=json.loads(raw)
    if meta.get('name')!=NAME or meta.get('type')!='file' or meta.get('encoding')!='base64':raise ValueError('ORT header response invalid')
    data=base64.b64decode(''.join(meta['content'].split()),validate=True);blob=meta['sha'];check(data,blob)
    if meta.get('size')!=len(data):raise ValueError('ORT header size mismatch')
    for dest,payload in [(p,data),(r,blob.encode())]:
        with tempfile.NamedTemporaryFile(dir=cache,delete=False) as f:f.write(payload);temp=Path(f.name)
        os.replace(temp,dest)
    return cache
