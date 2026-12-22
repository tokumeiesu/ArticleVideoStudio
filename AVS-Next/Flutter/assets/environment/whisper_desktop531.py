"""Verified desktop GPU worker built from the same pinned Whisper source as mobile."""
import hashlib,json,os,pathlib,runpy,shutil,subprocess,tempfile,time,re
HERE=pathlib.Path(__file__).resolve().parent
M=runpy.run_path(str(HERE/'runtime_install.py'))
A=runpy.run_path(str(HERE/'aivis_install.py'))
COMMIT=M['WHISPER_COMMIT']
LEGACY_COMMIT='a8d002cfd879315632a579e73f0148d06959de36'
ASSETS=('CMakeLists.txt','worker.cpp','AvsWhisperJob272.cpp','AvsWhisperGpu530.cpp','AvsWhisperProof530.inc')
def allowed(rid,backend):
    return backend in ({'cuda','vulkan'} if rid in ('win-x64','linux-x64') else {'vulkan'} if rid=='linux-arm64' else {'metal'} if rid in ('osx-x64','osx-arm64') else set())
def profile(root,rid,backend,legacy=False):
    if not allowed(rid,backend):raise ValueError('Unsupported Whisper GPU profile')
    h=hashlib.sha256()
    for n in ASSETS:h.update(n.encode()+b'\0'+(HERE/'whisper'/n).read_bytes())
    for n in ('AvsMetalWorker553.h','AvsMetalIdentity549.mm'):
        h.update(n.encode()+b'\0'+(HERE/'gpu_identity553'/n).read_bytes())
    identity=(LEGACY_COMMIT if legacy else COMMIT)+'-531-'+backend+'-'+('5f4af7aeb2cd264c67c6af951e0154efab5f966fb04609bfff34372bd3173f5b' if legacy else h.hexdigest())
    return root/identity,identity,'avs-whisper-gpu.exe' if rid=='win-x64' else 'avs-whisper-gpu'
def checked(stop):
    if stop.is_set():raise RuntimeError('Whisper cancelled')
def command(args,stop,timeout,env=None,cwd=None):
    checked(stop)
    with tempfile.TemporaryFile() as log:
        proc=subprocess.Popen(list(map(str,args)),cwd=cwd,env=env,stdin=subprocess.DEVNULL,stdout=log,stderr=subprocess.STDOUT,**({'creationflags':subprocess.CREATE_NEW_PROCESS_GROUP} if os.name=='nt' else {'start_new_session':True}))
        try:
            end=time.monotonic()+timeout
            while proc.poll() is None:
                if stop.wait(.1):raise RuntimeError('Whisper cancelled')
                if time.monotonic()>end:raise TimeoutError('Whisper command timeout')
            log.seek(0,2);log.seek(max(0,log.tell()-16384));out=log.read().decode('utf8','replace')
            checked(stop)
            if proc.returncode:raise RuntimeError('Whisper command failed: '+out)
            return out
        finally:A['kill_owned'](proc)
def verify(root,rid,backend,*,language="auto"):
    target,identity,name=profile(root,rid,backend)
    if not target.exists() and not target.is_symlink():
        # Keep the last working backend for existing installs. Setup compiles the
        # new profile alongside it. An old receipt never attests to the new decoder.
        hashes=(
            "3e1f7f947596e4995521a50e020fb32bc72291c8a7c92c6627415acbf953a397", # 00.827
            "00c00054ad0ddfd7c047f31e7524599542fa1cb8c69b7a52cc73e61e295b89e0",
            "f667884f7c85b775954cd4e50e31fc612377bb2bc6757ab1f02a9a28eac6eb02",
        )
        for digest in hashes:
            previous=LEGACY_COMMIT+"-531-"+backend+"-"+digest
            if (root/previous).exists() or (root/previous).is_symlink():
                target,identity=root/previous,previous
                break
        else:
            prior,prior_id,prior_name=profile(root,rid,backend,legacy=True)
            if prior.exists() or prior.is_symlink():
                if language!="auto":raise ValueError("Recheck Whisper GPU in Settings to enable an explicit language")
                target,identity,name=prior,prior_id,prior_name
    if target.is_symlink():raise ValueError('Whisper runtime link')
    return M['verify'](target,identity,name)
def prepare(root,rid,backend,stop):
    target,identity,name=profile(root,rid,backend)
    if target.is_symlink():raise ValueError('Whisper runtime link')
    if target.exists():
        try:return verify(root,rid,backend)
        except (OSError,ValueError,KeyError,TypeError):print('Repair Whisper GPU runtime; retaining previous files',flush=True)
    root.mkdir(parents=True,exist_ok=True)
    git,cmake=M['build_tool']('git'),M['build_tool']('cmake')
    env={k:v for k,v in os.environ.items() if not k.startswith('GIT_') and k not in ('CMAKE_PREFIX_PATH','CMAKE_TOOLCHAIN_FILE')}
    env.update(GIT_CONFIG_NOSYSTEM='1',GIT_CONFIG_GLOBAL=os.devnull,GIT_TERMINAL_PROMPT='0')
    with tempfile.TemporaryDirectory(prefix='.whisper-gpu-',dir=root) as tmp:
        w=pathlib.Path(tmp);src=w/'src';src.mkdir();build=w/'build';stage=w/'content';stage.mkdir()
        g=[git,'-c','core.hooksPath='+os.devnull,'-c','protocol.file.allow=never','-c','http.followRedirects=false']
        print('Cloning fixed Whisper GPU source',flush=True)
        command(g+['init'],stop,30,env,src)
        command(g+['fetch','--depth=1','--no-tags','https://github.com/ggml-org/whisper.cpp.git',COMMIT],stop,600,env,src)
        command(g+['checkout','--detach','FETCH_HEAD'],stop,60,env,src)
        if command(g+['rev-parse','HEAD'],stop,30,env,src).strip()!=COMMIT:raise ValueError('Whisper commit mismatch')
        p=src/'src/whisper.cpp';shutil.copy2(HERE/'whisper/AvsWhisperProof530.inc',p.parent/'AvsWhisperProof530.inc')
        with p.open('a',encoding='utf8') as f:f.write('\n#include "AvsWhisperProof530.inc"\n')
        args=[cmake,'-S',HERE/'whisper','-B',build,'-DCMAKE_BUILD_TYPE=Release','-DAVS_WHISPER_SOURCE='+str(src),'-DAVS_BACKEND='+backend]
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
        print('Building Whisper '+backend,flush=True)
        command(args,stop,300,env);command([cmake,'--build',build,'--config','Release','--target','avs-whisper-gpu','--parallel',str(min(4,os.cpu_count() or 1))],stop,3600,env)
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
            backup=root/('.whisper-recovery-'+uuid.uuid4().hex);target.rename(backup)
        try:candidate.rename(target)
        except OSError:
            if backup is not None and not target.exists():backup.rename(target)
            raise
    return verify(root,rid,backend)
def infer(exe,model,wav,job,stop,*,heartbeat=None,device_index=-1,cuda_uuid=None,metal_identity=None,retain_metal_receipt=False,language="auto"):
    if language not in ("auto","ja","en","zh","ko","fr","es","de"):raise ValueError("Invalid Whisper language")
    receipt=job/'metal-identity553.txt';keep_receipt=False
    if receipt.exists() or receipt.is_symlink():raise ValueError('Stale Metal receipt')
    result=job/'gpu-result.json';marker=job/'gpu-cancel'
    if result.exists() or result.is_symlink() or marker.exists() or marker.is_symlink():raise ValueError('Stale GPU job')
    if wav.parent!=job or wav.name not in ('audio.wav','probe.wav'):raise ValueError('Invalid Whisper input')
    checked(stop)
    with tempfile.TemporaryDirectory(prefix='.whisper-owner-',dir=job) as owner_dir, (job/'whisper.log').open('wb') as log:
        env=M['gpu_env553'](device_index,cuda_uuid,metal_identity);env.pop('AVS_WHISPER_OWNER_HEARTBEAT',None)
        owner=pathlib.Path(owner_dir)/'heartbeat'
        owner.touch()
        env['AVS_WHISPER_OWNER_HEARTBEAT']=str(heartbeat if heartbeat is not None else owner)
        p=subprocess.Popen([str(exe),str(model),wav.name]+([language] if language!="auto" else []),cwd=job,env=env,stdin=subprocess.DEVNULL,stdout=log,stderr=subprocess.STDOUT,**({'creationflags':subprocess.CREATE_NEW_PROCESS_GROUP} if os.name=='nt' else {'start_new_session':True}))
        try:
            deadline=time.monotonic()+1800
            while p.poll() is None:
                owner.touch()
                if stop.wait(.1):
                    marker.touch();
                    try:p.wait(timeout=15)
                    except subprocess.TimeoutExpired:pass
                    raise RuntimeError('Whisper cancelled')
                if time.monotonic()>deadline:raise TimeoutError('Whisper GPU timeout')
            checked(stop)
            if p.returncode:
                with (job/'whisper.log').open('rb') as detail:
                    detail.seek(0,2);detail.seek(max(0,detail.tell()-4096));message=detail.read().decode('utf8','replace')
                raise RuntimeError('Whisper GPU proof failed: '+str(p.returncode)+' '+message)
            if result.is_symlink() or not result.is_file() or result.stat().st_size>8*1024**2:raise ValueError('Missing GPU transcript')
            data=json.loads(result.read_text(encoding='utf8'))
            if not isinstance(data,dict) or not isinstance(data.get('segments'),list):raise ValueError('GPU transcript format')
            if cuda_uuid is not None:M['require_cuda_uuid552'](cuda_uuid)
            if metal_identity is not None:M['metal_receipt553'](job,metal_identity);keep_receipt=retain_metal_receipt or metal_identity=='select'
            return data
        finally:
            A['kill_owned'](p);result.unlink(missing_ok=True)
            if not keep_receipt:receipt.unlink(missing_ok=True)
