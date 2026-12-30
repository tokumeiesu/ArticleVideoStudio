"""Stage the foreground Play SplitCompat channel only in the Play bundle."""
from pathlib import Path
import re


def install_play_diffusion_activity(app):
    roots=list((app/'android/app/src/main/kotlin').rglob('MainActivity.kt'))
    if len(roots)!=1:
        raise ValueError('Expected one Android Flutter MainActivity for Play delivery')
    activity=roots[0]
    original=activity.read_text(encoding='utf8')
    match=re.search(r'^package ([A-Za-z_][A-Za-z0-9_.]*)\s*$',original,re.M)
    if match is None or 'avsPlayDiffusion:' in original or 'override fun attachBaseContext(' in original:
        raise ValueError('Unsupported or already patched Android activity')
    kotlin=Path(__file__).with_name('AvsPlayDiffusion.kt').read_text(encoding='utf8')
    if re.search(r'^package\s',kotlin,re.M):
        raise ValueError('Play channel template must not set a package')
    hooks={
      'class MainActivity : FlutterActivity() {':'''class MainActivity : FlutterActivity() {
    private var avsPlayDiffusion: AvsPlayDiffusion? = null
    override fun attachBaseContext(newBase: android.content.Context) {
        super.attachBaseContext(newBase)
        com.google.android.play.core.splitcompat.SplitCompat.installActivity(this)
    }''',
      '        super.configureFlutterEngine(flutterEngine)':'''        super.configureFlutterEngine(flutterEngine)
        avsPlayDiffusion?.close()
        avsPlayDiffusion = AvsPlayDiffusion(this, flutterEngine.dartExecutor.binaryMessenger)''',
      '        super.cleanUpFlutterEngine(flutterEngine)':'''        avsPlayDiffusion?.close()
        avsPlayDiffusion = null
        super.cleanUpFlutterEngine(flutterEngine)''',
    }
    for point, snippet in hooks.items():
        if original.count(point)!=1:
            raise ValueError('Unexpected Flutter lifecycle hook: '+point.strip())
        original=original.replace(point,snippet)
    helper=activity.with_name('AvsPlayDiffusion.kt')
    with helper.open('x',encoding='utf8') as stream:
        stream.write('package '+match[1]+'\n'+kotlin)
    activity.write_text(original,encoding='utf8')
