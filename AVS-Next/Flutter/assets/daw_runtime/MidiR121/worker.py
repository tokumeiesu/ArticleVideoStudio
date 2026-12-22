"""AVS MIDI editing prototype. No dependencies, no network, no external synthesizer.
Strict note/tempo/program subset of SMF, originals remain untouched.
"""
import argparse, hashlib, json, math, struct, wave, array, sys
from pathlib import Path
MAX_BYTES=4*1024*1024
MAX_NOTES=4096
MAX_TICK=0x0fffffff

def fail(s): raise ValueError(s)
def integer(x,lo,hi):
    if type(x) is not int or not lo<=x<=hi: fail('integer out of range')
    return x

def unique(pairs):
    d={}
    for k,v in pairs:
        if k in d: fail('duplicate JSON key')
        d[k]=v
    return d

def load(p):
    with open(p,'rb') as f: b=f.read(MAX_BYTES+1)
    if len(b)>MAX_BYTES: fail('input too large')
    return json.loads(b,object_pairs_hook=unique,parse_constant=lambda s:fail('nonfinite JSON'))

def fields(x,keys):
    if type(x) is not dict or set(x)!=set(keys.split()): fail('unexpected fields')

def validate(d):
    fields(d,'schema ppq tempos notes')
    integer(d['schema'],1,1); integer(d['ppq'],1,32767)
    if not isinstance(d['tempos'],list) or not 1<=len(d['tempos'])<=1024: fail('tempo count')
    prev=-1
    for t in d['tempos']:
        fields(t,'tick usPerQuarter'); tick=integer(t['tick'],0,MAX_TICK); integer(t['usPerQuarter'],1,0xffffff)
        if tick<=prev: fail('tempo order');
        prev=tick
    if d['tempos'][0]['tick']!=0: fail('initial tempo required')
    if not isinstance(d['notes'],list) or len(d['notes'])>MAX_NOTES: fail('note count')
    ids=set(); groups={}; programs={}
    for n in d['notes']:
        fields(n,'id start duration pitch velocity channel program')
        i=n['id']; integer(i,1,2**31-1)
        if i in ids: fail('duplicate note id')
        ids.add(i); s=integer(n['start'],0,MAX_TICK); l=integer(n['duration'],1,MAX_TICK)
        if s+l>MAX_TICK: fail('note end overflow')
        p=integer(n['pitch'],0,127); integer(n['velocity'],1,127); c=integer(n['channel'],0,15); pr=integer(n['program'],0,127)
        if c in programs and programs[c]!=pr: fail('multiple programs per channel unsupported')
        programs[c]=pr; groups.setdefault((c,p),[]).append((s,s+l))
    for g in groups.values():
        prev=-1
        for s,e in sorted(g):
            if s<prev: fail('overlapping identical channel/pitch')
            prev=e
    return d

def canonical(d): return json.dumps(validate(d),sort_keys=True,separators=(',',':'),ensure_ascii=False).encode()
def digest(d): return hashlib.sha256(canonical(d)).hexdigest()

def vlq(n):
    integer(n,0,MAX_TICK); b=[n&127]; n>>=7
    while n: b.append((n&127)|128); n>>=7
    return bytes(reversed(b))

def parse_smf(data):
    if len(data)>MAX_BYTES or len(data)<14 or data[:8]!=b'MThd\0\0\0\6': fail('SMF header')
    fmt,tracks,ppq=struct.unpack('>HHH',data[8:14]); integer(ppq,1,32767)
    if fmt not in (0,1) or not 1<=tracks<=128 or (fmt==0 and tracks!=1): fail('SMF format/tracks')
    pos=14; tempos={}; notes=[]; warnings={"Editable derivative flattens tracks and does not preserve release velocity or trailing silence"}; events=[]
    for tr in range(tracks):
        if data[pos:pos+4]!=b'MTrk' or pos+8>len(data): fail('track header')
        size=struct.unpack('>I',data[pos+4:pos+8])[0]; pos+=8; end=pos+size
        if end>len(data): fail('truncated track')
        tick=0; running=None; ended=False
        def take(n):
            nonlocal pos
            if pos+n>end: fail('truncated event')
            b=data[pos:pos+n];pos+=n;return b
        def read_vlq():
            n=0
            for _ in range(4):
                b=take(1)[0]; n=(n<<7)|(b&127)
                if b<128:return n
            fail('invalid VLQ')
        while pos<end:
            tick+=read_vlq();integer(tick,0,MAX_TICK)
            b=take(1)[0]
            if b<128:
                if running is None:fail('invalid running status')
                status=running;pos-=1
            else:status=b
            if status==255:
                running=None;typ=take(1)[0]; payload=take(read_vlq())
                if typ==47:
                    if payload or pos!=end:fail('invalid end of track')
                    ended=True;break
                if typ==81:
                    if len(payload)!=3:fail('tempo length')
                    u=integer(int.from_bytes(payload,'big'),1,0xffffff)
                    if tick in tempos and tempos[tick]!=u:fail('conflicting tempo')
                    tempos[tick]=u
                elif typ in (1,2,3,4,5,6,7,8,9,0,32,33,88,89):warnings.add('SMF metadata omitted from editable derivative (original preserved)')
                else:fail(f'unsupported meta event {typ}')
            elif 0x80<=status<=0xef:
                running=status;kind=status>>4;c=status&15
                p=take(1)[0]; integer(p,0,127)
                if kind==12:events.append((tick,tr,len(events),c,kind,p,0))
                elif kind in (8,9):
                    v=take(1)[0];integer(v,0,127);events.append((tick,tr,len(events),c,kind,p,v))
                else:fail('unsupported control/pitch bend/pressure event; source unchanged')
            else:fail('unsupported system event')
            if len(events)>MAX_NOTES*2+16:fail('too many events')
        if not ended:fail('missing end of track')
    if pos!=len(data):fail('trailing file data')
    active={};programs={};seen=set()
    for t,tr,seq,c,k,p,v in sorted(events):
        if k==12:
            if t!=0 or c in seen or (c in programs and programs[c]!=p):fail('program change unsupported')
            programs[c]=p;continue
        seen.add(c);key=(c,p)
        if k==9 and v:
            if key in active:fail('overlapping note-on')
            active[key]=(t,v,programs.get(c,0))
        else:
            if key not in active:fail('unmatched note-off')
            s,vel,prog=active.pop(key)
            notes.append(dict(id=len(notes)+1,start=s,duration=t-s,pitch=p,velocity=vel,channel=c,program=prog))
    if active:fail('unclosed notes')
    tempos.setdefault(0,500000)
    return validate(dict(schema=1,ppq=ppq,tempos=[dict(tick=t,usPerQuarter=u) for t,u in sorted(tempos.items())],notes=notes)),sorted(warnings)

def smf(d):
    validate(d);events=[]
    for t in d['tempos']:events.append((t['tick'],0,b'\xff\x51\x03'+t['usPerQuarter'].to_bytes(3,'big')))
    for c,p in sorted({(n['channel'],n['program']) for n in d['notes']}):events.append((0,1,bytes([0xc0|c,p])))
    for n in d['notes']:
        c=n['channel'];p=n['pitch'];s=n['start'];events.extend([(s,3,bytes([0x90|c,p,n['velocity']])),(s+n['duration'],2,bytes([0x80|c,p,0]))])
    b=bytearray();prev=0
    for t,_,payload in sorted(events):b+=vlq(t-prev)+payload;prev=t
    b+=b'\0\xff\x2f\0'
    return b'MThd\0\0\0\6'+struct.pack('>HHH',0,1,d['ppq'])+b'MTrk'+struct.pack('>I',len(b))+b

def apply(d,patch):
    fields(patch,'schema baseSha256 edits');integer(patch['schema'],1,1)
    if patch['baseSha256']!=digest(d):fail('stale edit proposal')
    if not isinstance(patch['edits'],list) or len(patch['edits'])>512:fail('edit count')
    rows={n['id']:dict(n) for n in d['notes']}
    for e in patch['edits']:
        if not isinstance(e,dict):fail('edit type')
        op=e.get('op')
        if op=='delete':
            fields(e,'op id'); i=integer(e['id'],1,2**31-1)
            if i not in rows:fail('missing note')
            del rows[i]
        elif op in ('add','replace'):
            fields(e,'op note');n=e['note'];fields(n,'id start duration pitch velocity channel program');i=integer(n['id'],1,2**31-1)
            if (i in rows)!=(op=='replace'):fail('note id conflict')
            rows[i]=dict(n)
        else:fail('unknown operation')
    return validate(dict(d,notes=list(rows.values())))

def seconds(d,tick):
    s=0.;p=0;u=d['tempos'][0]['usPerQuarter']
    for t in d['tempos'][1:]:
        if t['tick']>tick:break
        s+=(t['tick']-p)*u;p=t['tick'];u=t['usPerQuarter']
    return (s+(tick-p)*u)/(d['ppq']*1e6)

def render(d,path,instrument='piano'):
    validate(d)
    if instrument not in ('piano','organ','pluck'):fail('unknown instrument')
    if any(n['channel']==9 for n in d['notes']):fail('percussion not implemented')
    if not d['notes']:fail('no notes')
    rate=24000; spans=[(round(seconds(d,n['start'])*rate),round(seconds(d,n['start']+n['duration'])*rate),n) for n in d['notes']]
    end=max(b for a,b,n in spans)
    if not 0<end<=rate*60 or sum(b-a for a,b,n in spans)>rate*120:fail('preview work limit')
    samples=array.array('f',[0])*end
    for a,b,n in spans:
        freq=440*2**((n['pitch']-69)/12); amp=n['velocity']/127*.16
        for i in range(b-a):
            t=i/rate;env=min(1,i/120,(b-a-1-i)/240)
            phase=2*math.pi*freq*t
            if instrument=='piano': val=math.sin(phase)+.25*math.sin(2*phase)*math.exp(-3*t);env*=math.exp(-1.8*t)
            elif instrument=='organ':val=math.sin(phase)+.2*math.sin(2*phase)+.12*math.sin(3*phase)
            else:val=math.sin(phase)+.2*math.sin(3*phase);env*=math.exp(-7*t)
            samples[a+i]+=amp*env*val
    clipped=sum(abs(x)>1 for x in samples);pcm=array.array('h',(round(max(-1,min(1,x))*32767) for x in samples))
    if sys.byteorder!='little':pcm.byteswap()
    with open(path,'xb') as f:
        with wave.open(f,'wb') as w:w.setparams((1,2,rate,0,'NONE',''));w.writeframes(pcm.tobytes())
    return dict(sampleRate=rate,frames=end,clipped=clipped,instrument=instrument)

def align(d,segments):
    """Propose time-overlap matches only; no pitch correction or lyric inference."""
    validate(d)
    if not isinstance(segments,list) or len(segments)>4096:fail('segment count')
    spans=sorted((round(seconds(d,n['start'])*1000),round(seconds(d,n['start']+n['duration'])*1000),n['id'],n['pitch']) for n in d['notes'])
    if any(a<spans[i-1][1] for i,(a,b,_,_) in enumerate(spans) if i):fail('monophonic MIDI required')
    out=[];prev=0;seen=set()
    for s in segments:
        fields(s,'id startMs endMs text');i=integer(s['id'],1,2**31-1)
        if i in seen:fail('duplicate segment id')
        seen.add(i);a=integer(s['startMs'],0,3600000);b=integer(s['endMs'],a+1,3600000)
        if a<prev or type(s['text']) is not str or len(s['text'])>4096:fail('segment timing/text')
        prev=b; ids=[i for x,y,i,p in spans if max(x,a)<min(y,b)]
        out.append(dict(segment=s,noteIds=ids))
    return dict(schema=1,baseSha256=digest(d),method='time-overlap-only',matches=out)

def save_json(path,d):
    with open(path,'x',encoding='utf-8') as f:json.dump(d,f,ensure_ascii=False,indent=2)

def main():
    p=argparse.ArgumentParser();p.add_argument('mode',choices=['import','export','render','apply','align']);p.add_argument('input',type=Path);p.add_argument('output',type=Path);p.add_argument('--extra',type=Path);p.add_argument('--instrument',default='piano');a=p.parse_args()
    if a.mode=='import':
        with a.input.open('rb') as f:d,w=parse_smf(f.read(MAX_BYTES+1))
        save_json(a.output,d);print(json.dumps({'sha256':digest(d),'warnings':w},ensure_ascii=False))
    else:
        d=load(a.input)
        if a.mode=='export':
            payload=smf(d)
            with a.output.open('xb') as f:f.write(payload)
            print(json.dumps({'sha256':digest(d)}))
        elif a.mode=='render':print(json.dumps(render(d,a.output,a.instrument)))
        elif a.mode=='apply':
            result=apply(d,load(a.extra));save_json(a.output,result);print(json.dumps({'sha256':digest(result)}))
        elif a.mode=='align':save_json(a.output,align(d,load(a.extra)))
if __name__=='__main__':main()
