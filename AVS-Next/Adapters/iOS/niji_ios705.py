"""Standard native Xcode build-time iOS plugin (explicit 0 disables). No downloaded executable code on device."""
import hashlib, os, plistlib, re, shutil, zipfile
from pathlib import Path
SHA='64184e229b263107bc2b804c6625db1341ff2bb731874b0bcc2fe6544e0bc9ff'
MODEL='avs_niji705_face_landmarker.task'
PLUGIN='avs_niji_ios705'
VERSION='0.10.21'

def enabled():
    value=os.environ.get('AVS_NEXT_NIJI_IOS705','1')
    if value not in ('0','1'):raise ValueError('AVS_NEXT_NIJI_IOS705 must be 0 or 1')
    return value=='1'

def check_model(p):
    if not p.is_file() or p.is_symlink() or p.stat().st_size!=3758596 or hashlib.sha256(p.read_bytes()).hexdigest()!=SHA:
        raise RuntimeError('iOS Face Landmarker model integrity failure')

def prepare(ctx):
    if not enabled():return False
    dest=ctx.work/PLUGIN
    shutil.copytree(ctx.source/'Adapters/iOS/Niji705',dest)
    with zipfile.ZipFile(ctx.source/'Flutter/assets/environment/niji_tracker697_source.zip') as z:
        model=z.read('vendor/nijitrack/models/face_landmarker.task')
    target=dest/MODEL;target.write_bytes(model);check_model(target)
    p=ctx.app/'pubspec.yaml';text=p.read_text(encoding='utf8')
    anchor='dependencies:\n  avs_native:'
    if text.count(anchor)!=1:raise RuntimeError('Unsupported iOS Runner dependency template')
    p.write_text(text.replace(anchor,f'dependencies:\n  {PLUGIN}:\n    path: ../{PLUGIN}\n  avs_native:',1),encoding='utf8')
    plist=ctx.app/'ios/Runner/Info.plist'
    data=plistlib.loads(plist.read_bytes());data['NSCameraUsageDescription']='2Dモデルの顔・視線・頭部姿勢トラッキングにカメラを使用します。';plist.write_bytes(plistlib.dumps(data))
    return True

def flags(ctx):
    return ['--dart-define=AVS_NIJI_IOS705=true'] if (ctx.work/PLUGIN).is_dir() else []

def verify_lock(ctx):
    p=ctx.app/'ios/Podfile.lock'
    text=p.read_text(encoding='utf8')
    for pod in ('MediaPipeTasksVision','MediaPipeTasksCommon'):
        rows=re.findall(r'^  - '+pod+r' \(([^)]+)\)(?::)?\s*$',text,re.M)
        if rows!=[VERSION]:raise RuntimeError('Unexpected iOS MediaPipe resolved version: '+pod)
    if not re.search(r'^  - avs_niji_ios705 \(0\.1\.0\):\s*$',text,re.M):raise RuntimeError('Missing iOS tracker plugin resolution')

def attach(ctx,bundle):
    if not flags(ctx):return
    verify_lock(ctx);source=ctx.work/PLUGIN/MODEL;check_model(source)
    shutil.copy2(source,bundle/MODEL)
    verify(ctx,bundle)

def verify(ctx,bundle):
    if not flags(ctx):
        if (bundle/MODEL).exists():raise RuntimeError('Unexpected opt-in iOS tracker model')
        return
    verify_lock(ctx);check_model(bundle/MODEL)
    if not plistlib.loads((bundle/'Info.plist').read_bytes()).get('NSCameraUsageDescription'):raise RuntimeError('Missing iOS camera purpose string')
