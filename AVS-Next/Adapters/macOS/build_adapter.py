from adapter_support import prepare_apple, verify_apple

def ensure_webview_deployment491(app):
    import re
    project=app/'macos/Runner.xcodeproj/project.pbxproj'
    text=project.read_text(encoding='utf8')
    def minimum(match):
        v=match.group(1)
        return 'MACOSX_DEPLOYMENT_TARGET = '+('11.0' if int(v.split('.')[0])<11 else v)+';'
    text,count=re.subn(r'MACOSX_DEPLOYMENT_TARGET\s*=\s*([0-9]+(?:\.[0-9]+)*)\s*;',minimum,text)
    if not count:raise RuntimeError('Missing macOS deployment target in generated runner')
    project.write_text(text,encoding='utf8')
    pod=app/'macos/Podfile'
    if pod.is_file():
        text=pod.read_text(encoding='utf8')
        text=re.sub(r"(platform\s+:osx,\s*['\"])([0-9]+(?:\.[0-9]+)*)(['\"])",lambda m:m[1]+('11.0' if int(m[2].split('.')[0])<11 else m[2])+m[3],text)
        pod.write_text(text,encoding='utf8')

def prepare(ctx):
    ensure_webview_deployment491(ctx.app)
    prepare_apple(ctx, 'macos')

def build(ctx):
    ctx.run(ctx.flutter,'build','macos','--release',*[],cwd=ctx.app)

def verify(ctx):
    return verify_apple(ctx, 'macos')
