"""Actual Python full-build staging and regression of reported Dart literals.
Not a Dart analyzer or shader compiler."""
from pathlib import Path
import importlib.util, re, tempfile, sys
root=Path(__file__).resolve().parents[1]
sys.dont_write_bytecode=True
spec=importlib.util.spec_from_file_location('build424',root/'Tools/build.py')
b=importlib.util.module_from_spec(spec);spec.loader.exec_module(b)
for f in (root/'Flutter').rglob('*.dart'):
    assert not re.search(r'(?<!\?)\?\.[0-9]',f.read_text(encoding='utf8')),f
print('PASS no ambiguous conditional decimal literals in Flutter/lib and tests')
with tempfile.TemporaryDirectory() as td:
    app=Path(td)/'app';app.mkdir();(app/'shaders').mkdir();(app/'shaders/stale.frag').write_text('old')
    b.stage_gui(root,app,root/'Adapters/Windows')
    shader=app/'shaders/photo_tone402.frag'
    assert shader.read_bytes()==(root/'Flutter/shaders/photo_tone402.frag').read_bytes()
    assert not (app/'shaders/stale.frag').exists()
    assert b.verify_shader_inputs(root/'Flutter',app)==8
    for mode in ['changed','missing']:
        if mode=='changed':shader.write_text('corrupt')
        else:shader.unlink()
        try:b.verify_shader_inputs(root/'Flutter',app)
        except ValueError:pass
        else:raise AssertionError('accepted '+mode+' shader')
    b.stage_gui(root,app,root/'Adapters/Linux')
    assert b.verify_shader_inputs(root/'Flutter',app)==8
print('PASS full stage_gui actual source, stale deletion, changed/missing detection, Windows/Linux adapter overlay')
