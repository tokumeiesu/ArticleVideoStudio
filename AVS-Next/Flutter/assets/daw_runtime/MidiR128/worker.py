"""Create a USTX 0.7 derivative from the existing R121 score, not a new editor format."""
import argparse, json, sys, math
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'MidiR121'))
import worker as base

def convert(d,config):
    base.validate(d);base.fields(config,'schema singer phonemizer source license lyrics');base.integer(config['schema'],1,1)
    for k in ('singer','phonemizer','source','license'):
        v=config[k]
        if type(v) is not str or not v.strip() or len(v)>1024 or any(ord(c)<32 for c in v):base.fail('invalid '+k)
    notes=sorted(d['notes'],key=lambda n:(n['start'],n['id']))
    if not notes or len(notes)>4096 or any(n['channel']==9 for n in notes):base.fail('nonempty non-percussion vocal score required')
    if len({n['channel'] for n in notes})!=1:base.fail('select one vocal MIDI channel')
    # Exact time conversion only, never silently round notes or tempo positions.
    def tick(x):
        q,r=divmod(x*480,d['ppq'])
        if r or q>base.MAX_TICK-1920:base.fail('position is not exactly representable at 480 PPQ')
        return q
    rows=config['lyrics'];mapping={}
    if type(rows) is not list or len(rows)!=len(notes):base.fail('one lyric per note required')
    for r in rows:
        base.fields(r,'noteId lyric alias');i=base.integer(r['noteId'],1,2**31-1)
        v=r['lyric'];a=r['alias']
        if i in mapping or type(v) is not str or not v.strip() or len(v)>256 or any(ord(c)<32 for c in v) or type(a) is not str or len(a)>256:base.fail('invalid lyric')
        mapping[i]=v
    if set(mapping)!={n['id'] for n in notes}:base.fail('lyric note ID mismatch')
    out=[];prev=0
    for n in notes:
        s=tick(n['start']);e=tick(n['start']+n['duration'])
        if s<prev or e-s<10:base.fail('overlapping or empty vocal notes')
        prev=e;out.append(dict(position=s,duration=e-s,tone=n['pitch'],lyric=mapping[n['id']],pitch=dict(data=[dict(x=-40,y=0,shape='io'),dict(x=40,y=0,shape='io')],snap_first=True),vibrato=dict(length=0,period=180,depth=35,**{'in':20,'out':20},shift=0,drift=0,vol_link=0),phoneme_expressions=[],phoneme_overrides=[]))
    tempos=[dict(position=tick(t['tick']),bpm=60_000_000/t['usPerQuarter']) for t in d['tempos']]
    if any(not 20<=t['bpm']<=400 for t in tempos):base.fail('vocal tempo outside 20–400 BPM')
    if base.seconds(d,max(n['start']+n['duration'] for n in notes))>600:base.fail('vocal duration exceeds 600 seconds')
    return dict(name='AVS vocal derivative',ustx_version='0.7',resolution=480,expressions={},time_signatures=[dict(bar_position=0,beat_per_bar=4,beat_unit=4)],tempos=tempos,tracks=[dict(singer=config['singer'],phonemizer=config['phonemizer'],track_name='AVS vocal',mute=False,solo=False,volume=0,pan=0)],voice_parts=[dict(name='AVS vocal',track_no=0,position=0,duration=prev+480,notes=out,curves=[])],wave_parts=[])

def main():
    p=argparse.ArgumentParser();p.add_argument('mode',choices=['openutau-project']);p.add_argument('input',type=Path);p.add_argument('output',type=Path);p.add_argument('--extra',type=Path,required=True);a=p.parse_args()
    d=base.load(a.input);config=base.load(a.extra);project=convert(d,config)
    # JSON flow syntax is a YAML 1.2 subset. Actual YamlDotNet load must be verified in Core.
    base.save_json(a.output,project)
    print(json.dumps(dict(scoreSha256=base.digest(d),notes=len(d['notes']),source=config['source'],license=config['license'],noteIds=[n['id'] for n in sorted(d['notes'],key=lambda n:(n['start'],n['id']))],warning='USTX derivative only; MIDI velocity/program and CV alias are not mapped; OpenUtau phonemizer chooses phonemes'),ensure_ascii=False))
if __name__=='__main__':
    try:main()
    except Exception as e:print(str(e),file=sys.stderr);sys.exit(1)
