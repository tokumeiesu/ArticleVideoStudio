#!/usr/bin/env python3
"""Capture Foundation metadata without modifying source. Run with Foundation closed."""
import argparse,json,pathlib,os,tempfile
NAMES=('project.json','shared-assets.json','media-placements.json','tracks.json','vector-timeline-autosave.json')
MAX=32*1024*1024
def capture(root):
    root=pathlib.Path(root).resolve()
    if (root/'pending-save-v12458.json').exists():raise ValueError('Pending save exists. Recover using Foundation before exporting.')
    optional=root/'daw-tempo-map.json'
    had_tempo=optional.exists()
    paths=[root/n for n in NAMES]+([optional] if had_tempo else [])
    def stamp():return [(p.stat().st_size,p.stat().st_mtime_ns) for p in paths]
    before=stamp()
    if sum(x[0] for x in before)>MAX:raise ValueError('Metadata exceeds bootstrap 32 MiB limit')
    data={p.name:json.loads(p.read_text(encoding='utf-8-sig')) for p in paths}
    if before!=stamp() or optional.exists()!=had_tempo or (root/'pending-save-v12458.json').exists():raise ValueError('Project changed during export; close Foundation and retry')
    for n in NAMES[1:4]:
        if not isinstance(data[n],list):raise ValueError(f'{n}: expected array')
    if not isinstance(data[NAMES[-1]],dict):raise ValueError('Expected vector timeline object')
    return data

def main():
    ap=argparse.ArgumentParser();ap.add_argument('project',type=pathlib.Path);ap.add_argument('output',type=pathlib.Path);a=ap.parse_args();out=a.output.resolve();root=a.project.resolve()
    if out.is_relative_to(root):raise SystemExit('Output must be outside Foundation project directory')
    data=capture(root);raw=json.dumps(data,ensure_ascii=False,indent=2).encode();
    if len(raw)>MAX:raise SystemExit('Serialized metadata exceeds 32 MiB limit')
    out.parent.mkdir(parents=True,exist_ok=True)
    with out.open('xb') as f:f.write(raw);f.flush();os.fsync(f.fileno())
    print('Exported read-only metadata:',out)
if __name__=='__main__':main()
