"""Resolve staged Runner metadata without inventing signing identities."""
import plistlib, re
from pathlib import Path

def resolve(value, settings):
    if isinstance(value, dict): return {k:resolve(v,settings) for k,v in value.items()}
    if isinstance(value, list): return [resolve(v,settings) for v in value]
    if not isinstance(value,str): return value
    pattern = re.compile(r'\$\(([^)]+)\)|\$\{([^}]+)\}')
    def expand(text, stack=()):
        def sub(m):
            key=m.group(1) or m.group(2)
            if key in stack: raise ValueError('Cyclic build setting: '+key)
            if key not in settings: raise ValueError('Unresolved build setting: '+key)
            return expand(str(settings[key]), stack+(key,))
        return pattern.sub(sub,text)
    return expand(value)

def stage(app,target,dest,out):
    runner=app/target/'Runner'
    info=plistlib.loads((runner/'Info.plist').read_bytes())
    settings={'PRODUCT_MODULE_NAME':'Runner','EXECUTABLE_NAME':'Runner','PRODUCT_NAME':'AVS','PRODUCT_BUNDLE_IDENTIFIER':'','DEVELOPMENT_LANGUAGE':'en'}
    configs=list((app/target).rglob('*.xcconfig'))
    generated = [p for p in configs if p.name in ('Generated.xcconfig','Flutter-Generated.xcconfig')]
    for p in generated:
        for key,value in re.findall(r'(?m)^\s*([A-Z_][A-Z_0-9]*)\s*=\s*([^\n]+)',p.read_text(encoding='utf8')):
            if key in ('FLUTTER_BUILD_NAME','FLUTTER_BUILD_NUMBER'):
                value=value.strip()
                if key in settings and settings[key]!=value: raise ValueError('Conflicting generated setting: '+key)
                settings[key]=value
    project=app/target/'Runner.xcodeproj/project.pbxproj'
    for key in ('PRODUCT_BUNDLE_IDENTIFIER','PRODUCT_COPYRIGHT','FLUTTER_BUILD_NAME','FLUTTER_BUILD_NUMBER'):
        values=set()
        for p in [*configs,project]:
            if p.is_file():
                values.update(v.strip().strip('"') for v in re.findall(r'(?m)^\s*'+key+r'\s*=\s*([^;\n]+)',p.read_text(encoding='utf8')) if '$' not in v and '.RunnerTests' not in v)
        if key not in settings or not settings[key]:
            if len(values)==1: settings[key]=values.pop()
    if not settings['PRODUCT_BUNDLE_IDENTIFIER']: raise ValueError('Missing or ambiguous bundle identifier')
    settings['MACOSX_DEPLOYMENT_TARGET']='12.0'; settings['IPHONEOS_DEPLOYMENT_TARGET']='16.0'
    info=resolve(info,settings)
    if target=='macos':
        info.pop('NSMainNibFile',None)
    else:
        info.pop('UIMainStoryboardFile',None)
        info.pop('UILaunchStoryboardName',None)
        info.update(UILaunchScreen={},MinimumOSVersion='16.0',UIDeviceFamily=[1,2],CFBundleSupportedPlatforms=['iPhoneOS'])
        scenes=info.get('UIApplicationSceneManifest',{}).get('UISceneConfigurations',{})
        for scene in scenes.get('UIWindowSceneSessionRoleApplication',[]):
            scene.pop('UISceneStoryboardFile',None)
    info.update(CFBundleExecutable='Runner',CFBundlePackageType='APPL')
    if not info.get('CFBundleIdentifier'): raise ValueError('Missing bundle identifier')
    path=dest/('Info.plist' if target=='ios' else 'Contents/Info.plist')
    path.parent.mkdir(parents=True,exist_ok=True); path.write_bytes(plistlib.dumps(info))
    candidates=[runner/'Release.entitlements',runner/'Runner.entitlements']
    found=[p for p in candidates if p.is_file()]
    if len(found)>1: raise ValueError('Ambiguous release entitlements')
    ent=out/'Runner.release.entitlements'; ent.unlink(missing_ok=True)
    if found: ent.write_bytes(plistlib.dumps(resolve(plistlib.loads(found[0].read_bytes()),settings)))
    return ent if found else None
