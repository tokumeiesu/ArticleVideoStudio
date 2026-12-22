import os, shutil, subprocess
from adapter_support import install_desktop, verify_desktop

def webview_available491():
    pkg=shutil.which('pkg-config')
    return bool(pkg and subprocess.run([pkg,'--exists','webkit2gtk-4.1'],check=False).returncode==0)

def webview_install491():
    for manager,args in (
        ('apt-get',['install','-y','libwebkit2gtk-4.1-dev']),
        ('dnf',['install','-y','webkit2gtk4.1-devel']),
        ('pacman',['-S','--needed','--noconfirm','webkit2gtk-4.1']),
    ):
        exe=shutil.which(manager)
        if exe:return [exe,*args]
    return None

def ensure_webview491(ctx):
    if webview_available491():return
    command=webview_install491()
    if not command:raise RuntimeError('WebKitGTK 4.1 development package missing; unsupported package manager')
    if os.geteuid()!=0:
        auth=shutil.which('pkexec')
        if not auth:raise RuntimeError('WebKitGTK 4.1 requires administrator installation: '+' '.join(command))
        command=[auth,*command]
    print('[AVS] Installing WebKitGTK 4.1 via OS package manager (administrator authorization may be required)',flush=True)
    ctx.run(*command)
    if not webview_available491():raise RuntimeError('WebKitGTK 4.1 pkg-config check still fails after installation')

def prepare(ctx):
    ensure_webview491(ctx)
    install_desktop(ctx, 'libavs_ffi.so')
    shutil.copy2(ctx.source/'Adapters/Linux/avs_wayland_capture344.py',ctx.app/'linux/avs_native/avs_wayland_capture344.py')
    shutil.copy2(ctx.source/'Adapters/Linux/avs_pulse_capture780.py',ctx.app/'linux/avs_native/avs_pulse_capture780.py')
    with (ctx.app/'linux/CMakeLists.txt').open('a',encoding='utf8') as f:
        f.write('\ninstall(FILES "${CMAKE_CURRENT_SOURCE_DIR}/avs_native/avs_wayland_capture344.py" DESTINATION "${INSTALL_BUNDLE_LIB_DIR}" COMPONENT Runtime)\n')

        f.write('\ninstall(FILES "${CMAKE_CURRENT_SOURCE_DIR}/avs_native/avs_pulse_capture780.py" DESTINATION "${INSTALL_BUNDLE_LIB_DIR}" COMPONENT Runtime)\n')

def build(ctx):
    ctx.run(ctx.flutter, 'build', 'linux', '--release', cwd=ctx.app)

def verify(ctx):
    exe=verify_desktop(ctx, 'libavs_ffi.so', 'avs_next')
    if not (exe.parent/'lib/avs_wayland_capture344.py').is_file():raise RuntimeError('Wayland capture helper not packaged')
    if not (exe.parent/'lib/avs_pulse_capture780.py').is_file():raise RuntimeError('PulseAudio capture helper not packaged')
    return exe
