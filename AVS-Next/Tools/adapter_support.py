"""Build-only shared helpers. No GUI or edit state belongs in an OS adapter."""
from pathlib import Path
import shutil

def install_desktop(ctx,native):
    dest=ctx.app/ctx.target/'avs_native'/native
    dest.parent.mkdir(parents=True,exist_ok=True)
    shutil.copy2(ctx.core/'target/release'/native,dest)
    cmake=ctx.app/ctx.target/'CMakeLists.txt'
    if 'INSTALL_BUNDLE_LIB_DIR' not in cmake.read_text(encoding='utf8'):raise RuntimeError('Unsupported Flutter runner template')
    with cmake.open('a',encoding='utf8') as f:
        f.write('\ninstall(FILES "${CMAKE_CURRENT_SOURCE_DIR}/avs_native/'+native+'" DESTINATION "${INSTALL_BUNDLE_LIB_DIR}" COMPONENT Runtime)\n')

def find_desktop(ctx,name):
    paths=[p for p in (ctx.app/'build').rglob(name) if ('Release' in p.parts or 'release' in p.parts) and (ctx.target!='linux' or 'bundle' in p.parts)]
    if not paths:raise RuntimeError('Release executable missing: '+name)
    return min(paths,key=lambda p:len(p.parts))

def verify_desktop(ctx,native,name):
    exe=find_desktop(ctx,name)
    lib=exe.parent/('lib' if ctx.target=='linux' else '')/native
    if not lib.is_file() or not lib.stat().st_size:raise RuntimeError('Native library not beside release executable: '+str(lib))
    return exe

def enable_apple_local_speech(app,target):
    import plistlib
    f=app/target/'Runner/Info.plist'
    with f.open('rb') as stream: data=plistlib.load(stream)
    data['NSMicrophoneUsageDescription']='DAWの録音にマイクを使用します。'
    data.setdefault('NSAppTransportSecurity',{})['NSAllowsLocalNetworking']=True
    if target=='ios':
        modes=data.setdefault('UIBackgroundModes',[])
        if 'screen-capture' not in modes:modes.append('screen-capture')
    with f.open('wb') as stream:plistlib.dump(data,stream)
    if target=='macos':
        data['NSCameraUsageDescription']='2Dモデルの顔・視線・頭部姿勢トラッキングにカメラを使用します。'
        with f.open('wb') as stream:plistlib.dump(data,stream)
        for name in ('DebugProfile.entitlements','Release.entitlements'):
            f=app/'macos/Runner'/name
            with f.open('rb') as stream: data=plistlib.load(stream)
            data['com.apple.security.network.client']=True
            data['com.apple.security.network.server']=True
            data['com.apple.security.device.audio-input']=True
            data['com.apple.security.device.camera']=True
            with f.open('wb') as stream:plistlib.dump(data,stream)

def stage_apple_runner729(ctx,target):
    """Host-independent preparation; does not create or claim a native binary."""
    if target not in ('ios','macos'):raise ValueError('Apple runner target')
    enable_apple_local_speech(ctx.app,target)
    plugin=ctx.work/'avs_native';shutil.copytree(ctx.source/'Adapters/Apple/avs_native',plugin)
    if target=='macos':
        # Both Apple targets compile the same original Objective-C encoder.
        classes=plugin/'macos/Classes';classes.mkdir(exist_ok=True)
        for name in ('AvsMp4Export239.m','AvsDirectVideo245.m','AvsDirectRgba245.h','AvsMediaPcm237.m','AvsPcmWindow402.h','AvsMediaVideo238.m','AvsPreview381Plugin.h','AvsPreview381Plugin.m','AvsSurfaceBridge752.h'):
            shutil.copy2(plugin/'ios/Classes'/name,classes/name)
    p=ctx.app/'pubspec.yaml';s=p.read_text(encoding='utf8');s=s.replace('dependencies:\n  flutter:', 'dependencies:\n  avs_native:\n    path: ../avs_native\n  flutter:',1)
    p.write_text(s+'\n  config:\n    enable-swift-package-manager: false\n',encoding='utf8')
    return plugin

def prepare_apple(ctx,target):
    ctx.executable('xcodebuild');ctx.executable('pod')
    plugin=stage_apple_runner729(ctx,target)
    triples=['aarch64-apple-ios'] if target=='ios' else ['aarch64-apple-darwin','x86_64-apple-darwin']
    for triple in triples:
        ctx.run(ctx.rustup,'target','add',triple)
        ctx.run(ctx.cargo,'build','-p','avs_ffi','--release','--target',triple,cwd=ctx.core)
    lib=ctx.core/'target'/triples[0]/'release/libavs_ffi.a'
    if target=='macos':
        lib=ctx.work/'libavs_ffi.a';ctx.run('lipo','-create',*[ctx.core/'target'/t/'release/libavs_ffi.a' for t in triples],'-output',lib)
    ctx.run('xcodebuild','-create-xcframework','-library',lib,'-headers',plugin/'include','-output',plugin/target/'AVSNative.xcframework')

def verify_apple(ctx,target):
    bundles=[p for p in (ctx.app/'build').rglob('*.app') if p.is_dir() and (p/'Info.plist' if target=='ios' else p/'Contents/Info.plist').is_file()]
    if not bundles:raise RuntimeError('Apple application bundle missing')
    import plistlib
    for bundle in sorted(bundles,key=lambda p:len(p.parts)):
        folder=bundle if target=='ios' else bundle/'Contents'
        with (folder/'Info.plist').open('rb') as f:meta=plistlib.load(f)
        exe=(folder if target=='ios' else folder/'MacOS')/meta['CFBundleExecutable']
        if exe.is_file():
            # Static symbols must actually survive linking. No signature claim.
            import subprocess
            symbols={line.split()[-1] for line in subprocess.check_output(['nm','-g',str(exe)],text=True,errors='replace').splitlines() if line.split() and (len(line.split())==1 or line.split()[-2]!='U')}
            if target=='ios' and not all('_avs_apple_capture346_'+n in symbols for n in ('available','start','state','poll','stop')):continue
            if target=='ios' and not all('_avs_apple_web373_'+n in symbols for n in ('start','poll','stop')):continue
            if target=='ios' and '_avs_apple_live372_open_stream' not in symbols:continue
            if target=='ios' and '_avs_apple_live382_gpu_video' not in symbols:continue
            if target=='ios' and not all('_avs_apple_live371_'+n in symbols for n in ('start','status','cancel')):continue
            if target=='ios' and not all('_avs_apple_live369_'+n in symbols for n in ('enable','peek','pop','disable')):continue
            if target=='ios' and '_avs_apple_live368_open_hybrid' not in symbols:continue
            if target=='ios' and not all('_avs_apple_live'+n+'_open_direct' in symbols for n in ('366','367')):continue
            if target=='ios' and not all('_avs_apple_live365_'+n in symbols for n in ('open','video','audio','finish','state','abort')):continue
            if target=='macos' and (not all('_avs_apple_capture345_'+n in symbols for n in ('available','start','state','poll','stop')) or '_avs_apple_capture761_start_scoped' not in symbols or '_avs_macos_tracker_permission702' not in symbols or not meta.get('NSCameraUsageDescription')):continue
            if not all('_'+n in symbols for n in ('avs_next_photocraft_presets934','avs_next_photocraft_paint934','avs_next_photocraft_advanced935')):continue
            if not all('_'+n in symbols for n in ('avs_next_gpu_apple_present','avs_next_apple_direct_surface','avs_next_apple_direct_surface_release')):continue
            if all('_'+n in symbols for n in ('avs_next_abi_version','avs_next_open','avs_next_call','avs_next_free','avs_next_close','avs_next_pcm_open_repeat','avs_next_apple_midi','avs_next_apple_mp4_export')):return bundle
    raise RuntimeError('Apple native ABI symbols missing from application')
