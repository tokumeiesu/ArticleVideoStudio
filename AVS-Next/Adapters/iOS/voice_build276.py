"""Next integration of the Foundation AppleVoice342 staging and linked ORT ABI.
Device frameworks are obtained at build time, never on the phone.
"""
import hashlib,json,plistlib,re,shutil,subprocess,importlib.util
from pathlib import Path
import apple_voice_bundle as legacy
import ios_ditto as ditto
import ios_python_bundle as python_bundle
NAMES=('voicevox_core','voicevox_onnxruntime','AvsVoice')
RES='AvsVoice342Resources';MANIFEST='avs-voice-resources.json'
ORT='@rpath/voicevox_onnxruntime.framework/voicevox_onnxruntime'
CORE='@rpath/voicevox_core.framework/voicevox_core'
def sha(p):
    with p.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
def files(root):
    result={}
    for p in root.rglob('*'):
        if p.is_symlink():raise ValueError('Linked VOICEVOX resource')
        if p.is_file() and p.relative_to(root).as_posix()!=MANIFEST:result[p.relative_to(root).as_posix()]=sha(p)
        elif not p.is_file() and not p.is_dir():raise ValueError('Invalid VOICEVOX resource')
    return result
def verify(bundle):
    for name in NAMES:
        fw=bundle/'Frameworks'/(name+'.framework');binary=fw/name;plist=fw/'Info.plist'
        if any(p.is_symlink() for p in (fw,binary,plist)) or not binary.is_file():raise ValueError('Missing/linked VOICEVOX framework '+name)
        h=ditto.native_header(binary.read_bytes());info=plistlib.loads(plist.read_bytes())
        if h['filetype']!=6 or h['minimum_os'] is None or h['minimum_os']>0x100000:raise ValueError('Invalid VOICEVOX device image '+name)
        if info.get('CFBundleExecutable')!=name or info.get('CFBundleSupportedPlatforms')!=['iPhoneOS'] or info.get('CFBundlePackageType')!='FMWK':raise ValueError('Invalid VOICEVOX framework metadata')
        allowed={'voicevox_core':{ORT},'voicevox_onnxruntime':set(),'AvsVoice':{CORE,ORT}}[name]
        deps=set(d for d in h['dependencies'] if not d.startswith(('/usr/lib/','/System/Library/Frameworks/')))
        if not deps<=allowed or (name=='voicevox_core' and ORT not in deps) or (name=='AvsVoice' and CORE not in deps):raise ValueError('Unexpected VOICEVOX dependency '+name)
    root=bundle/RES;manifest=root/MANIFEST
    if root.is_symlink() or manifest.is_symlink():raise ValueError('Linked VOICEVOX manifest')
    data=json.loads(manifest.read_text());receipt=json.loads((root/'receipt.json').read_text())
    if data.get('abi')!=275 or data.get('files')!=files(root):raise ValueError('VOICEVOX resource integrity mismatch')
    if receipt.get('status')!='PACKAGED_NOT_RUNTIME_TESTED' or receipt.get('core')!=legacy.TAG or receipt.get('ort')!=legacy.ORT_TAG or receipt.get('dictionary_sha256')!=legacy.DICT_SHA or receipt.get('platform')!='ios' or receipt.get('arch')!='arm64' or not isinstance(receipt.get('ort_upstream_digest'),bool):raise ValueError('VOICEVOX provenance mismatch')
    if not all(re.fullmatch('[0-9a-f]{64}',receipt.get(key,'')) for key in ('core_sha256','ort_sha256')):raise ValueError('VOICEVOX archive receipt invalid')
    if {p.name:p.stat().st_size for p in (root/'dictionary').iterdir()}!=legacy.SIZES:raise ValueError('VOICEVOX dictionary layout mismatch')
    if not any(p.name.startswith('core-') for p in (root/'notices').iterdir()) or not any(p.name.startswith('ort-') for p in (root/'notices').iterdir()):raise ValueError('VOICEVOX notices missing')
    return len(data['files'])
def prepare(ctx):
    work=ctx.work/'Voice276';work.mkdir();stage=work/'bundle';stage.mkdir();frameworks=stage/'Frameworks';frameworks.mkdir();raw=work/'legacy';raw.mkdir()
    receipt=legacy.prepare(work,raw,'ios','arm64',work,cache=ctx.source.parent/'RuntimeCache/iOSVoice276')
    if receipt.get('status')!='PACKAGED_NOT_RUNTIME_TESTED':raise RuntimeError('iOS VOICEVOX staging failed: '+receipt.get('error','unknown'))
    for name in NAMES[:2]:shutil.move(raw/(name+'.framework'),frameworks/(name+'.framework'))
    shutil.move(raw/RES,stage/RES)
    spec=importlib.util.spec_from_file_location('ort_header278',ctx.source/'Core/native_voice/ort_header278.py');module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module);header=module.prepare(ctx.source.parent/'RuntimeCache')
    binary=work/'AvsVoice'
    ctx.run('xcrun','--sdk','iphoneos','clang','-std=c11','-arch','arm64','-miphoneos-version-min=16.0','-dynamiclib','-fvisibility=hidden','-O2','-DAVS_VOICE_LINKED_ORT','-F',frameworks,ctx.source/'Core/native_voice/voice275.c',ctx.source/'Core/native_voice/bert278.c',ctx.source/'Core/native_voice/acoustic279.c','-I'+str(header),'-lm','-framework','voicevox_core','-framework','voicevox_onnxruntime','-Wl,-install_name,@rpath/AvsVoice.framework/AvsVoice','-Wl,-rpath,@loader_path/..','-o',binary,cwd=work)
    info={'CFBundleIdentifier':'org.articlevideo.voice','CFBundleName':'AvsVoice','CFBundleExecutable':'AvsVoice','CFBundlePackageType':'FMWK','CFBundleVersion':'276','CFBundleShortVersionString':'1.0','CFBundleSupportedPlatforms':['iPhoneOS'],'MinimumOSVersion':'16.0'}
    python_bundle.framework(stage,'AvsVoice',binary,info)
    for name in NAMES:
        p=frameworks/(name+'.framework')/name
        ids=subprocess.check_output(['xcrun','otool','-D',str(p)],text=True).splitlines()
        if '@rpath/'+name+'.framework/'+name not in [line.strip() for line in ids]:raise ValueError('VOICEVOX framework install name mismatch '+name)
    symbols=subprocess.check_output(['xcrun','nm','-gU',str(frameworks/'AvsVoice.framework/AvsVoice')],text=True)
    for suffix in ('abi','open','close','metas','query','synth','json_free','wav_free'):
        if not any(line.split()[-1:]==['_avs_voice275_'+suffix] for line in symbols.splitlines()):raise ValueError('VOICEVOX bridge export missing '+suffix)
    for suffix in ('abi','run','align'):
        if not any(line.split()[-1:]==['_avs_aivis_bert278_'+suffix] for line in symbols.splitlines()):raise ValueError('BERT bridge export missing '+suffix)
    for suffix in ('abi','run','pcm'):
        if not any(line.split()[-1:]==['_avs_aivis279_'+suffix] for line in symbols.splitlines()):raise ValueError('AIVMX bridge export missing '+suffix)
    if not any(line.split()[-1:]==['_avs_aivis_bert301_batch'] for line in symbols.splitlines()):raise ValueError('BERT batch export missing')
    if not any(line.split()[-1:]==['_avs_aivis_bert768_batch'] for line in symbols.splitlines()):raise ValueError('BERT provider export missing')
    if not any(line.split()[-1:]==['_avs_aivis300_batch'] for line in symbols.splitlines()):raise ValueError('AIVMX batch export missing')
    root=stage/RES;(root/MANIFEST).write_text(json.dumps({'abi':275,'files':files(root)},sort_keys=True),encoding='utf8');verify(stage)
def attach(ctx,bundle):
    stage=ctx.work/'Voice276/bundle';verify(stage)
    pairs=[(stage/'Frameworks'/(n+'.framework'),bundle/'Frameworks'/(n+'.framework')) for n in NAMES]+[(stage/RES,bundle/RES)]
    if any(dst.exists() or dst.is_symlink() for _,dst in pairs):raise ValueError('VOICEVOX bundle collision')
    for src,dst in pairs:shutil.copytree(src,dst)
    verify(bundle);print('[PASS] iOS VOICEVOX frameworks and resources attached before signing (runtime untested)',flush=True)
