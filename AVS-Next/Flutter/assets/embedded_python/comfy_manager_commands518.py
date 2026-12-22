"""Limited in-process pip command compatibility for an isolated Manager session.
No pip import, external executable, live dependency mutation, or fabricated Git result.
Approved Android sessions can persist unsatisfied requirements for later resolution.
This is compatibility plumbing, not a sandbox for third-party Python.
"""
import io as _io518
import json as _json518
import os as _os518
import subprocess as _sp518
import sys as _sys518
import threading as _thread518
import configparser as _cfg520
import re as _re520
if "manager_read519" not in globals():
    from comfy_source480 import manager_read519, manager_write519, manager_rows519, manager_git_repo520, manager_git_read520, manager_git_write520
from pathlib import Path as _Path518
from importlib.metadata import distributions as _distributions518
from _avs_packaging_e11c.requirements import Requirement as _Req518
from _avs_packaging_e11c.utils import canonicalize_name as _name518
from _avs_packaging_e11c.markers import default_environment as _env518
from _avs_packaging_e11c.specifiers import SpecifierSet as _Spec518


def installed518(paths):
    found={}
    for d in _distributions518(path=[str(p) for p in paths]):
        name=d.metadata.get('Name');version=d.version
        if name and version:found.setdefault(_name518(name),d)
    return found


def issues518(found, roots):
    env=_env518();todo=[(r,'') for r in roots];seen=set();issues=set()
    while todo:
        raw,extra=todo.pop()
        if (raw,extra) in seen:continue
        seen.add((raw,extra))
        if len(seen)>10000:raise ValueError('dependency closure limit')
        r=_Req518(raw)
        if r.marker and not r.marker.evaluate(environment=dict(env,extra=extra)):continue
        d=found.get(_name518(r.name))
        if r.url or d is None or not r.specifier.contains(d.version,prereleases=True):
            issues.add(str(r));continue
        py=d.metadata.get('Requires-Python')
        if py and not _Spec518(py).contains(env['python_full_version'],prereleases=True):issues.add(str(r)+' (Python mismatch)')
        if not {_name518(e) for e in r.extras}<={_name518(e) for e in d.metadata.get_all('Provides-Extra',[])}:issues.add(str(r)+' (missing extra)')
        todo.extend((x,e) for x in d.requires or [] for e in ('',*r.extras))
    return sorted(issues)


def requirements518(args,root,cwd):
    rows=[];i=0
    while i<len(args):
        arg=args[i];i+=1
        if arg in ('--no-cache-dir','--disable-pip-version-check','--no-input','-q','--quiet'):continue
        if arg in ('-r','--requirement'):
            if i==len(args):raise ValueError('missing requirements filename')
            p=_Path518(args[i]);i+=1
            p=p if p.is_absolute() else cwd/p
            # Reject traversal and symlinks rather than following external files.
            if '..' in p.parts or p.resolve()!=p or not p.is_relative_to(root) or not p.is_file() or p.stat().st_size>128*1024:raise ValueError('requirements outside private session or invalid')
            rows.extend(line.split(' #',1)[0].strip() for line in p.read_text(encoding='utf-8-sig').splitlines() if line.strip() and not line.lstrip().startswith('#'))
        elif arg.startswith('-'):raise ValueError('unsupported install option: '+arg)
        else:rows.append(arg)
    if not rows:raise ValueError('no requirements')
    for raw in rows:
        if _Req518(raw).url:raise ValueError('direct URL installation requires AVS approval')
    return rows


def pip_command518(args,root,cwd,paths,*,defer=None):
    """Return real metadata/verification results, optionally defer unresolved requirements."""
    try:
        args=list(args)
        while args and args[0] in ('--disable-pip-version-check','--no-input','-q','--quiet'):args.pop(0)
        found=installed518(paths)
        if args in (['--version'],['-V']):
            return 1,'','AVS embedded pip compatibility (metadata only; pip CLI unavailable)\n'
        if not args:raise ValueError('missing pip command')
        cmd=args.pop(0)
        entries=[dict(name=d.metadata['Name'],version=d.version) for _,d in sorted(found.items())]
        if cmd=='list':
            if args in (['--format=json'],['--format','json']):return 0,_json518.dumps(entries)+'\n',''
            if args in (['--format=freeze'],['--format','freeze']):return 0,''.join(f"{r['name']}=={r['version']}\n" for r in entries),''
            if not args or args in (['--format=columns'],['--format','columns']):return 0,'Package Version\n------- -------\n'+''.join(f"{r['name']} {r['version']}\n" for r in entries),''
        elif cmd=='freeze' and not args:return 0,''.join(f"{r['name']}=={r['version']}\n" for r in entries),''
        elif cmd=='show' and args and not any(a.startswith('-') for a in args):
            out=[];missing=[]
            for arg in args:
                d=found.get(_name518(arg))
                if d is None:missing.append(arg);continue
                out.append('Name: '+d.metadata['Name']+'\nVersion: '+d.version+'\nLocation: '+str(d.locate_file(''))+'\nRequires: '+', '.join(_Req518(r).name for r in d.requires or [])+'\n')
            return (1 if missing else 0),'---\n'.join(out),('Packages not found: '+', '.join(missing)+'\n') if missing else ''
        elif cmd=='check' and not args:
            problems=issues518(found,[d.metadata['Name']+'=='+d.version for d in found.values()])
            return (1 if problems else 0),('Unresolved: '+', '.join(problems) if problems else 'No broken requirements found.')+'\n',''
        elif cmd=='install':
            rows=requirements518(args,root,cwd);problems=issues518(found,rows)
            if problems:
                if defer is not None:
                    defer(rows)
                    return 1,'','AVS: unresolved dependencies; saved for approval and next-session acquisition: '+', '.join(problems)+'\n'
                return 1,'','AVS: unresolved dependencies; use approved Registry dependency acquisition: '+', '.join(problems)+'\n'
            return 0,'All requested requirements already satisfied in approved environment; no installation performed.\n',''
        raise ValueError('unsupported pip command/options: '+cmd)
    except (OSError,ValueError,TypeError) as e:return 1,'','AVS pip compatibility: '+str(e)+'\n'



def git_command520(args,root,cwd,*,defer=None):
    """Read local ref/config data or queue a public clone intent; never forge Git objects."""
    try:
        args=list(args)
        if args[:1]==['-C']:
            if len(args)<3:raise ValueError('missing Git directory/command')
            p=_Path518(args[1]);cwd=p if p.is_absolute() else cwd/p;args=args[2:]
        if cwd.resolve()!=cwd or not cwd.is_relative_to(root) or not cwd.is_dir():raise ValueError('Git cwd outside private session')
        if args[:1]==['clone']:
            if defer is None:raise ValueError('external Git unavailable; use fixed-commit acquisition in AVS')
            argv=args[1:]
            while argv and argv[0] in ('--single-branch','--depth','--depth=1','--'):
                option=argv.pop(0)
                if option=='--':break
                if option=='--depth' and (not argv or argv.pop(0)!='1'):raise ValueError('only depth 1 supported')
            if len(argv) not in (1,2):raise ValueError('unsupported clone options')
            repo=manager_git_repo520(argv[0]);custom=root/'data'/'custom_nodes'
            dest=_Path518(argv[1]) if len(argv)==2 else _Path518(repo.split('/')[1]);dest=dest if dest.is_absolute() else cwd/dest
            if custom.resolve()!=custom or dest.resolve()!=dest or dest.parent!=custom or not _re520.fullmatch(r'[A-Za-z0-9][A-Za-z0-9_.-]{0,127}',dest.name) or dest.exists():raise ValueError('clone destination must be a new private custom_nodes folder')
            defer(repo)
            return 1,'','AVS: clone not performed; saved public GitHub request for approval and fixed-commit acquisition after Manager stops.\n'
        # No version claim or shell/transport emulation. Read actual on-disk refs.
        if args not in (['rev-parse','HEAD'],['rev-parse','--verify','HEAD'],['branch','--show-current'],['symbolic-ref','--short','HEAD'],['remote','get-url','origin'],['config','--get','remote.origin.url']):raise ValueError('unsupported Git command; use AVS fixed-commit acquisition')
        git=cwd/'.git'
        if git.resolve()!=git or not git.is_dir():raise ValueError('not a local Git directory')
        def read(p,limit=65536):
            if p.resolve()!=p or not p.is_relative_to(git) or not p.is_file() or p.stat().st_size>limit:raise ValueError('invalid Git metadata')
            return p.read_text(encoding='utf-8').strip()
        if args[0] in ('remote','config'):
            cfg=_cfg520.ConfigParser(interpolation=None,strict=True);cfg.read_string(read(git/'config'))
            url=cfg['remote "origin"']['url'];manager_git_repo520(url)
            return 0,url+'\n',''
        head=read(git/'HEAD',4096);branch=None
        if head.startswith('ref: '):
            ref=head[5:];parts=ref.split('/')
            if parts[:2]!=['refs','heads'] or len(parts)<3 or any(not _re520.fullmatch(r'[A-Za-z0-9_][A-Za-z0-9_.-]*',x) or '..' in x or x.endswith(('.', '.lock')) for x in parts):raise ValueError('unsupported Git HEAD ref')
            branch='/'.join(parts[2:]);p=git.joinpath(*parts)
            if p.resolve()!=p:raise ValueError('linked Git ref')
            if args[0] not in ('branch','symbolic-ref'):
                if p.is_file():head=read(p,4096)
                else:
                    rows=[r.split(' ',1)[0] for r in read(git/'packed-refs',2*1024**2).splitlines() if r.endswith(' '+ref) and not r.startswith(('#','^'))]
                    if len(rows)!=1:raise ValueError('unresolved Git HEAD')
                    head=rows[0]
        if args[0]=='branch':return 0,(branch+'\n') if branch else '',''
        if args[0]=='symbolic-ref':return (0,branch+'\n','') if branch else (1,'','detached HEAD\n')
        if not _re520.fullmatch(r'[0-9a-f]{40}',head):raise ValueError('invalid Git HEAD SHA-1')
        return 0,head+'\n',''
    except (OSError,ValueError,TypeError,KeyError,_cfg520.Error) as e:return 1,'','AVS Git compatibility: '+str(e)+'\n'

class Completed518:
    """Synchronous completed command with the Popen I/O subset Manager uses."""
    def __init__(self,args,result,*,stdout=None,stderr=None,text=None,universal_newlines=None,encoding=None,errors=None):
        self.args=args;self.returncode,out,err=result;self.pid=None;self.stdin=None
        self.text_mode=bool(text or universal_newlines or encoding or errors)
        self.encoding=encoding or 'utf-8';self.errors=errors or 'strict'
        if stderr==_sp518.STDOUT:out+=err;err='';stderr=None
        def route(value,target,stream):
            if target==_sp518.PIPE:return _io518.StringIO(value) if self.text_mode else _io518.BytesIO(value.encode(self.encoding,self.errors))
            if target==_sp518.DEVNULL:return None
            if target is None:
                if value:stream.write(value);stream.flush()
            else:raise ValueError('unsupported subprocess output target')
        self.stdout=route(out,stdout,_sys518.stdout);self.stderr=route(err,stderr,_sys518.stderr)
    def communicate(self,input=None,timeout=None):
        if input is not None:raise ValueError('command input unsupported')
        return tuple(s.read() if s is not None else None for s in (self.stdout,self.stderr))
    def poll(self):return self.returncode
    def wait(self,timeout=None):return self.returncode
    def kill(self):pass
    def terminate(self):pass
    def __enter__(self):return self
    def __exit__(self,*args):
        for stream in (self.stdout,self.stderr):
            if stream is not None:stream.close()


def install_manager518(session,paths=None,*,deferred=False):
    root=_Path518(session).resolve();original=_sp518.Popen
    lock=_thread518.Lock()
    def defer(rows):
        with lock:
            path=root/"pip-requests519.json"
            manager_write519(path,sorted(set(manager_read519(path)+manager_rows519(rows))))
    def defer_git(repo):
        with lock:
            path=root/"git-requests520.json"
            manager_git_write520(path,sorted(set(manager_git_read520(path)+[repo])))
    def popen(args,*pos,**kw):
        if not isinstance(args,(list,tuple)) or not args or not all(isinstance(a,(str,_os518.PathLike)) for a in args):return original(args,*pos,**kw)
        argv=[_os518.fspath(x) for x in args];exe=_Path518(argv[0]).name.lower()
        pip=exe in ('pip','pip3') or (argv[0]==_sys518.executable and argv[1:3]==['-m','pip'])
        git=exe in ('git','git.exe')
        if not pip and not git:return original(args,*pos,**kw)
        # Do not silently interpret shell, executable substitution, or foreign env.
        if pos or kw.pop('shell',False) or kw.pop('executable',None) is not None:raise ValueError('unsupported Manager command invocation')
        env=kw.pop('env',None)
        if env is not None and dict(env)!=dict(_os518.environ):raise ValueError('custom command environment unsupported')
        cwd=_Path518(kw.pop('cwd',None) or _os518.getcwd()).absolute()
        if not cwd.is_relative_to(root) or cwd.resolve()!=cwd or not cwd.is_dir():raise ValueError('Manager command cwd outside private session')
        if kw.pop('stdin',None) not in (None,_sp518.DEVNULL):raise ValueError('command input unsupported')
        kw.pop('bufsize',None)
        if set(kw)-{'stdout','stderr','text','universal_newlines','encoding','errors'}:raise ValueError('unsupported subprocess options')
        if git:result=git_command520(argv[1:],root,cwd,defer=defer_git if deferred else None)
        else:result=pip_command518(argv[1:] if exe in ('pip','pip3') else argv[3:],root,cwd,list(_sys518.path) if paths is None else paths,defer=defer if deferred else None)
        return Completed518(args,result,**kw)
    _sp518.Popen=popen
    def restore():
        if _sp518.Popen is popen:_sp518.Popen=original
    return restore
