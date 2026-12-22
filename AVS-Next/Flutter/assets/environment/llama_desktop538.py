"""Verified desktop GPU worker built from the same pinned LLM source as mobile."""
import hashlib,json,os,pathlib,runpy,shutil,subprocess,tempfile,time,re,sys
HERE=pathlib.Path(__file__).resolve().parent
M=runpy.run_path(str(HERE/'runtime_install.py'))
A=runpy.run_path(str(HERE/'aivis_install.py'))
COMMIT='a7a98e0fffed794396b3fbad4dcdbbc184963645'
ASSETS=('CMakeLists.txt','worker.cpp','AvsAiE10.cpp','AvsLlamaUtf8800.h','AvsLlamaChat801.h')
def allowed(rid,backend):
    return backend in ({'cuda','vulkan'} if rid in ('win-x64','linux-x64') else {'vulkan'} if rid=='linux-arm64' else {'metal'} if rid in ('osx-arm64',) else set())
def profile(root,rid,backend):
    if not allowed(rid,backend):raise ValueError('Unsupported LLM GPU profile')
    h=hashlib.sha256()
    for n in ASSETS:h.update(n.encode()+b'\0'+(HERE/'llama_proof'/n).read_bytes())
    for n in ('AvsMetalWorker553.h','AvsMetalIdentity549.mm','AvsVulkanWorker553.h'):
        h.update(n.encode()+b'\0'+(HERE/'gpu_identity553'/n).read_bytes())
    identity=COMMIT+'-538-'+backend+'-'+h.hexdigest()
    return root/identity,identity,'avs-llama-proof.exe' if rid=='win-x64' else 'avs-llama-proof'
def checked(stop):
    if stop.is_set():raise RuntimeError('LLM cancelled')
def command(args,stop,timeout,env=None,cwd=None):
    checked(stop)
    with tempfile.TemporaryFile() as log:
        proc=subprocess.Popen(list(map(str,args)),cwd=cwd,env=env,stdin=subprocess.DEVNULL,stdout=log,stderr=subprocess.STDOUT,**({'creationflags':subprocess.CREATE_NEW_PROCESS_GROUP} if os.name=='nt' else {'start_new_session':True}))
        try:
            end=time.monotonic()+timeout
            while proc.poll() is None:
                if stop.wait(.1):raise RuntimeError('LLM cancelled')
                if time.monotonic()>end:raise TimeoutError('LLM command timeout')
            log.seek(0,2);log.seek(max(0,log.tell()-16384));out=log.read().decode('utf8','replace')
            checked(stop)
            if proc.returncode:raise RuntimeError('LLM command failed: '+out)
            return out
        finally:A['kill_owned'](proc)
def verify(root,rid,backend,*,identity_out=False):
    target,identity,name=profile(root,rid,backend)
    if not target.exists() and not target.is_symlink():
        previous797=COMMIT+"-538-"+backend+"-"+"c1d781a392b60203a8768ffdfc24f2d39e301bfcebe7e2830ebba4bc3d93e1aa"
        previous=COMMIT+"-538-"+backend+"-"+"2ef7593f62a16e7ecf446d7ba55582195f8ed5bea58449c88e9b7fe9367d9d88"
        if not ((root/previous).exists() or (root/previous).is_symlink()):previous=previous797
        previous800=COMMIT+"-538-"+backend+"-"+ "c8f0298a45910daf54ce59726dbd61c6bbbdf6013ed93505594b009911aa4465"
        if (root/previous800).exists() or (root/previous800).is_symlink():previous=previous800
        if (root/previous).exists() or (root/previous).is_symlink():
            target,identity=root/previous,previous
    if target.is_symlink():raise ValueError('LLM runtime link')
    exe=M['verify'](target,identity,name)
    return (exe,identity) if identity_out else exe
def prepare(root,rid,backend,stop):
    target,identity,name=profile(root,rid,backend)
    if target.is_symlink():raise ValueError('LLM runtime link')
    if target.exists():
        try:return verify(root,rid,backend)
        except (OSError,ValueError,KeyError,TypeError):print('Repair LLM GPU runtime; retaining previous files',flush=True)
    root.mkdir(parents=True,exist_ok=True)
    git,cmake=M['build_tool']('git'),M['build_tool']('cmake')
    env={k:v for k,v in os.environ.items() if not k.startswith('GIT_') and k not in ('CMAKE_PREFIX_PATH','CMAKE_TOOLCHAIN_FILE')}
    env.update(GIT_CONFIG_NOSYSTEM='1',GIT_CONFIG_GLOBAL=os.devnull,GIT_TERMINAL_PROMPT='0')
    with tempfile.TemporaryDirectory(prefix='.llama-proof-',dir=root) as tmp:
        w=pathlib.Path(tmp);src=w/'src';src.mkdir();build=w/'build';stage=w/'content';stage.mkdir()
        g=[git,'-c','core.hooksPath='+os.devnull,'-c','protocol.file.allow=never','-c','http.followRedirects=false']
        print('Cloning fixed LLM GPU source',flush=True)
        command(g+['init'],stop,30,env,src)
        command(g+['fetch','--depth=1','--no-tags','https://github.com/ggml-org/llama.cpp.git',COMMIT],stop,600,env,src)
        command(g+['checkout','--detach','FETCH_HEAD'],stop,60,env,src)
        if command(g+['rev-parse','HEAD'],stop,30,env,src).strip()!=COMMIT:raise ValueError('LLM commit mismatch')
        args=[cmake,'-S',HERE/'llama_proof','-B',build,'-DCMAKE_BUILD_TYPE=Release','-DAVS_LLAMA_SOURCE='+str(src),'-DAVS_BACKEND='+backend]
        if rid=='win-x64':args+=['-G','Visual Studio 17 2022','-A','x64']
        else:args+=['-DCMAKE_C_COMPILER='+M['build_tool']('cc'),'-DCMAKE_CXX_COMPILER='+M['build_tool']('c++')]
        if backend=='vulkan':
            shader=pathlib.Path(M['build_tool']('glslc'));args+=['-DVulkan_GLSLC_EXECUTABLE='+str(shader)]
            if rid=='win-x64':
                sdk=shader.parent.parent;args+=['-DVulkan_INCLUDE_DIR='+str(sdk/'Include'),'-DVulkan_LIBRARY='+str(sdk/'Lib/vulkan-1.lib')]
        if backend=='cuda':
            nvcc=pathlib.Path(M['build_tool']('nvcc'));sdk=nvcc.parent.parent
            if rid=='linux-x64':sdk,nvcc=M['linux_cuda_toolkit543'](nvcc,lambda p:command([p,'--version'],stop,30,env))
            args+=['-DCUDAToolkit_ROOT='+str(sdk),'-DCMAKE_CUDA_ARCHITECTURES=native']
            if rid=='win-x64':args+=['-T','cuda='+str(sdk)]
            else:args+=['-DCMAKE_CUDA_COMPILER='+str(nvcc)]
            env['PATH']=str(nvcc.parent)+os.pathsep+env.get('PATH','')
        print('Building LLM '+backend,flush=True)
        command(args,stop,300,env);command([cmake,'--build',build,'--config','Release','--target','avs-llama-proof','--parallel',str(min(4,os.cpu_count() or 1))],stop,3600,env)
        exe=stage/name;shutil.copy2(M['unique'](build,name),exe);exe.chmod(0o700)
        if backend=='cuda' and rid=='win-x64':
            selected=M['stage_windows_cuda798'](exe,sdk)
            print('Verified CUDA x64 DLLs: '+', '.join(selected),flush=True)
            system=pathlib.Path(os.environ.get('SystemRoot','C:/Windows'))
            env={**env,'PATH':os.pathsep.join((str(stage),str(system/'System32'),str(system)))}
        command([exe,'--help'],stop,30,env,stage);checked(stop)
        candidate=w/'verified';M['publish'](stage,candidate,identity,exe);M['verify'](candidate,identity,name)
        checked(stop)
        backup=None
        if target.exists():
            import uuid
            backup=root/('.llama-proof-recovery-'+uuid.uuid4().hex);target.rename(backup)
        try:candidate.rename(target)
        except OSError:
            if backup is not None and not target.exists():backup.rename(target)
            raise
    return verify(root,rid,backend)

def infer(exe,model,request,job,stop,*,heartbeat=None,probe=False,device_index=-1,cuda_uuid=None,metal_identity=None,retain_metal_receipt=False,vulkan_identity=None,retain_vulkan_receipt=False):
    limit=request['max_tokens'];messages=request['messages']
    if type(limit) is not int or not 1<=limit<=4096 or [m['role'] for m in messages]!=['system','user']:raise ValueError('Proof LLM supports 16384 context / 4096 output tokens')
    if any(not isinstance(m['content'],str) or '\x00' in m['content'] for m in messages) or sum(len(m['content'].encode('utf8')) for m in messages)>262144:raise ValueError('Invalid proof prompt or prompt exceeds byte budget')
    for name,message in zip(('proof-system','proof-prompt'),messages):
        text=message['content']
        if not isinstance(text,str) or '\x00' in text:raise ValueError('Invalid proof prompt')
        with (job/name).open('x',encoding='utf8') as f:f.write(text)
    receipt=job/'metal-identity553.txt';keep_receipt=False
    vreceipt=job/'vulkan-identity553.txt';keep_vreceipt=False
    if vreceipt.exists() or vreceipt.is_symlink():raise ValueError('Stale Vulkan receipt')
    if receipt.exists() or receipt.is_symlink():raise ValueError('Stale Metal receipt')
    output=job/'proof-text';cancel=job/'proof-cancel'
    if output.exists() or output.is_symlink() or cancel.exists() or cancel.is_symlink():raise ValueError('Stale proof job')
    checked(stop);env=M['gpu_env553'](device_index,cuda_uuid,metal_identity,vulkan_identity);env.pop('AVS_LLAMA_OWNER_HEARTBEAT',None)
    owner=job/'proof-owner'
    with owner.open('x'):pass
    env['AVS_LLAMA_OWNER_HEARTBEAT']=str(owner)
    # DLL resolution follows the verified executable directory. No shell.
    with (job/'proof.log').open('xb') as log:
        p=subprocess.Popen([str(exe),str(model),str(limit)],cwd=job,env=env,stdin=subprocess.DEVNULL,stdout=log,stderr=subprocess.STDOUT,**({'creationflags':subprocess.CREATE_NEW_PROCESS_GROUP} if os.name=='nt' else {'start_new_session':True}))
        try:
            deadline=time.monotonic()+900
            while p.poll() is None:
                owner.touch()
                if heartbeat is not None and (not heartbeat.is_file() or time.time()-heartbeat.stat().st_mtime>45):raise RuntimeError('LLM session lost')
                if stop.wait(.1):
                    cancel.touch()
                    try:p.wait(timeout=10)
                    except subprocess.TimeoutExpired:pass
                    raise RuntimeError('LLM proof cancelled')
                if time.monotonic()>deadline:raise TimeoutError('LLM proof timeout')
            checked(stop)
            if p.returncode not in ((0,4) if probe else (0,)):raise RuntimeError('LLM graph proof failed or output truncated: '+str(p.returncode))
            if output.is_symlink() or not output.is_file() or not 0<output.stat().st_size<=196608:raise ValueError('Missing proof output')
            text=output.read_text(encoding='utf8')
            if not text.strip() or len(text)>48000:raise ValueError('Invalid proof text')
            if cuda_uuid is not None:M['require_cuda_uuid552'](cuda_uuid)
            if metal_identity is not None:M['metal_receipt553'](job,metal_identity);keep_receipt=retain_metal_receipt or metal_identity=='select'
            if vulkan_identity is not None:M['vulkan_receipt553'](job,vulkan_identity);keep_vreceipt=retain_vulkan_receipt or vulkan_identity.startswith('select:')
            return {'choices':[{'message':{'content':text},'finish_reason':'stop' if p.returncode==0 else 'length'}]}
        finally:
            A['kill_owned'](p);output.unlink(missing_ok=True);owner.unlink(missing_ok=True)
            if not keep_receipt:receipt.unlink(missing_ok=True)
            if not keep_vreceipt:vreceipt.unlink(missing_ok=True)

def admission(root,rid,backend,sha):
    exe,identity=verify(root,rid,backend,identity_out=True)
    record=root/('proof538-'+backend+'.json')
    if record.is_symlink() or not record.is_file() or record.stat().st_size>4096:raise ValueError('Run LLM GPU graph proof setup first')
    expected={'identity':identity,'model_sha':sha,'executable_sha':M['digest'](exe)}
    if json.loads(record.read_text(encoding='utf8'))!=expected:raise ValueError('Proof profile changed; repeat setup')
    return exe
