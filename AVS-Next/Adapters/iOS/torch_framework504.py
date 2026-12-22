"""Pre-signing relocation of wheel dylibs into flat iPhoneOS frameworks.
No device code download, no signature bypass, no execution of wheel binaries.
Only unambiguous wheel-local links or existing framework/system links are accepted.
"""
import posixpath,re,struct,subprocess
import ios_ditto as ditto
import ios_python_bundle as legacy

RPATH='@loader_path/..'

def header(path):
    data=path.read_bytes();info=ditto.native_header(data)
    if info['filetype']!=6 or info['minimum_os'] is None or info['minimum_os']>0x100000:
        raise ValueError('not an iOS 16 device dylib')
    count,size=struct.unpack_from('<II',data,16);pos=32;ids=[];rpaths=[]
    for _ in range(count):
        cmd,n=struct.unpack_from('<II',data,pos)
        if cmd in (0xd,0x8000001c):
            start=24 if cmd==0xd else 12
            if n<start:raise ValueError('invalid dylib identity/rpath')
            off=struct.unpack_from('<I',data,pos+8)[0]
            raw=data[pos+off:pos+n]
            if not start<=off<n or b'\0' not in raw:raise ValueError('invalid dylib identity/rpath')
            value=raw.split(b'\0',1)[0].decode('utf8')
            if not value:raise ValueError('empty dylib identity/rpath')
            (ids if cmd==0xd else rpaths).append(value)
        pos+=n
    if len(ids)!=1 or len(set(rpaths))!=len(rpaths):raise ValueError('missing or duplicate dylib identity/rpath')
    return dict(info,identity=ids[0],rpaths=rpaths)

def support_path(rel):
    return len(rel.parts)==3 and rel.parts[:2]==('torch','lib') and bool(re.fullmatch(r'lib[A-Za-z0-9_+-]+(?:\.[0-9]+)*\.dylib',rel.name))

def stage_support(stage,rel,out,images):
    if not support_path(rel):raise ValueError('unsupported iOS support dylib layout: '+str(rel))
    name='avs-torch-'+rel.name[:-6].replace('_','-').replace('+','-')
    if any(x['name'].casefold()==name.casefold() for x in images):raise ValueError('support framework name collision')
    binary=legacy.framework(stage,name,out)
    header(binary) # refuse malformed dylib before publishing
    out.unlink();images.append(dict(name=name,original=rel.as_posix(),binary=binary,support=True))
    return name

def rewrite(path,args):
    subprocess.run(['xcrun','--sdk','iphoneos','install_name_tool',*args,str(path)],check=True,timeout=180)

def relocate(stage,images,edit=rewrite):
    if not any(x['support'] for x in images):return []
    bypath={x['original']:x for x in images};byid={}
    if len(bypath)!=len(images):raise ValueError('duplicate wheel native path')
    for x in images:
        x['before']=header(x['binary']);x['id']='@rpath/'+x['name']+'.framework/'+x['name']
        old=x['before']['identity']
        if old in byid:raise ValueError('duplicate original dylib identity: '+old)
        byid[old]=x
    known={p.relative_to(stage/'Frameworks').as_posix() for p in (stage/'Frameworks').glob('*.framework/*') if p.is_file() and ditto.native_magic(p)}
    def relative(base,tail):
        p=posixpath.normpath(posixpath.join(base,tail))
        if p.startswith('../') or p=='..' or p.startswith('/'):return None
        return bypath.get(p)
    def resolve(x,dep):
        if dep.startswith(('/usr/lib/','/System/Library/Frameworks/')):return dep
        if dep.startswith('@rpath/') and dep[7:] in known:return dep
        # No arbitrary absolute or executable-relative wheel paths.
        if not dep.startswith(('@loader_path/','@rpath/')):raise ValueError('unresolved iOS torch native dependency: '+dep)
        base=posixpath.dirname(x['original']);hits={}
        def add(hit):
            if hit:hits[hit['original']]=hit
        if dep.startswith('@loader_path/'):
            add(relative(base,dep[len('@loader_path/'):]))
        else:
            tail=dep[7:]
            for r in x['before']['rpaths']:
                if r=='@loader_path':add(relative(base,tail))
                elif r.startswith('@loader_path/'):
                    add(relative(base,r[len('@loader_path/'):]+ '/'+tail))
            # An exact install ID can be inherited from a parent loader's rpath.
            add(byid.get(dep))
        if len(hits)!=1:raise ValueError('unresolved or ambiguous iOS torch native dependency: '+dep)
        return next(iter(hits.values()))['id']
    plans=[]
    for x in images:
        b=x['before'];after=[resolve(x,d) for d in b['dependencies']]
        args=['-id',x['id']]
        for old,new in dict(zip(b['dependencies'],after)).items():
            if old!=new:args+=['-change',old,new]
        for r in b['rpaths']:
            if r!=RPATH:args+=['-delete_rpath',r]
        if RPATH not in b['rpaths']:args+=['-add_rpath',RPATH]
        plans.append((x,args,after))
    report=[]
    for x,args,after in plans:
        edit(x['binary'],args);actual=header(x['binary'])
        if actual['identity']!=x['id'] or actual['dependencies']!=after or actual['rpaths']!=[RPATH]:raise ValueError('iOS install-name rewrite verification failed')
        report.append(dict(framework=x['name'],original=x['original'],identity=x['id'],dependencies=after,support=x['support']))
    return report
