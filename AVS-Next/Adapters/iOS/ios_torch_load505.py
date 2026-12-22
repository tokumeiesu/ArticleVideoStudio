"""Narrow ctypes.CDLL compatibility for signed, relocated torch support dylibs.
Only exact missing absolute paths in this bundle's torch/lib are redirected.
No native code is acquired, no general loader search path is changed.
"""
import json, os, re
from pathlib import Path

MAP='_avs_ios_torch_load505.json'


def mapping(std):
    std=Path(std).absolute();app=std.parents[2];manifest=std/MAP
    if not manifest.exists():return {}
    if manifest.is_symlink() or manifest.stat().st_size>128*1024:raise ValueError('invalid iOS torch loader map')
    rows=json.loads(manifest.read_text(encoding='utf8'))
    if not isinstance(rows,dict) or len(rows)>256:raise ValueError('invalid iOS torch loader map')
    result={}
    for original,name in rows.items():
        if not re.fullmatch(r'torch/lib/lib[A-Za-z0-9_+-]+(?:\.[0-9]+)*\.dylib',original) or not isinstance(name,str) or not re.fullmatch(r'avs-torch-[A-Za-z0-9.-]+',name):raise ValueError('invalid iOS torch loader entry')
        expected='avs-torch-'+Path(original).name[:-6].replace('_','-').replace('+','-')
        if name!=expected:raise ValueError('iOS torch loader identity mismatch')
        src=std/original;dest=app/'Frameworks'/f'{name}.framework'/name
        if src.exists() or src.is_symlink() or dest.is_symlink() or not dest.is_file() or not dest.resolve().is_relative_to((app/'Frameworks').resolve()):raise ValueError('iOS torch loader target missing or ambiguous')
        result[str(src)]=str(dest)
    return result


def redirect(name,paths):
    try:value=os.fspath(name)
    except TypeError:return name
    if isinstance(value,bytes):return os.fsencode(paths[os.fsdecode(value)]) if os.fsdecode(value) in paths else name
    return paths.get(value,name)


def install(std=None):
    paths=mapping(std or Path(__file__).parent)
    if not paths:return False
    import ctypes
    old=ctypes.CDLL.__init__
    if getattr(old,'_avs_torch505',False):return True
    def load(self,name,*args,**kwargs):return old(self,redirect(name,paths),*args,**kwargs)
    load._avs_torch505=True
    ctypes.CDLL.__init__=load
    return True
