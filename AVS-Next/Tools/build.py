#!/usr/bin/env python3
"""Universal Manager 3.51-compatible isolated 5-target builder."""
import argparse,os,pathlib,platform,shutil,subprocess,sys,json,uuid,hashlib,importlib.util
from types import SimpleNamespace
from concurrent.futures import ThreadPoolExecutor
import threading
ROOT=pathlib.Path(__file__).resolve().parents[1]
OS_HOST={'Windows':'windows','Linux':'linux','Darwin':'macos'}
TARGETS={'windows':'Windows','linux':'Linux','android':'Android','macos':'macOS','ios':'iOS'}
# Manager imports this module directly, so sibling imports must be resolved explicitly.
if str(ROOT/'Tools') not in sys.path:sys.path.insert(0,str(ROOT/'Tools'))

def executable(name):
    p=shutil.which(name)
    if not p:raise RuntimeError(f'{name} missing; use Universal Manager SDK preparation')
    return p

def run(*args,cwd=ROOT):
    args=list(map(str,args));print('>',subprocess.list2cmdline(args),flush=True)
    if os.name=='nt' and args[0].lower().endswith(('.bat','.cmd')):
        # Argument literals (including spaces) passed to a PowerShell command, not a script file.
        quote=lambda s:"'"+s.replace("'","''")+"'"
        script="$ErrorActionPreference='Stop'; & "+' '.join(map(quote,args))+"; if ($null -eq $LASTEXITCODE) {exit 1}; exit $LASTEXITCODE"
        args=[executable('pwsh'),'-NoProfile','-NonInteractive','-Command',script]
    subprocess.run(args,cwd=cwd,check=True)

def adapter_info(target):
    folder=ROOT/'Adapters'/TARGETS[target];spec=json.loads((folder/'adapter.json').read_text(encoding='utf8'))
    if spec['schema']!=1 or spec['target']!=target or spec['abi']!=1:raise RuntimeError('Invalid adapter contract: '+target)
    return folder,spec

def load_adapter(target):
    folder,spec=adapter_info(target)
    modspec=importlib.util.spec_from_file_location('avs_'+target,folder/'build_adapter.py');mod=importlib.util.module_from_spec(modspec)
    # Never emit bytecode into canonical source.
    prior=sys.dont_write_bytecode;sys.dont_write_bytecode=True
    for name in ('adapter_support','mobile_openutau315','openutau_cache316','openutau_aot317','mobile_openutau311','android_openutau313','ios_openutau312'):
        sys.modules.pop(name,None)
    # Multiple builds from different source snapshots can share one Manager process.
    sys.path.insert(0,str(ROOT/'Tools'))
    try:modspec.loader.exec_module(mod)
    finally:
        sys.path.remove(str(ROOT/'Tools'));sys.dont_write_bytecode=prior
    return folder,spec,mod

def verify_shader_inputs(source, app):
    """Check the canonical Flutter shader directory and declared shader entries.

    The AVS pubspec uses a block list of project-relative shader paths. Reject
    unsupported declarations instead of silently compiling a partial runner.
    """
    import re
    from pathlib import PurePosixPath
    declared = []
    inside = False
    for line in (source/'pubspec.yaml').read_text(encoding='utf8').splitlines():
        if not line.strip() or line.lstrip().startswith('#'):
            continue
        if re.fullmatch(r'  shaders:\s*(?:#.*)?', line):
            inside = True
            continue
        if not inside:
            continue
        if not line.startswith('    '):
            inside = False
            continue
        match = re.fullmatch(r'    -\s+([A-Za-z0-9_./-]+)\s*(?:#.*)?', line)
        if not match:
            raise ValueError('Unsupported Flutter shader declaration: '+line)
        name = match.group(1)
        rel = PurePosixPath(name)
        if rel.is_absolute() or '..' in rel.parts or not name.startswith('shaders/'):
            raise ValueError('Unsafe Flutter shader declaration: '+name)
        declared.append(name)
    for name in declared:
        if not (source/name).is_file():
            raise ValueError('Missing canonical Flutter shader: '+name)
    expected = {q.relative_to(source).as_posix():q for q in (source/'shaders').rglob('*') if q.is_file()}
    actual = {q.relative_to(app).as_posix():q for q in (app/'shaders').rglob('*') if q.is_file()}
    if expected.keys() != actual.keys():
        raise ValueError('Flutter shader staging inventory mismatch')
    for name,q in expected.items():
        if q.read_bytes() != actual[name].read_bytes():
            raise ValueError('Flutter shader staging hash mismatch: '+name)
    return len(expected)

def stage_gui(source,app,folder):
    # Catalog validation is shared by desktop, mobile, and Apple staging.
    from gui_l10n import generate as validate_gui_catalog
    validate_gui_catalog(source/'Flutter',check=True,strict=True)
    for name in ('lib','test','assets'):
        shutil.rmtree(app/name,ignore_errors=True);shutil.copytree(source/'Flutter'/name,app/name)
    shutil.rmtree(app/'shaders',ignore_errors=True)
    if (source/'Flutter/shaders').is_dir():shutil.copytree(source/'Flutter/shaders',app/'shaders')
    for name in ('pubspec.yaml','analysis_options.yaml'):shutil.copy2(source/'Flutter'/name,app/name)
    verify_shader_inputs(source/'Flutter',app)
    shutil.copy2(folder/'native_library.dart',app/'lib/platform/native_library.dart')
    # Common GUI files must be byte-identical, except the one platform binding.
    for p in (source/'Flutter/lib').rglob('*.dart'):
        rel=p.relative_to(source/'Flutter')
        if rel.as_posix()!='lib/platform/native_library.dart' and p.read_bytes()!=(app/rel).read_bytes():raise RuntimeError('Common GUI drift: '+str(rel))

def build(target,mode):
    sys.modules.pop('build_speed',None)
    sys.modules.pop('build_preflight',None)
    sys.path.insert(0,str(ROOT/'Tools'))
    try:
        import build_speed as speed
        import build_preflight as readiness
    finally:sys.path.pop(0)
    # The isolated per-job work directory exists before checks so blockers
    # still get a timing/readiness receipt rather than an ambiguous success.
    work=ROOT.parent/'BuildWork'/f'{target}-{uuid.uuid4().hex[:12]}'
    work.mkdir(parents=True);core=work/'Core';app=work/'app'
    previous=os.environ.get('CARGO_TARGET_DIR')
    timers=speed.Timings(work/'build-timing.json')
    notes={'target':target,'sourceManifestSha256':speed.digest(ROOT/'NEXT-MANIFEST.json'),'buildStatus':'STOP'}
    try:
        timers.run('Cross-platform adapter contract',lambda:readiness.source_contracts(ROOT))
        host=OS_HOST.get(platform.system(),'unknown')
        route=readiness.route(target,host)
        report=work/'build-preflight.json'
        # Show the correct Manager route without resolving any wrong-host SDK.
        if route!='native':timers.run('Build readiness',lambda:readiness.admit(target,work,report))
        folder,spec,adapter=load_adapter(target)
        play=(target=='android' and adapter.play_delivery().enabled())
        if play:
            adapter.play_delivery().package_id()
            adapter.play_delivery().bundletool_jar()
            if mode!='build':raise ValueError('Play delivery is a build-only Android AAB route')
        def report_stop(code,exc):
            # Preserve the concrete tool error, but never leave an earlier
            # misleading READY receipt when a selected dependency fails.
            try:readiness.admit(target,work,report,prior_failure=(code,exc))
            except (readiness.PreflightError,OSError):pass
        if target=='android' and hasattr(adapter,'configure_toolchain'):
            try:timers.run('Android SDK and NDK selection',adapter.configure_toolchain)
            except Exception as exc:
                report_stop('android-sdk-admission',exc)
                raise
        timers.run('Build readiness',lambda:readiness.admit(target,work,report))
        try:
            flutter,cargo,rustup,rustc=timers.run('Tool executables',lambda:tuple(
                executable(name) for name in ('flutter','cargo','rustup','rustc')))
        except RuntimeError as exc:
            report_stop('core-toolchain',exc)
            raise
        shutil.copytree(ROOT/'Core',core)
        # Flutter gates read ../Tests regardless of the Rust cache hit/miss.
        # Stage once before either worker: standalone Cargo can reuse this tree.
        timers.run('Shared test fixture staging',lambda:speed.stage_test_fixtures(ROOT,work))
        os.environ['CARGO_TARGET_DIR']=str(core/'target')
        ctx=SimpleNamespace(source=ROOT,work=work,core=core,app=app,target=target,flutter=flutter,cargo=cargo,rustup=rustup,run=run,executable=executable)
        jobs=speed.budget()
        notes.update(cargoJobs=jobs.cargo,flutterConcurrency=jobs.flutter,overlapPreparation=jobs.overlap)
        print(f'[BUILD PLAN] Cargo jobs {jobs.cargo}; Flutter concurrency {jobs.flutter}; independent staging '+('parallel' if jobs.overlap else 'serial'),flush=True)
        try:cache=speed.build_cache_root(ROOT)
        except (OSError,ValueError,speed.CacheError) as exc:
            print('[WARN] Using isolated build without cache: '+str(exc),flush=True);cache=None
        timers.run('SDK versions',lambda:(run(flutter,'--version'),run(cargo,'--version')))
        try:timers.run('Flutter doctor',lambda:run(flutter,'doctor','-v'))
        except subprocess.CalledProcessError:print('[INFO] Doctor reports issues; selected target build is final gate.',flush=True)
        failures=[];failures_lock=threading.Lock()
        def gate(label,fn):
            try:timers.run(label,fn);return True
            except Exception as e:
                message=label+': '+str(e)
                with failures_lock:failures.append(message)
                print('[DIAGNOSTIC] '+message,flush=True);return False
        def rust():
            native=speed.host_rust(ROOT,work,cargo,rustc,target,cache,jobs.cargo,gate,notes)
            if native:gate('Native smoke',lambda:run(sys.executable,'-B',ROOT/'Tests/native_smoke.py','--core',core,cwd=work))
            return native
        def gui():
            run(flutter,'create','--no-pub','--platforms='+target,'--project-name','avs_next','--org','org.articlevideo.next',app,cwd=work)
            stage_gui(ROOT,app,folder)
        if jobs.overlap:
            # The two tasks share no output directories and Rust uses a
            # private subprocess environment. No adapter setup on these threads.
            with ThreadPoolExecutor(max_workers=1,thread_name_prefix='avs-rust') as pool:
                future=pool.submit(rust)
                staged=gate('Flutter runner/Common staging',gui)
                native=future.result()
        else:
            native=rust()
            staged=gate('Flutter runner/Common staging',gui)
        if staged:
            if native:gate('Adapter prepare',lambda:adapter.prepare(ctx))
            if gate('Flutter dependencies',lambda:speed.flutter_pub(flutter,app,target,cache,run,notes)):
                gate('Flutter analyzer',lambda:run(flutter,'analyze','--no-pub','--no-fatal-infos',cwd=app))
                gate('Flutter tests',lambda:run(flutter,'test','--no-pub','--concurrency='+str(jobs.flutter),cwd=app))
        if failures:
            (work/'gate-failures.json').write_text(json.dumps(failures,ensure_ascii=False,indent=2),encoding='utf8')
            raise RuntimeError('Build gates failed: '+' | '.join(failures))
        timers.run('Platform build',lambda:adapter.build(ctx));artifact=timers.run('Platform artifact verification',lambda:adapter.verify(ctx))
        record={'target':target,'source_manifest_sha256':hashlib.sha256((ROOT/'NEXT-MANIFEST.json').read_bytes()).hexdigest(),'artifact':str(artifact.relative_to(work)),'runtimeVerified':False}
        report=work/'openutau315-build.json'
        if target in ('android','ios') and report.is_file():
            voice=json.loads(report.read_text(encoding='utf8'))
            if voice.get('target')!=target or voice.get('runtimeVerified') is not False or voice.get('status') not in ('not-bundled','candidate-verified-not-runtime-tested'):raise RuntimeError('OpenUtau build record not final')
            record['openutau']=dict(voice,packaged=voice['status']=='candidate-verified-not-runtime-tested')
        torch_report=work/'torch499-build.json'
        if target=='android' and torch_report.is_file():
            torch=json.loads(torch_report.read_text(encoding='utf8'))
            if torch.get('runtimeVerified') is not False or type(torch.get('packaged')) is not bool:raise RuntimeError('Invalid torch build report')
            record['torch']=torch
        if target=='ios':
            python_report=work/'PythonBundle.json'
            if python_report.is_file():
                torch=json.loads(python_report.read_text(encoding='utf8')).get('torch503')
                if torch is not None:
                    if torch.get('target')!='ios' or torch.get('runtimeVerified') is not False or torch.get('signed') is not False or type(torch.get('packaged')) is not bool:raise RuntimeError('Invalid iOS torch build report')
                    record['torch']=torch
        if mode != 'run':
            # An unpacked app remains a launch candidate even if a package tool or
            # Apple signature is unavailable. The status never promotes that app.
            from distribution_package import create
            release=json.loads((ROOT/'NEXT-RELEASE.json').read_text(encoding='utf8'))
            distribution=work/'Distribution'
            if play:
                from play_candidate_receipt import publish_local_bundle
                packed=timers.run('Play bundle local packaging',lambda:publish_local_bundle(artifact,distribution,release['version']))
            else:
                packed=timers.run('Distribution packaging',lambda:create(target,artifact,distribution,release['version'],unsigned_ios_development=(target=='ios' and os.environ.get('AVS_NEXT_UNSIGNED_IPA')=='1')))
            if 'path' in packed:
                packed['path']=str((distribution/packed['path']).relative_to(work))
            # The installed Manager's normal distribution receipt is APK-only.
            record['playBundle' if play else 'distribution']=packed
            if play:print('[PLAY LOCAL CANDIDATE]',distribution/Path(packed['path']).name,flush=True)
            print('[DISTRIBUTION]',packed['format'],packed['status'],
                  packed.get('path',packed.get('reason','')),flush=True)
        (work/'candidate.json').write_text(json.dumps(record,indent=2),encoding='utf8')
        notes['buildStatus']='BUILD_CANDIDATE'
        print('[BUILD CANDIDATE]',artifact,flush=True)
        if mode=='run':
            if target not in ('windows','linux','macos'):raise RuntimeError('Run mode desktop only')
            run(*(['open',artifact] if target=='macos' else [artifact]),cwd=artifact.parent)
    finally:
        try:timers.write(notes)
        except (OSError,ValueError,speed.CacheError) as exc:print('[WARN] Build timing report was not written: '+str(exc),flush=True)
        if previous is None:os.environ.pop('CARGO_TARGET_DIR',None)
        else:os.environ['CARGO_TARGET_DIR']=previous

def stage_apple_cross729(target,destination):
    """Create canonical Runner and native-source staging on any host.

    No fake XCFramework, Flutter AOT output, signing or artifact record.
    The resulting workspace is not an IPA or application build.
    """
    if target not in ('ios','macos'):raise RuntimeError('Apple staging requires ios or macos')
    from build_preflight import source_contracts
    source_contracts(ROOT)
    folder,_,adapter=load_adapter(target)
    work=destination.resolve()
    if work.exists() or ROOT==work or ROOT in work.parents:raise RuntimeError('Use a new staging directory outside canonical Source')
    flutter=executable('flutter')
    work.mkdir(parents=True);app=work/'app';core=work/'Core'
    # The isolated workspace contains only public canonical source, never
    # signing keys, provisioning profiles, SDKs or user projects.
    shutil.copytree(ROOT/'Core',core)
    run(flutter,'create','--no-pub','--platforms='+target,'--project-name','avs_next','--org','org.articlevideo.next',app,cwd=work)
    stage_gui(ROOT,app,folder)
    from adapter_support import stage_apple_runner729
    ctx=SimpleNamespace(source=ROOT,work=work,app=app)
    stage_apple_runner729(ctx,target)
    tracker=adapter.load_bundle("niji_ios705").prepare(ctx) if target=="ios" else False
    shutil.copytree(folder,work/'TargetAdapter')
    record={'schema':1,'target':target,'status':'runner-and-source-staged-not-built','source_manifest_sha256':hashlib.sha256((ROOT/'NEXT-MANIFEST.json').read_bytes()).hexdigest(),'runtimeVerified':False,'signed':False,'trackerStaged':tracker,'remaining':['Apple SDK / Rust static target','XCFramework','native dependencies including MediaPipe for iOS','Flutter engine and AOT','link','sign','artifact verification']}
    (work/'apple-cross729.json').write_text(json.dumps(record,indent=2),encoding='utf8')
    return record

def main():
    p=argparse.ArgumentParser();p.add_argument('target',choices=TARGETS);p.add_argument('--run',action='store_true');p.add_argument('--prepare-mobile-openutau',type=pathlib.Path,metavar='DESTINATION');p.add_argument('--stage-apple-cross',type=pathlib.Path,metavar='DESTINATION');a=p.parse_args()
    if a.stage_apple_cross:
        if a.run or a.prepare_mobile_openutau or a.target not in ('ios','macos'):p.error('Apple staging requires ios/macos and no other mode')
        try:print(json.dumps(stage_apple_cross729(a.target,a.stage_apple_cross),indent=2));return 0
        except (RuntimeError,ValueError,OSError,subprocess.SubprocessError) as e:print('[STOP]',e,file=sys.stderr);return 1
    if a.prepare_mobile_openutau:
        if a.run or a.target not in ('android','ios'):p.error('Mobile OpenUtau preparation requires android/ios and cannot run the app')
        import mobile_openutau311
        try:print(json.dumps(mobile_openutau311.prepare(a.target,a.prepare_mobile_openutau),indent=2));return 0
        except (RuntimeError,ValueError,OSError,subprocess.SubprocessError) as e:print('[STOP]',e,file=sys.stderr);return 1
    try:build(a.target,'run' if a.run else 'build')
    except (RuntimeError,subprocess.CalledProcessError,OSError) as e:print('[STOP]',e,file=sys.stderr);return 1
    return 0
if __name__=='__main__':sys.exit(main())
