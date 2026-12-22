"""Desktop private Python platform contracts; real target execution when available.
Windows layout and macOS relocation command tests use fixtures on other OSes.
"""
import base64,hashlib,importlib.util,json,os,pathlib,shutil,subprocess,sys,tempfile,zlib
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1];assets=ROOT/'Flutter/assets/embedded_python'
spec=importlib.util.spec_from_file_location('avs_install',assets/'install.py');installer=importlib.util.module_from_spec(spec);spec.loader.exec_module(installer)

def copy_assets(target):
    shutil.copytree(assets,target)
    shutil.copyfile(ROOT/'Flutter/assets/ai_runtime/workflow.py',target/'workflow.py')

with tempfile.TemporaryDirectory(prefix='avs262-') as temp:
    d=pathlib.Path(temp);a=d/'assets';copy_assets(a)
    base=d/'fixture SDK';base.mkdir();(base/'DLLs').mkdir();stage=d/'private 日本語';stage.mkdir();private=stage/'lib/python3.12';private.mkdir(parents=True)
    for n in ('python.exe','python312.dll','python3.dll','vcruntime140.dll'):(base/n).write_bytes(n.encode())
    for n in ('_ssl.pyd','libssl-3.dll','_socket.pyd','ignore.py'):(base/'DLLs'/n).write_bytes(n.encode())
    (base/'unapproved.pth').write_text('import unwanted')
    installer.stage_windows(stage,base,'3.12',a,private)
    assert (stage/'avs-python-host.exe').read_bytes()==(base/'python.exe').read_bytes()
    assert (stage/'python312.dll').read_bytes()==(base/'python312.dll').read_bytes()
    for n in ('python312._pth','avs-python-host._pth'):assert (stage/n).read_text().splitlines()==['lib/python3.12','lib/python3.12/lib-dynload']
    assert (private/'lib-dynload/_ssl.pyd').is_file() and not (private/'lib-dynload/ignore.py').exists() and not (stage/'unapproved.pth').exists()
    for n in ('windows_host.py','probe.py','workflow.py','workflow_extension.py'):assert (stage/n).read_bytes()==(a/n).read_bytes()
    print('[PASS] actual Windows staging code with fixture SDK: DLLs, ._pth, approved source only, Unicode directory')
    (base/'DLLs/_ssl.pyd').unlink();bad=d/'bad';bad.mkdir()
    try:installer.stage_windows(bad,base,'3.12',a,bad/'lib/python3.12')
    except ValueError:pass
    else:raise AssertionError('missing SSL module accepted')
    print('[PASS] incomplete Windows runtime rejected')
    # Mock only Apple SDK command responses: verify real relocation logic and
    # framework paths with spaces. No actual Mach-O execution on Linux.
    mac=d/'mac';lib=mac/'lib';private=lib/'python3.12';ext=private/'lib-dynload';ext.mkdir(parents=True);exe=mac/'avs-python-host';exe.touch();module=ext/'_ssl.so';module.touch();dylib=lib/'libpython3.12.dylib';dylib.touch();original=d/'SDK With Spaces/Python.framework/Versions/3.12/Python';original.parent.mkdir(parents=True);original.touch()
    install_name=str(original);deps={str(exe):[install_name],str(module):[install_name,'/usr/lib/libSystem.B.dylib']};commands=[]
    def fake_output(*args):
        p=args[-1]
        if '-D' in args:return p+':\n'+install_name
        assert '-L' in args
        return p+':\n'+'\n'.join('  '+n+' (compatibility version 3.12.0, current version 3.12.0)' for n in deps[p])
    def fake_run(args,**kw):
        commands.append(args)
        if '-change' in args:
            _,_,old,new,target=args;deps[target]=[new if x==old else x for x in deps[target]]
    with patch.object(installer,'mac_tool',fake_output),patch.object(installer.subprocess,'run',fake_run):installer.relocate_macos(mac,original,private,exe,'3.12')
    assert deps[str(exe)]==['@loader_path/lib/libpython3.12.dylib'] and deps[str(module)][0]=='@loader_path/../../libpython3.12.dylib'
    assert any(x[1:4]==['-id','@rpath/libpython3.12.dylib',str(dylib)] for x in commands)
    assert sum(x[0]=='/usr/bin/codesign' for x in commands)==3
    print('[PASS] macOS relocation command contract: framework install name, extension paths, ad-hoc signatures (mock tools)')
    # Test actual target host on any supported desktop with matching SDK.
    cc='unused' if sys.platform=='win32' else shutil.which('cc')
    if sys.platform not in ('win32','darwin','linux') or not cc or subprocess.run([sys.executable,'-I','-S','-B',str(a/'install.py'),'--sdk']).returncode!=0:
        print('[SKIP] matching native desktop CPython SDK unavailable');sys.exit(0)
    root=d/'実環境 with spaces';subprocess.run([sys.executable,'-I','-S','-B',str(a/'install.py'),str(root),cc,str(a)],check=True)
    home=root/'installed';receipt=json.loads((home/'receipt.json').read_text());assert receipt['platform']==sys.platform
    assert receipt['host_kind']==('windows' if sys.platform=='win32' else 'native')
    assert all(installer.digest(home/n)==h for n,h in receipt['files'].items())
    assert installer.probe(home,receipt['minor'])['resolver']
    print('[PASS] actual local target install, version/ABI/paths and all receipt hashes:',sys.platform)
    graph={'1':{'class_type':'EmptyImage','inputs':{'width':7,'height':3,'batch_size':1,'color':0x102030}},'2':{'class_type':'ImageInvert','inputs':{'image':['1',0]}},'3':{'class_type':'SaveImage','inputs':{'images':['2',0],'filename_prefix':'日本語'}}}
    request=json.dumps({'op':'builtin','workflow':graph},ensure_ascii=False)
    expected=installer.run(home,'execution',request);assert expected['ok'] and expected['executed'] and expected['outputs'][0]['rgb']==0xefdfcf
    # On non-Windows, run the exact Windows entry script against the real
    # private stdlib, supplying the ._pth equivalent explicitly in this test.
    if sys.platform!='win32':
        for n in ('windows_host.py','probe.py','workflow.py','workflow_extension.py'):shutil.copyfile(a/n,home/n)
        std=home/'lib'/('python'+receipt['minor']);paths=[str(std),str(std/'lib-dynload')]
        boot='import sys; sys.path[:]= '+repr(paths)+'; import runpy; sys.argv=sys.argv[1:]; runpy.run_path(sys.argv[0],run_name="__main__")'
        def entry(mode,raw):
            return subprocess.run([sys.executable,'-I','-S','-B','-c',boot,str(home/'windows_host.py'),mode],input=raw,capture_output=True,timeout=30,env=installer.host_environment())
        p=entry('probe',b'{}');assert p.returncode==0,p.stderr;assert json.loads(p.stdout)['paths']==paths
        p=entry('execution',request.encode());assert p.returncode==0,p.stderr;assert json.loads(p.stdout)==expected
        assert entry('invalid',b'{}').returncode==2 and entry('execution',b'{}\0').returncode==4
        print('[PASS] actual Windows entry script under local isolated CPython: probe, Unicode JSON, exact PNG, invalid mode/NUL rejection (not Windows binary)')
    else:print('[PASS] real private Windows CPython execution and PNG')
