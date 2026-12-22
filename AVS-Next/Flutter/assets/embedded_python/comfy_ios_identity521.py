"""Shared signed iOS Python torch identity checks (probe and session)."""
import importlib.machinery,json,re,sys
from pathlib import Path

def regular506(path,root):
    # No traversal or symlinks along the path within the signed app.
    if not path.is_relative_to(root):raise ValueError('outside app bundle')
    current=root
    for part in path.relative_to(root).parts:
        current=current/part
        if current.is_symlink():raise ValueError('linked signed asset')
    if not path.is_file():raise ValueError('signed asset missing: '+path.name)
    return path


def ios_identity506(home):
    home=Path(home).resolve(strict=True);app=home.parent
    std=home/'lib'/('python'+'.'.join(map(str,sys.version_info[:2])))
    receipt=regular506(std/'_avs_ios_torch_probe506.json',app)
    if receipt.stat().st_size>4096:raise ValueError('invalid torch receipt')
    row=json.loads(receipt.read_text(encoding='utf8'))
    if row.get('schema')!=1 or not re.fullmatch('[0-9a-f]{64}',row.get('closure_id','')) or not isinstance(row.get('version'),str):raise ValueError('invalid torch receipt')
    package=regular506(std/'torch/__init__.py',app)
    markers=list((std/'torch').glob('_C*.fwork'))
    if len(markers)!=1 or not re.fullmatch(r'_C(?:\.cpython-315-ios|\.abi3)?\.fwork',markers[0].name):raise ValueError('torch native marker missing or ambiguous')
    marker=regular506(markers[0],app)
    rel='Frameworks/torch._C.framework/torch._C'
    if marker.stat().st_size>512 or marker.read_text()!=rel:raise ValueError('torch native marker mismatch')
    binary=regular506(app/rel,app)
    origin=regular506(binary.with_name('torch._C.origin'),app)
    if origin.stat().st_size>512 or origin.read_text()!=marker.relative_to(app).as_posix():raise ValueError('torch native origin mismatch')
    return row,package,marker,binary


def same_file506(value,path):
    try:return isinstance(value,str) and Path(value).resolve(strict=True)==path.resolve(strict=True)
    except (OSError,ValueError):return False


def ios_core506(core,marker,binary):
    spec=getattr(core,'__spec__',None)
    loader=getattr(importlib.machinery,'AppleFrameworkLoader',None)
    # CPython reports __file__ as the .fwork marker; spec.origin is the binary.
    return bool(loader is not None and isinstance(getattr(spec,'loader',None),loader) and getattr(core,'__name__',None)=='torch._C' and same_file506(getattr(core,'__file__',None),marker) and same_file506(getattr(spec,'origin',None),binary))


