"""Play-only on-demand diffusion; no network, signing or upload."""
import os,re,xml.etree.ElementTree as ET
from pathlib import Path
FEATURE='avs_diffusion'
SONAMES={'libavs_diffusion_e11.so','libavs_diffusion_vulkan291.so'}
ASSETS={'avs-diffusion289.json','avs-diffusion289-LICENSES.zip','avs-diffusion291-vulkan.json'}
CPU='lib/arm64-v8a/libavs_diffusion_e11.so'
def enabled():
    mode=os.environ.get('AVS_ANDROID_DISTRIBUTION','apk')
    if mode not in ('apk','play'):raise ValueError('AVS_ANDROID_DISTRIBUTION must be apk or play')
    return mode=='play'
def package_id():
    package=os.environ.get('AVS_ANDROID_PLAY_APPLICATION_ID','')
    if not re.fullmatch(r'[A-Za-z][A-Za-z0-9_]*(?:\.[A-Za-z][A-Za-z0-9_]*)+',package):raise ValueError('Provide the approved AVS_ANDROID_PLAY_APPLICATION_ID')
    return package
def output(app):
    return app/'build/app/outputs/bundle/release/app-release.aab'
def stage(app):
    package=package_id()
    root=app/'android'
    gradle=root/'app/build.gradle.kts'; settings=root/'settings.gradle.kts'
    manifest=root/'app/src/main/AndroidManifest.xml'
    raw=gradle.read_text(encoding='utf8'); config=settings.read_text(encoding='utf8'); xml=manifest.read_text(encoding='utf8')
    if (root/FEATURE).exists() or 'dynamicFeatures' in raw or f'include(":{FEATURE}")' in config:raise ValueError('Feature module already configured')
    raw,n=re.subn(r'(applicationId\s*=\s*)"[^"]+"',lambda m:m[1]+'"'+package+'"',raw)
    if n!=1:raise ValueError('Expected one base applicationId')
    # Unpublished candidate must never use Flutter's sample debug signer.
    raw,n=re.subn(r'(?m)^\s*signingConfig\s*=\s*signingConfigs\.getByName\("debug"\)\s*$', '',raw)
    if n!=1:raise ValueError('Expected one Flutter debug signing default')
    if xml.count('android:name="${applicationName}"')!=1:raise ValueError('Unexpected Flutter Application configuration')
    xml=xml.replace('android:name="${applicationName}"','android:name="com.google.android.play.core.splitcompat.SplitCompatApplication"',1)
    module=root/FEATURE; main=module/'src/main'
    appmain=root/'app/src/main'
    selected=[]
    for n in SONAMES:
        files=list((appmain/'jniLibs').glob('*/'+n))
        for f in files:
            if f.is_symlink() or f.parent.name!='arm64-v8a':raise ValueError('Unsupported diffusion ABI/layout')
            selected.append((f,main/'jniLibs'/f.parent.name/n))
    for n in ASSETS:
        f=appmain/'assets'/n
        if f.is_symlink() or not f.is_file():raise ValueError('Missing or linked diffusion asset: '+n)
        selected.append((f,main/'assets'/n))
    if not any(a.name=='libavs_diffusion_e11.so' for a,b in selected):raise ValueError('Missing diffusion CPU library')
    (main/'res/values').mkdir(parents=True)
    # The feature title belongs in the base resource table, as required by Play.
    resources=appmain/'res/values';resources.mkdir(parents=True,exist_ok=True)
    title=resources/'avs_diffusion_delivery.xml'
    if title.exists():raise ValueError('Existing feature title')
    title.write_text('<resources><string name="avs_diffusion_title">AVS Image Generation</string></resources>\n',encoding='utf8')
    (main/'AndroidManifest.xml').write_text('''<manifest xmlns:android="http://schemas.android.com/apk/res/android" xmlns:dist="http://schemas.android.com/apk/distribution">
  <dist:module dist:title="@string/avs_diffusion_title">
    <dist:delivery><dist:on-demand /></dist:delivery>
    <dist:fusing dist:include="false" />
  </dist:module>
</manifest>
''',encoding='utf8')
    (module/'build.gradle.kts').write_text('''plugins { id("com.android.dynamic-feature") }
android {
    namespace = "'''+package+'''.diffusion"
    compileSdk = project(":app").extensions.getByType<com.android.build.api.dsl.ApplicationExtension>().compileSdk
    ndkVersion = project(":app").extensions.getByType<com.android.build.api.dsl.ApplicationExtension>().ndkVersion
    packaging { jniLibs { keepDebugSymbols += setOf("**/libavs_diffusion_e11.so", "**/libavs_diffusion_vulkan291.so") } }
}
dependencies { implementation(project(":app")) }
''',encoding='utf8')
    for f,to in selected:
        to.parent.mkdir(parents=True,exist_ok=True);f.replace(to)
    # Derive the same Android Gradle Plugin version as the base module.
    m=re.search(r'id\("com\.android\.application"\)\s+version\s+"([^"]+)"\s+apply false',config)
    if not m:raise ValueError('Cannot find Android Gradle Plugin version')
    marker=m[0];config=config.replace(marker,marker+'\n    id("com.android.dynamic-feature") version "'+m[1]+'" apply false',1)
    gradle.write_text(raw+'\nandroid { dynamicFeatures += setOf(":avs_diffusion") }\ndependencies { implementation("com.google.android.play:feature-delivery:2.1.0") }\n',encoding='utf8')
    settings.write_text(config+'\ninclude(":avs_diffusion")\n',encoding='utf8')
    manifest.write_text(xml,encoding='utf8')

class PackageView:
    """Reuse existing APK payload gates over the verified AAB module layout."""
    def __init__(self,z):
        self.z=z; self.map={}
        names=z.namelist()
        if len(set(names))!=len(names):raise ValueError('Duplicate AAB entry')
        for n in names:
            if n.startswith('base/'):
                key=n[5:]
                if key in ('lib/arm64-v8a/'+s for s in SONAMES) or key in ('assets/'+s for s in ASSETS):raise ValueError('Diffusion leaked into Play base module')
            elif n.startswith(FEATURE+'/'):
                key=n[len(FEATURE)+1:]
                if key.startswith(('assets/','lib/')) and not (key in ('lib/arm64-v8a/'+s for s in SONAMES) or key in ('assets/'+s for s in ASSETS)):
                    raise ValueError('Unexpected optional feature payload')
            else:continue
            if key.startswith(('lib/','assets/')):
                if key in self.map:raise ValueError('Duplicate staged payload path')
                self.map[key]=n
        if CPU not in self.map or any('assets/'+a not in self.map for a in ASSETS) or any(n not in names or z.getinfo(n).file_size==0 for n in ('BundleConfig.pb','base/manifest/AndroidManifest.xml','base/dex/classes.dex',FEATURE+'/manifest/AndroidManifest.xml')):
            raise ValueError('Incomplete Play AAB structure')
        if not re.fullmatch(rb'dex\n[0-9]{3}\x00',z.read('base/dex/classes.dex')[:8]):raise ValueError('Invalid Play base DEX')
    def namelist(self):return list(self.map)
    def read(self,n):return self.z.read(self.map[n])
    def open(self,n):return self.z.open(self.map[n])
    def getinfo(self,n):return self.z.getinfo(self.map[n])
    def testzip(self):return self.z.testzip()


def bundletool_jar():
    from android_play_preflight import BUNDLETOOL_SHA256,bundle_digest
    selected=os.environ.get('AVS_ANDROID_PLAY_BUNDLETOOL','')
    jar=Path(selected)
    if not jar.is_absolute() or not jar.is_file() or jar.is_symlink() or bundle_digest(jar)!=BUNDLETOOL_SHA256:
        raise ValueError('Provide pinned official bundletool via AVS_ANDROID_PLAY_BUNDLETOOL')
    return jar


def validate_bundletool(path):
    import subprocess
    jar=bundletool_jar()
    java=Path(os.environ['JAVA_HOME'])/'bin'/('java.exe' if os.name=='nt' else 'java') if os.environ.get('JAVA_HOME') else 'java'
    args=[java,'-jar',jar]; bundle='--bundle='+str(path)
    subprocess.run([*args,'validate',bundle],check=True)
    def manifest(module):
        return ET.fromstring(subprocess.check_output([*args,'dump','manifest',bundle,'--module='+module]))
    if manifest('base').get('package')!=package_id():raise ValueError('AAB package mismatch')
    ns='{http://schemas.android.com/apk/distribution}'
    feature=manifest(FEATURE)
    if feature.get('split')!=FEATURE or feature.find(ns+'module/'+ns+'delivery/'+ns+'on-demand') is None:
        raise ValueError('AAB feature is not on-demand')
