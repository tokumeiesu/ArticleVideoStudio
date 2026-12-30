"""Write a verified local Play bundle receipt without calling it an APK."""
import json
import re
from pathlib import Path
import tempfile

from build_speed import atomic_copy, digest, linked


def publish_local_bundle(artifact, output, version):
    artifact, output = Path(artifact), Path(output)
    if (artifact.suffix.lower() != '.aab' or linked(artifact)
            or not artifact.is_file() or not artifact.stat().st_size):
        raise ValueError('Expected a verified Android App Bundle')
    if not re.fullmatch(r'[0-9A-Za-z][0-9A-Za-z._-]{0,79}', version):
        raise ValueError('Invalid local bundle version')
    if linked(output.parent) or linked(output):
        raise ValueError('Linked Play candidate destination')
    output.mkdir(parents=True, exist_ok=False)
    name='AVS-Next-'+version+'-Play-LOCAL-CANDIDATE.aab'
    sha=digest(artifact)
    with tempfile.TemporaryDirectory(dir=output, prefix='.stage-') as temporary:
        staged=Path(temporary)/name
        atomic_copy(artifact,staged)
        if digest(staged)!=sha or digest(artifact)!=sha:
            raise ValueError('Play candidate changed during copy')
        (staged).rename(output/name)
    receipt={'format':'AAB','status':'GENERATED_LOCAL_CANDIDATE','path':name,'sha256':sha,
             'bytes':(output/name).stat().st_size,'signature':'not-attested',
             'runtimeVerified':False,'storeReady':False,'uploaded':False}
    (output/'play-bundle.json').write_text(json.dumps(receipt,indent=2)+'\n',encoding='utf8')
    return receipt
