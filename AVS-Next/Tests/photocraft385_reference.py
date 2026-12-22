"""Host-independent regression fixtures: actual adapter staging and CMake mock
link; independent mathematical mask reference, not Dart/Rust execution."""
import tempfile, subprocess, sys, shutil, random, math
from pathlib import Path
from types import SimpleNamespace
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'Tools'))
import build
_,_,adapter=build.load_adapter('windows')
with tempfile.TemporaryDirectory() as tmp:
    p=Path(tmp);app=p/'app';runner=app/'windows/runner';runner.mkdir(parents=True)
    core=p/'core';(core/'target/release').mkdir(parents=True);(core/'target/release/avs_ffi.dll').write_bytes(b'fixture')
    # Fixture libraries have the same link responsibilities as Flutter's two wrappers.
    # Actual generated CMake text is produced by the AVS adapter, not copied into the fixture.
    (app/'windows/CMakeLists.txt').write_text('''cmake_minimum_required(VERSION 3.16)
project(link_fixture CXX)
set(BINARY_NAME avs_next)
set(INSTALL_BUNDLE_LIB_DIR lib)
add_library(flutter_wrapper_app STATIC app.cpp)
add_library(flutter_wrapper_plugin STATIC plugin.cpp)
foreach(lib d3d11 dxgi mmdevapi ole32)
 add_library(${lib} INTERFACE)
endforeach()
add_subdirectory(runner)
''')
    (app/'windows/app.cpp').write_text('int engine(){return 7;}')
    (app/'windows/plugin.cpp').write_text('int registrar(){return 3;}')
    (runner/'CMakeLists.txt').write_text('add_executable(${BINARY_NAME} main.cpp)\ntarget_link_libraries(${BINARY_NAME} PRIVATE flutter_wrapper_app)\n')
    (runner/'main.cpp').write_text('int preview(); int engine(); int main(){return preview()+engine()==10?0:1;}')
    (runner/'flutter_window.cpp').write_text('RegisterPlugins(flutter_controller_->engine());')
    adapter.prepare(SimpleNamespace(app=app,core=core,source=ROOT,target='windows'))
    assert (runner/'AvsGpuPreview381.cpp').read_bytes()==(ROOT/'Adapters/Windows/AvsGpuPreview381.cpp').read_bytes()
    assert 'RegisterAvsGpuPreview381(' in (runner/'flutter_window.cpp').read_text()
    text=(runner/'CMakeLists.txt').read_text();assert 'target_link_libraries(${BINARY_NAME} PRIVATE flutter_wrapper_plugin d3d11 dxgi)' in text
    # C++ mock of the plugin symbol; NOT the Windows/Flutter implementation.
    (runner/'AvsGpuPreview381.cpp').write_text('int registrar(); int preview(){return registrar();}')
    (app/'windows/avs_native/AvsProcessLoopback343.cpp').write_text('int main(){return 0;}')
    if shutil.which('cmake') and shutil.which('c++'):
        def check(*args,ok=True):
            result=subprocess.run(args,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True)
            assert (result.returncode==0)==ok,result.stdout
        # Reproduce the missing wrapper edge, then verify repaired generated CMake.
        (runner/'CMakeLists.txt').write_text(text.replace('PRIVATE flutter_wrapper_plugin d3d11','PRIVATE d3d11'))
        check('cmake','-S',str(app/'windows'),'-B',str(p/'old'));check('cmake','--build',str(p/'old'),ok=False)
        (runner/'CMakeLists.txt').write_text(text)
        check('cmake','-S',str(app/'windows'),'-B',str(p/'new'));check('cmake','--build',str(p/'new'));check(str(p/'new/runner/avs_next'))
        print('[PASS] real adapter staging; mock C++ link fails without wrapper and passes with wrapper')
    else:print('[PASS] adapter staging; [SKIP] host C++ fixture')

def read(name):return (ROOT/name).read_text()
assert 'photo_effect::set(&mut p' in read('Core/avs_core/src/lib.rs')
assert 'photo_effect::require_flat(&a)' in read('Core/avs_core/src/placement_paint.rs')
assert 'original_size(&original)' in read('Core/avs_core/src/photo_effect.rs')
assert "'recipe':photoEffect" in read('Flutter/lib/main.dart')
assert 'photoEffectPixels' in read('Flutter/lib/photocraft_tone.dart')
assert 'PhotoCraftEffectEditor' in read('Flutter/lib/raster_docks.dart')
print('[PASS] six source wiring checks')
# Independent mask/alpha oracle; does not run the Dart algorithm.
rng=random.Random(385)
for _ in range(1000):
    alpha=rng.randrange(256);coverage=rng.randrange(256);strength=rng.random()
    mask=round(alpha*(1-strength*(1-coverage/255)))
    assert 0<=mask<=alpha
    a=rng.randrange(256);b=rng.randrange(256);weight=coverage/255*strength
    tone=round(a+(b-a)*weight);assert min(a,b)<=tone<=max(a,b)
for _ in range(250):
    w,h=rng.randrange(3,50),rng.randrange(3,50);a,b=sorted([rng.random(),rng.random()]);c,d=sorted([rng.random(),rng.random()])
    scan=set();oracle=set()
    for y in range(h):
        if c<=(y+.5)/h<d:
            scan.update((x,y) for x in range(max(0,math.ceil(a*w-.5)),min(w,math.ceil(b*w-.5))))
        oracle.update((x,y) for x in range(w) if a<=(x+.5)/w<b and c<=(y+.5)/h<d)
    assert scan==oracle
print('[PASS] 1250 independent selection/alpha reference fixtures')
