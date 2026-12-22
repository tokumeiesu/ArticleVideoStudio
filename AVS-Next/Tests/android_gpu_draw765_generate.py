from pathlib import Path
import sys
root=Path(sys.argv[1])
s=(root/'Adapters/Android/AvsGpuPreview381.cpp').read_text(encoding='utf8')
start=s.index('struct Draw {');end=s.index('\njlong open(',start)
mock=(root/'Tests/android_gpu_draw765.mock.cpp').read_text(encoding='utf8')
assert mock.count('__PRODUCTION_DRAW__')==1
Path(sys.argv[2]).write_text(mock.replace('__PRODUCTION_DRAW__',s[start:end]),encoding='utf8')