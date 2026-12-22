from adapter_support import prepare_apple, verify_apple
import importlib.util,sys,os
from pathlib import Path

def load_bundle(name):
    folder=Path(__file__).resolve().parent
    sys.path.insert(0,str(folder));previous=sys.dont_write_bytecode;sys.dont_write_bytecode=True
    try:
        for module_name in ('ios_ditto','ios_python_bundle','ios_native496','torch_acquire503','torch_framework504','torch_source505','python_build264','whisper_build273','apple_voice_bundle','apple_ai_bundle','voice_build276'):sys.modules.pop(module_name,None)
        spec=importlib.util.spec_from_file_location(name,folder/(name+'.py'));mod=importlib.util.module_from_spec(spec);spec.loader.exec_module(mod);return mod
    finally:sys.path.remove(str(folder));sys.dont_write_bytecode=previous

def python_bundle():return load_bundle('python_build264')
def whisper_bundle():return load_bundle('whisper_build273')

def llama_bundle():return load_bundle("llama_build274")

def voice_bundle():return load_bundle("voice_build276")

def diffusion_bundle():return load_bundle("diffusion_build290")

def prepare(ctx):
    prepare_apple(ctx, 'ios')
    load_bundle('niji_ios705').prepare(ctx)
    python_bundle().prepare(ctx)
    whisper_bundle().prepare(ctx)
    llama_bundle().prepare(ctx)
    voice_bundle().prepare(ctx)
    diffusion_bundle().prepare(ctx)
    # AVS_NEXT_OPENUTAU_IOS: auto (default), 0 (disabled), 1 (required).
    import mobile_openutau315
    mobile_openutau315.prepare('ios',ctx)

def build(ctx):
    ctx.run(ctx.flutter,'build','ios','--release','--no-codesign',*load_bundle('niji_ios705').flags(ctx),cwd=ctx.app)
    bundle=verify_apple(ctx,'ios');load_bundle('niji_ios705').attach(ctx,bundle);python_bundle().attach(ctx,bundle);whisper_bundle().attach(ctx,bundle);llama_bundle().attach(ctx,bundle);voice_bundle().attach(ctx,bundle);diffusion_bundle().attach(ctx,bundle)
    if (ctx.work/"OpenUtau312").exists():
        import ios_openutau312
        ios_openutau312.attach(ctx.work/"OpenUtau312",bundle)

def verify(ctx):
    bundle=verify_apple(ctx,'ios');load_bundle('niji_ios705').verify(ctx,bundle);python_bundle().verify_resources(bundle);whisper_bundle().verify(bundle);llama_bundle().verify(bundle);voice_bundle().verify(bundle);diffusion_bundle().verify(bundle)
    if (ctx.work/"OpenUtau312").exists():
        import ios_openutau312
        ios_openutau312.verify_attached(ctx.work/"OpenUtau312",bundle)
    elif any((p.exists() or p.is_symlink()) for p in (bundle/"Frameworks/AvsOpenUtau.framework",bundle/"Frameworks/avs_mobwl.framework",bundle/"AvsOpenUtau312Notices")):
        raise RuntimeError("Unverified OpenUtau framework or receipt in default iOS bundle")
    return bundle
