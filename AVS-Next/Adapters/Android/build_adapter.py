import zipfile
import os, re, shutil, sys, importlib.util
from pathlib import Path
import xml.etree.ElementTree as ET

def enable_local_speech(app):
    manifest=app/'android/app/src/main/AndroidManifest.xml'
    ns='http://schemas.android.com/apk/res/android';ET.register_namespace('android',ns);a='{'+ns+'}'
    tree=ET.parse(manifest);root=tree.getroot();application=root.find('application')
    if application is None:raise RuntimeError('Android application manifest missing')
    if not any(x.get(a+'name')=='android.permission.INTERNET' for x in root.findall('uses-permission')):root.insert(0,ET.Element('uses-permission',{a+'name':'android.permission.INTERNET'}))
    if not any(x.get(a+'name')=='android.permission.RECORD_AUDIO' for x in root.findall('uses-permission')):root.insert(0,ET.Element('uses-permission',{a+'name':'android.permission.RECORD_AUDIO'}))
    if application.get(a+'networkSecurityConfig') not in (None,'@xml/avs_local_network'):raise RuntimeError('Unexpected network security configuration')
    application.set(a+'networkSecurityConfig','@xml/avs_local_network')
    policy=[x for x in application.findall('meta-data') if x.get(a+'name')=='io.flutter.network-policy']
    if len(policy)>1 or (policy and policy[0].get(a+'resource')!='@xml/avs_local_network'):raise RuntimeError('Unexpected Flutter network policy')
    if not policy:ET.SubElement(application,'meta-data',{a+'name':'io.flutter.network-policy',a+'resource':'@xml/avs_local_network'})
    for permission in ('android.permission.FOREGROUND_SERVICE','android.permission.FOREGROUND_SERVICE_MEDIA_PROJECTION','android.permission.CAMERA'):
        if not any(x.get(a+'name')==permission for x in root.findall('uses-permission')):root.insert(0,ET.Element('uses-permission',{a+'name':permission}))
    # Camera is optional; AVS still installs on camera-less devices.
    for feature in ('android.hardware.camera','android.hardware.camera.autofocus','android.hardware.camera.front'):
        if not any(x.get(a+'name')==feature for x in root.findall('uses-feature')):root.insert(0,ET.Element('uses-feature',{a+'name':feature,a+'required':'false'}))
    services=[x for x in application.findall('service') if x.get(a+'name')=='.AvsProjectionService340']
    if len(services)>1:raise RuntimeError('Duplicate screen capture service')
    service=services[0] if services else ET.SubElement(application,'service',{a+'name':'.AvsProjectionService340'})
    service.set(a+'exported','false');service.set(a+'foregroundServiceType','mediaProjection')
    probes=[x for x in application.findall('service') if x.get(a+'name')=='.AvsComfyProbeService496']
    if len(probes)>1:raise RuntimeError('Duplicate Comfy probe service')
    probe=probes[0] if probes else ET.SubElement(application,'service',{a+'name':'.AvsComfyProbeService496'})
    probe.set(a+'exported','false');probe.set(a+'process',':avs_comfy_probe496')
    tree.write(manifest,encoding='utf-8',xml_declaration=True)
    config=manifest.parent/'res/xml/avs_local_network.xml';config.parent.mkdir(parents=True,exist_ok=True)
    config.write_text('<network-security-config><base-config cleartextTrafficPermitted="false"/><domain-config cleartextTrafficPermitted="true"><domain includeSubdomains="false">127.0.0.1</domain></domain-config></network-security-config>\n',encoding='utf8')

def python263():
    # Local module path only for this selected adapter; no canonical source writes.
    folder=str(Path(__file__).resolve().parent);sys.path.insert(0,folder);previous=sys.dont_write_bytecode;sys.dont_write_bytecode=True
    try:
        spec=importlib.util.spec_from_file_location('avs_android_python263',Path(folder)/'python_build263.py');mod=importlib.util.module_from_spec(spec);spec.loader.exec_module(mod);return mod
    finally:sys.path.remove(folder);sys.modules.pop('python_stage263',None);sys.modules.pop('torch_bundle498',None);sys.modules.pop('torch_acquire499',None);sys.modules.pop('torch_source500',None);sys.modules.pop('torch_toolchain501',None);sys.modules.pop('torch_sdk502',None);sys.dont_write_bytecode=previous

def whisper272():
    spec=importlib.util.spec_from_file_location("avs_android_whisper272",Path(__file__).with_name("whisper_build272.py"));mod=importlib.util.module_from_spec(spec);spec.loader.exec_module(mod);return mod

def llama274():
    spec=importlib.util.spec_from_file_location("avs_android_llama274",Path(__file__).with_name("llama_build274.py"));mod=importlib.util.module_from_spec(spec);spec.loader.exec_module(mod);return mod

def voice275():
    spec=importlib.util.spec_from_file_location("avs_android_voice275",Path(__file__).with_name("voice_build275.py"));mod=importlib.util.module_from_spec(spec);spec.loader.exec_module(mod);return mod

def diffusion289():
    spec=importlib.util.spec_from_file_location("avs_android_diffusion289",Path(__file__).with_name("diffusion_build289.py"));mod=importlib.util.module_from_spec(spec);spec.loader.exec_module(mod);return mod

def diffusion291():
    spec=importlib.util.spec_from_file_location("avs_android_diffusion291",Path(__file__).with_name("diffusion_build291.py"));mod=importlib.util.module_from_spec(spec);spec.loader.exec_module(mod);return mod

def configure_toolchain(environ=None, **kwargs):
    local = Path(__file__).with_name('android_toolchain.py')
    spec = importlib.util.spec_from_file_location('avs_android_toolchain', local)
    module = importlib.util.module_from_spec(spec)
    previous = sys.dont_write_bytecode
    try:
        sys.dont_write_bytecode = True
        spec.loader.exec_module(module)
    finally:
        sys.dont_write_bytecode = previous
    return module.configure_android_toolchain(environ, **kwargs)


ANDROID_RUST_TARGETS=('aarch64-linux-android','x86_64-linux-android')


def ensure_rust_targets(ctx, capture=None):
    import subprocess
    capture=capture or subprocess.check_output
    try:
        installed=set(capture([str(ctx.rustup),'target','list','--installed'],cwd=ctx.core,text=True).split())
    except (OSError,subprocess.SubprocessError,UnicodeError):
        installed=set()
    missing=[target for target in ANDROID_RUST_TARGETS if target not in installed]
    if missing:
        ctx.run(ctx.rustup,'target','add',*missing,cwd=ctx.core)
    else:
        print('[CACHE] Android Rust targets already installed; setup not repeated',flush=True)


def cross_rust_build(ctx, dest):
    """Reuse Cargo intermediates, never a previously packaged .so/APK."""
    from contextlib import ExitStack
    import subprocess
    import build_speed as speed
    cmd=(ctx.cargo,'ndk','-t','arm64-v8a','-t','x86_64','--platform','24','-o',dest,'build','-p','avs_ffi','--release')
    def build():
        for abi in ('arm64-v8a','x86_64'):
            if (dest/abi/'libavs_ffi.so').exists() or (dest/abi/'libavs_ffi.so').is_symlink():
                raise RuntimeError('Old Android native output; use a fresh build snapshot')
        ctx.run(*cmd,cwd=ctx.core)
    with ExitStack() as resources:
        try:
            root=speed.build_cache_root(ctx.source)
            if root is None:
                raise speed.CacheError('Persistent cache disabled')
            env=dict(os.environ)
            tools,host=speed.rust_identity(ctx.cargo,ctx.executable('rustc'),'android-cross',env)
            ndk=Path(env['ANDROID_NDK_HOME'])
            ndk_receipt=ndk/'source.properties'
            lockfile=ctx.core/'Cargo.lock'
            config=ctx.core/'.cargo/config.toml'
            info=subprocess.check_output([str(ctx.cargo),'ndk','--version'],cwd=ctx.core,text=True,timeout=30).strip()
            key=speed.stable({'schema':1,'compiler':tools,'host':host,'ndkPath':str(ndk.resolve()),
                'ndk':speed.digest(ndk_receipt),'clang':speed.digest(ctx.android_clang),
                'cargoNdk':info,'cargoLock':speed.digest(lockfile) if lockfile.is_file() else None,
                'projectCargoConfig':speed.digest(config) if config.is_file() else None,
                'abi':['arm64-v8a','x86_64'],'api':24,'profile':'release','crate':'avs_ffi'})[:24]
            bucket=root/'android-cross-rust-v1'
            area=bucket/key
            target=area/'target'
            for path in (bucket,area,target):
                if speed.linked(path):raise speed.CacheError('Linked Android cross-Rust cache')
                path.mkdir(exist_ok=True)
            resources.enter_context(speed.lock(area/'hold',seconds=7200))
        except (OSError,ValueError,KeyError,speed.CacheError,subprocess.SubprocessError) as exc:
            print('[WARN] Android cross-Rust cache unavailable; using isolated Cargo: '+str(exc),flush=True)
            return build()
        print('[CACHE] Android cross-Rust intermediates: same NDK, ABI, toolchains and Cargo configuration',flush=True)
        original=os.environ.get('CARGO_TARGET_DIR')
        os.environ['CARGO_TARGET_DIR']=str(target)
        try:return build()
        finally:
            if original is None:os.environ.pop('CARGO_TARGET_DIR',None)
            else:os.environ['CARGO_TARGET_DIR']=original


def _timed_prepare(name, work):
    import time
    start=time.monotonic()
    status='STOP'
    try:
        value=work()
        status='PASS'
        return value
    finally:
        print(f'[TIMING] Android adapter/{name}: {time.monotonic()-start:.3f} s ({status})', flush=True)


def prepare(ctx):
    sdk, ndk, clang = configure_toolchain()
    print(f'[PASS] Android SDK: {sdk} / NDK: {ndk.name}', flush=True)
    ctx.android_clang = clang
    enable_local_speech(ctx.app)
    install_studio_adjacent(ctx.app)
    enable_web_audio375(ctx.app)
    install_niji703(ctx.app)
    _timed_prepare('direct-bridge',lambda:build_direct_bridge(ctx))
    _timed_prepare('python',lambda:python263().prepare(ctx))
    _timed_prepare('whisper-cpu',lambda:whisper272().prepare(ctx))
    _timed_prepare('llama-cpu',lambda:llama274().prepare(ctx))
    _timed_prepare('voice',lambda:voice275().prepare(ctx))
    _timed_prepare('diffusion-base',lambda:diffusion289().prepare(ctx))
    _timed_prepare('diffusion-worldline',lambda:diffusion291().prepare(ctx))
    _timed_prepare('llama-vulkan',lambda:llama274().prepare_gpu(ctx))
    _timed_prepare('whisper-vulkan',lambda:whisper272().prepare_gpu(ctx))
    # AVS_NEXT_OPENUTAU_ANDROID: auto (default), 0 (disabled), 1 (required).
    import mobile_openutau315
    candidate=_timed_prepare('openutau',lambda:mobile_openutau315.prepare('android',ctx))
    if candidate is not None:
        import android_openutau313
        android_openutau313.attach(candidate,ctx.app,android_openutau313.prior.android_tools()[3])
    ctx.run(ctx.cargo,'ndk','--version')
    _timed_prepare('rust-target-admission',lambda:ensure_rust_targets(ctx))
    dest=ctx.app/'android/app/src/main/jniLibs'
    _timed_prepare('rust-cross-release',lambda:cross_rust_build(ctx,dest))
    for abi in ('arm64-v8a','x86_64'):
        if not (dest/abi/'libavs_ffi.so').is_file():raise RuntimeError('Missing Android native library: '+abi)

def play_delivery():
    spec=importlib.util.spec_from_file_location('avs_play_delivery',Path(__file__).with_name('play_diffusion_delivery.py'))
    mod=importlib.util.module_from_spec(spec);spec.loader.exec_module(mod);return mod

def build(ctx):
    play=play_delivery()
    if play.enabled():
        output=play.output(ctx.app)
        if output.exists() or output.is_symlink():raise RuntimeError('Old Android AAB candidate')
        play.stage(ctx.app)
        spec=importlib.util.spec_from_file_location('avs_play_diffusion_activity',Path(__file__).with_name('play_diffusion_activity.py'))
        hook=importlib.util.module_from_spec(spec);spec.loader.exec_module(hook)
        hook.install_play_diffusion_activity(ctx.app)
        ctx.run(ctx.flutter,'build','appbundle','--release','--target-platform','android-arm64,android-x64','--dart-define=AVS_PLAY_DIFFUSION=true',cwd=ctx.app)
        if not output.is_file() or output.is_symlink():raise RuntimeError('Fresh Android Play AAB candidate not found')
        return
    output = ctx.app/'build/app/outputs/flutter-apk/app-release.apk'
    if output.exists() or output.is_symlink():
        raise RuntimeError('Old Android APK in build work directory; use a new verified build snapshot')
    ctx.run(ctx.flutter,'build','apk','--release','--target-platform','android-arm64,android-x64',cwd=ctx.app)
    if not output.is_file() or output.is_symlink():
        raise RuntimeError('Flutter did not create a new release APK')

def verify(ctx):
    play=play_delivery(); is_play=play.enabled()
    apk=play.output(ctx.app) if is_play else ctx.app/'build/app/outputs/flutter-apk/app-release.apk'
    if not apk.is_file() or apk.is_symlink():
        raise RuntimeError('Fresh Android release APK not found')
    if is_play:play.validate_bundletool(apk)
    with zipfile.ZipFile(apk) as archive:
        z=play.PackageView(archive) if is_play else archive
        if not is_play:
            names = set(z.namelist())
            if len(names) != len(z.infolist()):
                raise RuntimeError('Duplicate entries in Android APK')
            apkinfos = {'AndroidManifest.xml', 'classes.dex'} - names
            if apkinfos or any(z.getinfo(n).file_size == 0 for n in ('AndroidManifest.xml', 'classes.dex')):
                raise RuntimeError('Android APK is missing its binary manifest or DEX')
            with z.open('AndroidManifest.xml') as manifest, z.open('classes.dex') as dex:
                if manifest.read(4) != b'\x03\x00\x08\x00' or not re.fullmatch(rb'dex\n[0-9]{3}\x00', dex.read(8)):
                    raise RuntimeError('Android APK has invalid binary manifest or DEX')
        for abi in ('arm64-v8a','x86_64'):
            for lib in ('libavs_ffi.so','libavs_android_video.so','libavs_gpu_preview381.so'):
                if f'lib/{abi}/{lib}' not in z.namelist():raise RuntimeError('Missing native library in APK: '+abi+'/'+lib)
        verify_niji703(z)
        python263().verify(z)
        whisper272().verify(z)
        llama274().verify(z)
        voice275().verify(z)
        diffusion289().verify(z)
        diffusion291().verify(z)
        llama274().verify_gpu(z)
        whisper272().verify_gpu(z)
        candidate=ctx.work/"OpenUtau313"
        if candidate.exists() or os.environ.get("AVS_NEXT_OPENUTAU_ANDROID")=="1":
            import android_openutau313
            android_openutau313.verify_apk(z,candidate,android_openutau313.prior.android_tools()[3])
        elif any(n.startswith('lib/') and n.rsplit('/',1)[-1] in ('libavs_openutau.so','libavs_mobwl.so','libcrypto.so','libssl.so') or n=='assets/avs-openutau313.json' for n in z.namelist()):
            raise RuntimeError('Unverified OpenUtau library or receipt in default APK')
        if z.testzip():raise RuntimeError('APK CRC failure')
    return apk

def install_niji703(app):
    import hashlib
    activity=next((app/'android/app/src/main/kotlin').rglob('MainActivity.kt'))
    source=activity.read_text(encoding='utf8');package=re.search(r'^package ([a-zA-Z0-9_.]+)\s*$',source,re.M)[1]
    for name in ('AvsNijiTracker703.kt','AvsNijiPose703.kt','AvsNijiPreview704.kt','AvsNijiDelegate706.kt','AvsNijiRotation707.kt'):
        activity.with_name(name).write_text('package '+package+'\n'+Path(__file__).with_name(name).read_text(encoding='utf8'),encoding='utf8')
    if 'private var niji703:' not in source:
        replacements={
            'class MainActivity : FlutterActivity() {':'class MainActivity : FlutterActivity() {\n    private var niji703: AvsNijiTracker703? = null\n    override fun onStop() { niji703?.stop(); super.onStop() }',
            '        super.cleanUpFlutterEngine(flutterEngine)':'        niji703?.dispose(); niji703 = null\n        super.cleanUpFlutterEngine(flutterEngine)',
            '        super.configureFlutterEngine(flutterEngine)':'        super.configureFlutterEngine(flutterEngine)\n        niji703 = AvsNijiTracker703(this, flutterEngine.dartExecutor.binaryMessenger)',
            'if (capture?.permissionResult(requestCode, grantResults) != true)':'if (niji703?.permissionResult(requestCode, grantResults) != true && capture?.permissionResult(requestCode, grantResults) != true)',
        }
        for old,new in replacements.items():
            if source.count(old)!=1:raise RuntimeError('Unexpected Android tracker hook: '+old)
            source=source.replace(old,new)
        activity.write_text(source,encoding='utf8')
    base=app/'android/app';files=[p for p in (base/'build.gradle.kts',base/'build.gradle') if p.is_file()]
    if len(files)!=1:raise RuntimeError('Expected one Android app Gradle file')
    gradle=files[0];text=gradle.read_text(encoding='utf8')
    if '// AVS Niji mobile703' not in text:
        dependency='dependencies { implementation("com.google.mediapipe:tasks-vision:0.10.21") }' if gradle.suffix=='.kts' else 'dependencies { implementation "com.google.mediapipe:tasks-vision:0.10.21" }'
        gradle.write_text(text+'\n// AVS Niji mobile703\n'+dependency+'\n',encoding='utf8')
    with zipfile.ZipFile(app/'assets/environment/niji_tracker697_source.zip') as z:
        model=z.read('vendor/nijitrack/models/face_landmarker.task')
        if hashlib.sha256(model).hexdigest()!='64184e229b263107bc2b804c6625db1341ff2bb731874b0bcc2fe6544e0bc9ff':raise RuntimeError('Niji face model checksum mismatch')
        dest=base/'src/main/assets/avs_niji703';dest.mkdir(parents=True,exist_ok=True)
        (dest/'face_landmarker.task').write_bytes(model)
        (dest/'LICENSE.apache-2.0').write_bytes(z.read('vendor/nijitrack/models/LICENSE.apache-2.0'))
        (dest/'LICENSE.nijitrack').write_bytes(z.read('vendor/nijitrack/LICENSE.nijitrack'))

def verify_niji703(z):
    import hashlib
    if hashlib.sha256(z.read('assets/avs_niji703/face_landmarker.task')).hexdigest()!='64184e229b263107bc2b804c6625db1341ff2bb731874b0bcc2fe6544e0bc9ff':raise RuntimeError('APK tracker model mismatch')
    if 'lib/arm64-v8a/libmediapipe_tasks_vision_jni.so' not in z.namelist():raise RuntimeError('APK tracker JNI library missing')

def enable_web_audio375(app):
    base=app/'android/app';files=[p for p in (base/'build.gradle.kts',base/'build.gradle') if p.is_file()]
    if len(files)!=1:raise RuntimeError('Expected one Android app Gradle file')
    p=files[0];marker='// AVS web audio375';text=p.read_text(encoding='utf8')
    if marker in text:return
    dependency='dependencies { implementation("androidx.webkit:webkit:1.11.0") }' if p.suffix=='.kts' else 'dependencies { implementation "androidx.webkit:webkit:1.11.0" }'
    p.write_text(text+'\n'+marker+'\n'+dependency+'\n',encoding='utf8')

def install_studio_adjacent(app):
    """Fresh Flutter runner only. Fixed URL, no arbitrary URI or stream key."""
    files=list((app/'android/app/src/main/kotlin').rglob('MainActivity.kt'))
    if len(files)!=1:raise RuntimeError('Android Flutter MainActivity template not found')
    f=files[0];source=f.read_text(encoding='utf8')
    import re
    from pathlib import Path
    package=re.search(r'^package ([a-zA-Z0-9_.]+)\s*$',source,re.M)
    if package is None:raise RuntimeError('Android package missing')
    if 'avs.youtube.studio' in source and 'AvsMidiInput' not in source:raise RuntimeError('Stale Android runner; regenerate')
    python=f.with_name('AvsPythonAssets263.kt');python.write_text('package '+package[1]+'\n'+Path(__file__).with_name('AvsPythonAssets263.kt').read_text(encoding='utf8'),encoding='utf8')
    f.with_name('AvsComfyProbe496.kt').write_text('package '+package[1]+'\n'+Path(__file__).with_name('AvsComfyProbe496.kt').read_text(encoding='utf8'),encoding='utf8')
    midi=f.with_name('AvsMidiInput.kt');midi.write_text('package '+package[1]+'\n'+(Path(__file__).with_name('AvsMidiInput.kt')).read_text(encoding='utf8'),encoding='utf8')
    audio=f.with_name('AvsMediaAudio.kt');audio.write_text('package '+package[1]+'\n'+(Path(__file__).with_name('AvsMediaAudio.kt')).read_text(encoding='utf8'),encoding='utf8')
    video=f.with_name('AvsMediaVideo.kt');video.write_text('package '+package[1]+'\n'+(Path(__file__).with_name('AvsMediaVideo.kt')).read_text(encoding='utf8'),encoding='utf8')
    direct=f.with_name('AvsDirectVideo246.kt');direct.write_text('package '+package[1]+'\n'+(Path(__file__).with_name('AvsDirectVideo246.kt')).read_text(encoding='utf8'),encoding='utf8')
    sidecar=f.with_name('AvsExportDocuments946.kt');sidecar.write_text('package '+package[1]+'\n'+Path(__file__).with_name('AvsExportDocuments946.kt').read_text(encoding='utf8'),encoding='utf8')
    mp4=f.with_name('AvsMp4Export.kt');mp4.write_text('package '+package[1]+'\n'+(Path(__file__).with_name('AvsMp4Export.kt')).read_text(encoding='utf8'),encoding='utf8')
    pixels=f.with_name('AvsCapturePixels340.kt');pixels.write_text('package '+package[1]+'\n'+Path(__file__).with_name('AvsCapturePixels340.kt').read_text(encoding='utf8'),encoding='utf8')
    capture=f.with_name('AvsScreenCapture340.kt');capture.write_text('package '+package[1]+'\n'+Path(__file__).with_name('AvsScreenCapture340.kt').read_text(encoding='utf8'),encoding='utf8')
    pcm=f.with_name('AvsCapturePcmQueue341.kt');pcm.write_text('package '+package[1]+'\n'+Path(__file__).with_name('AvsCapturePcmQueue341.kt').read_text(encoding='utf8'),encoding='utf8')
    for name in ('AvsLiveRecord358.kt','AvsLiveRecordPixels358.kt','AvsEncodedJournal359.kt','AvsEnhancedFlv360.kt','AvsRtmpPublisher362.kt','AvsLivePublish363.kt','AvsHybridMp4364.kt','AvsWebCapture373.kt','AvsGpuPreview381.kt'):
        f.with_name(name).write_text('package '+package[1]+'\n'+Path(__file__).with_name(name).read_text(encoding='utf8'),encoding='utf8')
    if 'avs.youtube.studio' in source:
        if 'AvsDirectVideo246' not in source or 'avs.python.bundled' not in source or 'avs.voice.bundled' not in source:raise RuntimeError('Stale Android runner; regenerate')
        if 'AvsScreenCapture340' not in source:
            source=attach_capture340(source)
        source=attach_probe496(attach_gpu_preview381(attach_web373(attach_live_record358(attach_capture341(source)))));f.write_text(attach_export946(source),encoding='utf8')
        return
    if 'class MainActivity : FlutterActivity()' not in source:raise RuntimeError('Unexpected Android MainActivity template')
    f.write_text(attach_probe496(attach_gpu_preview381(attach_web373(attach_live_record358(attach_capture341(attach_capture340('package '+package[1]+'''\n
import android.content.Intent
import android.net.Uri
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var midi: AvsMidiInput? = null
    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        midi?.dispose(); midi = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        try { System.loadLibrary("avs_android_video") } catch(e: LinkageError) { android.util.Log.w("AVS_MEDIA", "Direct video bridge unavailable", e) }
        super.configureFlutterEngine(flutterEngine)
        midi = AvsMidiInput(this, flutterEngine.dartExecutor.binaryMessenger)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "avs.python.bundled").setMethodCallHandler { call, result ->
            if (call.method != "prepare") { result.notImplemented(); return@setMethodCallHandler }
            if (Build.VERSION.SDK_INT < 26 || Build.SUPPORTED_ABIS.firstOrNull() != "arm64-v8a") { result.error("ABI", "Python requires Android API 26+ ARM64", null); return@setMethodCallHandler }
            Thread {
                try { val home=AvsPythonAssets263.prepare(filesDir, { name -> assets.open(name) }); runOnUiThread { result.success(home.absolutePath) } }
                catch (e: Exception) { runOnUiThread { result.error("PYTHON", e.message, null) } }
            }.start()
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "avs.voice.bundled").setMethodCallHandler { call, result ->
            if (call.method != "prepare") { result.notImplemented(); return@setMethodCallHandler }
            if (Build.VERSION.SDK_INT < 26 || Build.SUPPORTED_ABIS.firstOrNull() != "arm64-v8a") { result.error("ABI", "VOICEVOX requires Android API 26+ ARM64", null); return@setMethodCallHandler }
            Thread {
                try { val home=AvsPythonAssets263.prepareVoice(filesDir, { name -> assets.open(name) }); runOnUiThread { result.success(home.absolutePath) } }
                catch (e: Exception) { runOnUiThread { result.error("VOICEVOX", e.message, null) } }
            }.start()
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "avs.media.normalize").setMethodCallHandler { call, result ->
            if (call.method != "audio" && call.method != "video" && call.method != "mp4" && call.method != "directIndex") { result.notImplemented(); return@setMethodCallHandler }
            val input = call.argument<String>("input"); val output = call.argument<String>("output")
            if (input == null || output == null) { result.error("PATH", "Missing media path", null); return@setMethodCallHandler }
            Thread {
                try { val value=if(call.method=="mp4") { AvsMp4Export.encode(input,call.argument<String>("audio") ?: error("Missing audio path"),output,call.argument<String>("cancel") ?: error("Missing cancel path"),call.argument<Int>("width") ?: error("Missing width"),call.argument<Int>("height") ?: error("Missing height"),call.argument<Int>("fps") ?: error("Missing fps"),call.argument<Int>("count") ?: error("Missing count"),call.argument<Boolean>("hevc") ?: false);true } else if(call.method=="directIndex") AvsDirectVideo246.index(input,output,call.argument<String>("audio") ?: error("Missing audio path")) else if(call.method=="video") AvsMediaVideo.normalize(input,output,call.argument<String>("audio") ?: error("Missing audio path")) else { AvsMediaAudio.normalize(input, output);true }; runOnUiThread { result.success(value) } }
                catch (e: Exception) { runOnUiThread { result.error("MEDIA", e.message, null) } }
            }.start()
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "avs.youtube.studio").setMethodCallHandler { call, result ->
            if (call.method != "openAdjacent") { result.notImplemented(); return@setMethodCallHandler }
            try {
                val intent = Intent(Intent.ACTION_VIEW, Uri.parse("https://www.youtube.com/livestreaming"))
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                if (Build.VERSION.SDK_INT >= 24) intent.addFlags(Intent.FLAG_ACTIVITY_LAUNCH_ADJACENT)
                startActivity(intent)
                result.success(true) // request accepted, not proof of split-screen
            } catch (e: Exception) { result.success(false) }
        }
    }
}
''')))))),encoding='utf8')
    f.write_text(attach_export946(f.read_text(encoding='utf8')),encoding='utf8')

def attach_probe496(source):
    if 'private var comfyProbe496:' in source:return source
    replacements={
        'class MainActivity : FlutterActivity() {':'class MainActivity : FlutterActivity() {\n    private var comfyProbe496: AvsComfyProbe496? = null',
        '        super.cleanUpFlutterEngine(flutterEngine)':'        comfyProbe496?.dispose(); comfyProbe496 = null\n        super.cleanUpFlutterEngine(flutterEngine)',
        '        super.configureFlutterEngine(flutterEngine)':'        super.configureFlutterEngine(flutterEngine)\n        comfyProbe496 = AvsComfyProbe496(this, flutterEngine.dartExecutor.binaryMessenger)',
    }
    for old,new in replacements.items():
        if source.count(old)!=1:raise RuntimeError('Unexpected Android runner probe hook: '+old)
        source=source.replace(old,new)
    return source

def attach_gpu_preview381(source):
    if 'private var gpuPreview381:' in source:return source
    replacements={
        'class MainActivity : FlutterActivity() {':'class MainActivity : FlutterActivity() {\n    private var gpuPreview381: AvsGpuPreview381? = null',
        '        super.cleanUpFlutterEngine(flutterEngine)':'        gpuPreview381?.dispose(); gpuPreview381 = null\n        super.cleanUpFlutterEngine(flutterEngine)',
        '        super.configureFlutterEngine(flutterEngine)':'        super.configureFlutterEngine(flutterEngine)\n        gpuPreview381 = AvsGpuPreview381(flutterEngine)',
    }
    for old,new in replacements.items():
        if source.count(old)!=1:raise RuntimeError('Unexpected Android runner GPU hook: '+old)
        source=source.replace(old,new)
    return source

def attach_web373(source):
    if 'private var webCapture373:' in source:return source
    replacements={
        'class MainActivity : FlutterActivity() {':'class MainActivity : FlutterActivity() {\n    private var webCapture373: AvsWebCapture373? = null',
        '        super.cleanUpFlutterEngine(flutterEngine)':'        webCapture373?.dispose(); webCapture373 = null\n        super.cleanUpFlutterEngine(flutterEngine)',
        '        super.configureFlutterEngine(flutterEngine)':'        super.configureFlutterEngine(flutterEngine)\n        webCapture373 = AvsWebCapture373(this, flutterEngine.dartExecutor.binaryMessenger)',
    }
    for old,new in replacements.items():
        if source.count(old)!=1:raise RuntimeError('Unexpected Android runner web hook: '+old)
        source=source.replace(old,new)
    return source

def attach_live_record358(source):
    if 'private var liveRecorder358:' in source:return source
    # Reinsert into the original order even if the newer web/GPU hooks already exist.
    declaration=next((x for x in ('    private var webCapture373: AvsWebCapture373? = null','    private var gpuPreview381: AvsGpuPreview381? = null','class MainActivity : FlutterActivity() {') if x in source),None)
    setup=next((x for x in ('        webCapture373 = AvsWebCapture373(this, flutterEngine.dartExecutor.binaryMessenger)','        gpuPreview381 = AvsGpuPreview381(flutterEngine)','        super.configureFlutterEngine(flutterEngine)') if x in source),None)
    cleanup=next((x for x in ('        webCapture373?.dispose(); webCapture373 = null','        gpuPreview381?.dispose(); gpuPreview381 = null','        super.cleanUpFlutterEngine(flutterEngine)') if x in source),None)
    if any(x is None or source.count(x)!=1 for x in (declaration,setup,cleanup)):raise RuntimeError('Unexpected Android runner record hook')
    source=source.replace(declaration,declaration+'\n    private var liveRecorder358: AvsLiveRecord358? = null')
    source=source.replace(setup,setup+'\n        liveRecorder358 = AvsLiveRecord358(flutterEngine.dartExecutor.binaryMessenger)')
    source=source.replace(cleanup,'        liveRecorder358?.dispose(); liveRecorder358 = null\n'+cleanup)
    return source

def attach_capture341(source):
    if 'capture?.permissionResult' in source:return source
    marker='''    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (capture?.activityResult(requestCode, resultCode, data) != true) super.onActivityResult(requestCode, resultCode, data)
    }
'''
    if source.count(marker)!=1:raise RuntimeError('Missing projection permission hook')
    return source.replace(marker,marker+'''    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        if (capture?.permissionResult(requestCode, grantResults) != true) super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }
''')

def attach_export946(source):
    if 'private var export946:' in source:return source
    pairs={
      '    private var midi: AvsMidiInput? = null':'    private var midi: AvsMidiInput? = null\n    private var export946: AvsExportDocuments946? = null',
      '        midi = AvsMidiInput(this, flutterEngine.dartExecutor.binaryMessenger)':'        midi = AvsMidiInput(this, flutterEngine.dartExecutor.binaryMessenger)\n        export946 = AvsExportDocuments946(this, flutterEngine.dartExecutor.binaryMessenger)',
      '        midi?.dispose(); midi = null':'        midi?.dispose(); midi = null\n        export946?.detach(); export946 = null',
      '        if (capture?.activityResult(requestCode, resultCode, data) != true)':'        if (export946?.activityResult(requestCode, resultCode, data) == true) return\n        if (capture?.activityResult(requestCode, resultCode, data) != true)',
    }
    for old,new in pairs.items():
        if source.count(old)!=1:raise RuntimeError('Android export document bridge template changed: '+old)
        source=source.replace(old,new,1)
    return source

def attach_capture340(source):
    replacements={
        '    private var midi: AvsMidiInput? = null':'''    private var midi: AvsMidiInput? = null
    private var capture: AvsScreenCapture340? = null
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (capture?.activityResult(requestCode, resultCode, data) != true) super.onActivityResult(requestCode, resultCode, data)
    }''',
        '        midi?.dispose(); midi = null':'        capture?.dispose(); capture = null\n        midi?.dispose(); midi = null',
        '        midi = AvsMidiInput(this, flutterEngine.dartExecutor.binaryMessenger)':'        midi = AvsMidiInput(this, flutterEngine.dartExecutor.binaryMessenger)\n        capture = AvsScreenCapture340(this, flutterEngine.dartExecutor.binaryMessenger)',
    }
    for old,new in replacements.items():
        if source.count(old)!=1:raise RuntimeError('Unexpected Android runner capture hook: '+old)
        source=source.replace(old,new)
    return source


def build_direct_bridge(ctx):
    # Manager already selects the NDK for cargo-ndk. Compile a small JNI-only
    # bridge with that same NDK and package it alongside the Rust library.
    compiler = getattr(ctx, 'android_clang', None) or configure_toolchain()[2]
    activity=next((ctx.app/'android/app/src/main/kotlin').rglob('MainActivity.kt'))
    package=re.search(r'^package ([a-zA-Z0-9_.]+)\s*$',activity.read_text(encoding='utf8'),re.M)[1]
    dest=ctx.app/'android/app/src/main/jniLibs'
    for abi,triple in (('arm64-v8a','aarch64-linux-android24'),('x86_64','x86_64-linux-android24')):
        folder=dest/abi;folder.mkdir(parents=True,exist_ok=True)
        ctx.run(compiler,'--target='+triple,'-std=c++17','-shared','-fPIC','-O2','-fvisibility=hidden','-static-libstdc++','-Wl,--no-undefined', '-DAVS_JNI_CLASS="'+package.replace('.','/')+'/AvsDirectVideo246"',Path(__file__).with_name('AvsDirectBridge246.cpp'),'-o',folder/'libavs_android_video.so',cwd=ctx.core)
        if not (folder/'libavs_android_video.so').is_file():raise RuntimeError('Missing Android direct bridge: '+abi)
        ctx.run(compiler,'--target='+triple,'-std=c++17','-shared','-fPIC','-O2','-fvisibility=hidden','-static-libstdc++','-Wl,--no-undefined','-DAVS_JNI_CLASS="'+package.replace('.','/')+'/AvsGpuPreviewNative381"',Path(__file__).with_name('AvsGpuPreview381.cpp'),'-o',folder/'libavs_gpu_preview381.so','-landroid','-lEGL','-lGLESv2','-ldl',cwd=ctx.core)
        if not (folder/'libavs_gpu_preview381.so').is_file():raise RuntimeError('Missing Android GPU preview bridge: '+abi)
