import shutil
from adapter_support import install_desktop, verify_desktop

def prepare(ctx):
    install_desktop(ctx, 'avs_ffi.dll')
    runner=ctx.app/'windows'/'runner'
    for name in ('AvsGpuPreview381.cpp','AvsGpuPreview381.h'):
        shutil.copy2(ctx.source/'Adapters/Windows'/name,runner/name)
    window=runner/'flutter_window.cpp';text=window.read_text(encoding='utf8')
    marker='RegisterPlugins(flutter_controller_->engine());'
    if text.count(marker)!=1:raise RuntimeError('Unexpected Flutter Windows runner registration')
    include='#include "AvsGpuPreview381.h"'
    registration='RegisterAvsGpuPreview381(flutter_controller_->engine()->GetRegistrarForPlugin("AvsGpuPreview381"));'
    if text.count(include)>1 or text.count(registration)>1:raise RuntimeError('Duplicate AVS runner registration; rebuild generated runner')
    updated=text
    if include not in updated:updated=include+'\n'+updated
    if registration not in updated:updated=updated.replace(marker,marker+'\n  '+registration)
    if updated!=text:window.write_text(updated,encoding='utf8')
    cmake=runner/'CMakeLists.txt';text=cmake.read_text(encoding='utf8')
    block='target_sources(${BINARY_NAME} PRIVATE "AvsGpuPreview381.cpp")\ntarget_link_libraries(${BINARY_NAME} PRIVATE flutter_wrapper_plugin d3d11 dxgi)'
    if text.count(block)>1:raise RuntimeError('Duplicate AVS runner CMake registration')
    if block not in text:cmake.write_text(text+'\n'+block+'\n',encoding='utf8')

    dest=ctx.app/'windows'/'avs_native'/'AvsProcessLoopback343.cpp'
    shutil.copy2(ctx.source/'Adapters/Windows/AvsProcessLoopback343.cpp',dest)
    shutil.copy2(ctx.source/'Adapters/Windows/AvsScreenCapture941.cpp',dest.with_name('AvsScreenCapture941.cpp'))
    with (ctx.app/'windows'/'CMakeLists.txt').open('a',encoding='utf8') as f:
        f.write('''
add_executable(avs_process_loopback "${CMAKE_CURRENT_SOURCE_DIR}/avs_native/AvsProcessLoopback343.cpp")
target_compile_features(avs_process_loopback PRIVATE cxx_std_17)
target_compile_definitions(avs_process_loopback PRIVATE UNICODE _UNICODE _WIN32_WINNT=0x0A00)
target_link_libraries(avs_process_loopback PRIVATE mmdevapi ole32)

add_executable(avs_screen_capture "${CMAKE_CURRENT_SOURCE_DIR}/avs_native/AvsScreenCapture941.cpp")
target_compile_features(avs_screen_capture PRIVATE cxx_std_17)
target_compile_definitions(avs_screen_capture PRIVATE UNICODE _UNICODE _WIN32_WINNT=0x0A00)
target_link_libraries(avs_screen_capture PRIVATE user32 gdi32 dwmapi)
add_dependencies(${BINARY_NAME} avs_process_loopback avs_screen_capture)
install(TARGETS avs_screen_capture RUNTIME DESTINATION "${INSTALL_BUNDLE_LIB_DIR}" COMPONENT Runtime)
install(TARGETS avs_process_loopback RUNTIME DESTINATION "${INSTALL_BUNDLE_LIB_DIR}" COMPONENT Runtime)
''')

def build(ctx):
    ctx.run(ctx.flutter, 'build', 'windows', '--release', cwd=ctx.app)

def verify(ctx):
    exe=verify_desktop(ctx, 'avs_ffi.dll', 'avs_next.exe')
    helper=exe.parent/'avs_process_loopback.exe'
    if not helper.is_file() or not helper.stat().st_size:raise RuntimeError('Process loopback helper not packaged')
    if not (exe.parent/'avs_screen_capture.exe').is_file():raise RuntimeError('Screen capture helper not packaged')
    return exe
