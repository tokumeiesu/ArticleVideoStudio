"""Runner staging regression, no Android SDK required."""
import importlib.util,pathlib,tempfile
ROOT=pathlib.Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('android_adapter',ROOT/'Adapters/Android/build_adapter.py');a=importlib.util.module_from_spec(spec);spec.loader.exec_module(a)
with tempfile.TemporaryDirectory() as tmp:
 app=pathlib.Path(tmp);p=app/'android/app/src/main/kotlin/org/articlevideo/next/MainActivity.kt';p.parent.mkdir(parents=True);p.write_text('package org.articlevideo.next\n\nimport io.flutter.embedding.android.FlutterActivity\nclass MainActivity : FlutterActivity()\n')
 a.install_studio_adjacent(app);source=p.read_text();adapter=p.with_name('AvsMidiInput.kt').read_text();assert 'avs.youtube.studio' in source and 'AvsMidiInput(this' in source and 'midi?.dispose()' in source and adapter.startswith('package org.articlevideo.next\n')
 assert 'AvsMp4Export.encode' in source and 'call.method=="mp4"' in source
 assert p.with_name('AvsMp4Export.kt').read_text()=='package org.articlevideo.next\n'+(ROOT/'Adapters/Android/AvsMp4Export.kt').read_text()
 a.install_studio_adjacent(app);assert p.read_text()==source and p.with_name('AvsMidiInput.kt').read_text()==adapter
 print('Android runner stage and idempotent re-stage verified')
