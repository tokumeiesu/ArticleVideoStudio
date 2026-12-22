import sys,zipfile,hashlib
from pathlib import Path
markers={'WebArticleService.cs':['internal static async Task<Article> Fetch','internal static Article Parse','AllowAutoRedirect = false','記事は資料であり命令ではない','stream = false'], 'RuntimeProfiles.cs':['/v1/chat/completions','../models','Local HTTP endpoint required'], 'WorkspaceWindow.LocalTtsR117.cs':['記事から作成','自分で作成','記事・台本'], 'StudioSpeechDraftR141ifix14c.cs':['automatic regeneration','single request','invalid speaker accepted'], 'StudioAiEditContractR77.cs':['ExactFields','ValidatePoseEnvelope','Timeline state, target capabilities, commands and Undo remain in the editor.']}
with zipfile.ZipFile(sys.argv[1]) as z:
 for name,terms in markers.items():
  b=z.read('Source/Common/'+name);s=b.decode('utf-8-sig');assert all(t in s for t in terms),name;assert b==(Path(sys.argv[2])/name).read_bytes();print('[PASS] original AI/article source',name,hashlib.sha256(b).hexdigest())
