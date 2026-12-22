import sys,zipfile,tempfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'Tools'))
import build
with zipfile.ZipFile(sys.argv[1]) as z:
    for name in ['Source/Common/StudioWorkflowExecuteR103.cs','Source/Common/StudioEmbeddedPythonE10a.cs','Source/Common/StudioImageCompatR141ifix11.cs','Source/Adapters/Android/AndroidLiveDock.cs']:
        assert z.read(name)==(Path(sys.argv[2])/name.removeprefix('Source/')).read_bytes();print('[PASS] exact legacy source',name)
ai=(ROOT/'Flutter/lib/ai_production.dart').read_text();ui=(ROOT/'Flutter/lib/generation_docks.dart').read_text();speech=(ROOT/'Flutter/lib/speech_production.dart').read_text();yt=(ROOT/'Flutter/lib/youtube_setup.dart').read_text()
assert all(v not in ai for v in ["path:'/prompt'","path:'/history/","path:'/view'","comfyOutputs("])
assert '127.0.0.1:8188' not in ui and 'internalWorkflowBridgeAvailable' in ui
assert 'if(!_publicOnly||' in ai and '外部ASR接続廃止' in ai and '外部音声サーバー接続は廃止' in speech and '_http.openUrl' not in speech
assert 'claimAutoStudio' in yt and 'LaunchMode.externalApplication' in yt and 'EncoderProbeCard' not in yt
assert 'assets/ai_runtime/workflow.py' in (ROOT/'Flutter/pubspec.yaml').read_text()
print('[PASS] no external AI runtime activation; no external FFmpeg probe GUI; internal asset staging')
with tempfile.TemporaryDirectory() as tmp:
    app=Path(tmp);f=app/'android/app/src/main/kotlin/org/articlevideo/next/avs_next/MainActivity.kt';f.parent.mkdir(parents=True);f.write_text('package org.articlevideo.next.avs_next\n\nimport io.flutter.embedding.android.FlutterActivity\n\nclass MainActivity : FlutterActivity()\n')
    _,_,a=build.load_adapter('android');a.install_studio_adjacent(app);first=f.read_bytes();a.install_studio_adjacent(app);assert f.read_bytes()==first
    code=f.read_text();assert all(x in code for x in ('FLAG_ACTIVITY_NEW_TASK','FLAG_ACTIVITY_LAUNCH_ADJACENT','https://www.youtube.com/livestreaming','avs.youtube.studio','openAdjacent'));assert 'call.arguments' not in code
    print('[PASS] Android adjacent browser adapter staging and idempotence (not OS execution)')
for target in build.TARGETS:
    folder,_,_=build.load_adapter(target);s=(folder/'native_library.dart').read_text();assert 'openEmbeddedPythonBridge' in s and 'desktopEncoderProbeSupported=>false' in s and 'encoderCandidates()=>const []' in s
print('[PASS] five OS app-bundled Python lookup contracts; no system encoder fallback')
