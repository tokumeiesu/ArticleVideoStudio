"""Resolve exact Mach-O install names; reject unresolved non-system loads."""
import struct, subprocess

def load_paths(path):
    return parse_paths(path.read_bytes())


def parse_paths(data):
    magic, _, _, _, count, size, _, _ = struct.unpack_from('<8I', data)
    if magic != 0xfeedfacf or 32+size > len(data): raise ValueError('Invalid thin Mach-O')
    pos=32; identity=None; loads=[]
    for _ in range(count):
        cmd,n=struct.unpack_from('<II',data,pos)
        if n<8 or pos+n>32+size: raise ValueError('Invalid load command')
        if cmd in (0xd,0xc,0x80000018,0x8000001f,0x20,0x80000023):
            if n<24: raise ValueError('Invalid dylib command')
            offset=struct.unpack_from('<I',data,pos+8)[0]
            if not 24<=offset<n: raise ValueError('Invalid dylib name offset')
            raw=data[pos+offset:pos+n]; end=raw.find(b'\0')
            if end<0: raise ValueError('Unterminated dylib name')
            name=raw[:end].decode('utf8')
            if cmd==0xd:
                if identity is not None: raise ValueError('Duplicate dylib ID')
                identity=name
            else: loads.append(name)
        pos+=n
    if pos!=32+size or not identity: raise ValueError('Missing dylib identity')
    return identity,loads

def rewrite_dependencies(path, aliases, tool):
    _,loads=load_paths(path)
    expected=[]
    for old in dict.fromkeys(loads):
        if old in aliases: new=aliases[old]
        elif old.startswith(('/usr/lib/','/System/Library/')): new=old
        else: raise ValueError('Unresolved native dependency: '+old)
        if new!=old: subprocess.run([tool,'-change',old,new,str(path)],check=True)
        expected.append(new)
    if set(load_paths(path)[1])!=set(expected): raise ValueError('Dependency rewrite mismatch')
