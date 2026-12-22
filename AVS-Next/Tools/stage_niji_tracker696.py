"""Stage a TRUSTED, locally built nijiexpose desktop SDK and pinned model.
No downloads or execution of the input files. Destination is the AVS data root,
not the canonical source. Requires the user's own upstream build distribution.
"""
import argparse,hashlib,json,shutil,tempfile,zipfile
from pathlib import Path

MODEL_SHA='64184e229b263107bc2b804c6625db1341ff2bb731874b0bcc2fe6544e0bc9ff'
FILES={'windows':('nijiexpose_embedded_tracker.dll','SDL3.dll'),'linux':('libnijiexpose_embedded_tracker.so','libSDL3.so.0')}

def stage(data_root,platform,tracker,sdl,upstream):
    tracker,sdl,upstream=map(Path,(tracker,sdl,upstream))
    root=Path(data_root)/'NijiTracker';dest=root/platform
    if platform not in FILES:raise ValueError('Desktop SDK is supported for windows/linux only')
    if dest.exists():raise FileExistsError(f'{dest}: stop AVS and remove or rename the previous SDK first')
    root.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(dir=root) as tmp:
        p=Path(tmp)/platform;p.mkdir()
        for src,name in zip((tracker,sdl),FILES[platform]):
            if not src.is_file():raise FileNotFoundError(src)
            shutil.copyfile(src,p/name)
        with zipfile.ZipFile(upstream) as z:
            prefix='nijiexpose-main/vendor/nijitrack/models/'
            info=z.getinfo(prefix+'face_landmarker.task')
            if info.file_size>16*1024*1024:raise ValueError('Face model size limit')
            model=z.read(info)
            if hashlib.sha256(model).hexdigest()!=MODEL_SHA:raise ValueError('Pinned face model checksum mismatch')
            (p/'face_landmarker.task').write_bytes(model)
            (p/'LICENSE.model.txt').write_bytes(z.read(prefix+'LICENSE.apache-2.0'))
        (p/'stage.json').write_text(json.dumps({'schema':1,'platform':platform,'modelSha256':MODEL_SHA,'note':'Locally supplied native binaries; not AVS-verified'},indent=2)+'\n')
        p.rename(dest)
    return dest

if __name__=='__main__':
    a=argparse.ArgumentParser(description=__doc__)
    a.add_argument('--data-root',required=True,type=Path);a.add_argument('--platform',required=True,choices=FILES)
    a.add_argument('--tracker',required=True,type=Path);a.add_argument('--sdl',required=True,type=Path);a.add_argument('--upstream-zip',required=True,type=Path)
    n=a.parse_args();print(stage(n.data_root,n.platform,n.tracker,n.sdl,n.upstream_zip))
