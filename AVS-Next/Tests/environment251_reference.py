"""Execute actual FFmpeg smoke-probe argv; inspect shared wiring. Not Flutter runtime."""
import re,subprocess,tempfile,shutil,json
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1];F=ROOT/'Flutter/lib'
s=(F/'environment_media.dart').read_text()
# Extract literal argument lists directly from Dart's smoke test.
for tool in ('ffmpeg','ffprobe'):assert shutil.which(tool),tool
with tempfile.TemporaryDirectory() as tmp:
 sample=str(Path(tmp)/'test.wav')
 for exe,variable in [('ffmpeg','ffmpeg'),('ffprobe','probe')]:
  raw=re.search(r'await _execute\('+variable+r',\[(.*?)\]\)',s).group(1)
  args=[sample if token.strip()=='sample' else token.strip()[1:-1] for token in raw.split(',')]
  result=subprocess.run([exe,*args],capture_output=True,text=True,check=True)
  if exe=='ffprobe':assert 'sample_rate=48000' in result.stdout and 'channels=2' in result.stdout and 'codec_name=pcm_s16le' in result.stdout
 assert Path(sample).stat().st_size>100
 print('[PASS] actual FFmpeg / FFprobe smoke argv: PCM16 48 kHz stereo')
for target in ('Windows','Linux','macOS','Android','iOS'):
 a=(ROOT/'Adapters'/target/'native_library.dart').read_text()
 assert 'environmentPythonCandidates()' in a and 'environmentMediaInstallCommand()' in a
 if target in ('Android','iOS'):assert 'environmentMediaInstallCommand()=>null' in a and 'environmentPythonCandidates()=>const []' in a
 else:assert {'Windows':'Gyan.FFmpeg','Linux':'/usr/bin/pkexec','macOS':'/opt/homebrew/bin/brew'}[target] in a
print('[PASS] fixed target setup plans (static, not executed)')
main=(F/'main.dart').read_text();assert main.count('await prepareMediaWithSetup(')==3 and 'on MediaEnvironmentMissing' in main and 'showEnvironmentSetup(ctx,jobs:jobs)' in main and 'const EnvironmentSetupButton()' not in main
runtime=(F/'daw_runtime.dart').read_text();assert runtime.count('await _ensureDawPython(context)')==7 and 'environmentTasks.run<bool>(dawEnvironment' in runtime and 'FileLock.exclusive' in runtime
bank=(F/'daw_soundfont_setup.dart').read_text();assert '_localBank(root)' in bank and 'await _verifyBlob(lf' in bank and 'inspect_daw_sound_font' in bank
ui=(F/'environment_setup.dart').read_text();assert "setupDiffusion(context,model:true,requestedBackend:'cpu')" in ui and 'setupDiffusion(context,model:true,requestedBackend:diffusionGpuBackend)' in ui and 'if(diffusionGpuBackend!=null)diffusionGpuEnvironment' in ui and 'internalWorkflowBridgeAvailable' in ui and 'busy?null' in ui
print('[PASS] setup entry / retry / verified cache / unsupported state wiring (static)')
