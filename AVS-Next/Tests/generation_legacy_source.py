import sys,zipfile,hashlib
from pathlib import Path
markers={'ComfyImageService.cs':['Prepare(string json','history/','prompt_id','view?filename=','class_type'], 'TranscriptionV12411.cs':['verbose_json','segments','Srt(Segment[]','16000'], 'MediaAnalysisService.cs':['silencedetect=noise=-35dB:d=0.5','pts_time','Parse(double duration']}
with zipfile.ZipFile(sys.argv[1]) as z:
 for name,terms in markers.items():
  b=z.read('Source/Common/'+name);s=b.decode('utf-8-sig');assert all(t in s for t in terms),name;assert b==(Path(sys.argv[2])/name).read_bytes();print('[PASS] original generation/analysis source',name,hashlib.sha256(b).hexdigest())
