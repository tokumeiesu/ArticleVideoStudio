import sys,zipfile,hashlib
from pathlib import Path
markers={'SpeechService.cs':['audio_query','synthesis','AllowAutoRedirect = false','UseProxy = false','speedScale','volumeScale'], 'WorkspaceWindow.LocalTtsR117.cs':['Enumerable.Range(1,6)','自分で作成','会話編集','話者・モデル'], 'StudioSpeechProvidersR141ifix14a.cs':['Provider+":"+Id','AivisSession','ReadVvm'], 'WorkspaceWindow.AiCenterR134.cs':['BuildRuntimeHomeR141ifix9','AIジョブ管理'], 'ProductionJobs.cs':['ProductionJobs']}
with zipfile.ZipFile(sys.argv[1]) as z:
 for name,terms in markers.items():
  b=z.read('Source/Common/'+name);s=b.decode('utf-8-sig');assert all(t in s for t in terms),name;assert b==(Path(sys.argv[2])/name).read_bytes();print('[PASS] original speech source',name,hashlib.sha256(b).hexdigest())
