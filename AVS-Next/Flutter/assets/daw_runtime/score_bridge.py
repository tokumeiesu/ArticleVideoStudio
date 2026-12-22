"""Convert the current Next score to the unmodified legacy DAW/OU worker contracts.
No synthesis or native loading in this bridge. All time units are explicit.
"""
import json, sys
from fractions import Fraction
from pathlib import Path

def plan(score):
    ppq=score['ppq']; tempos=score['tempos']; notes=score['notes']
    if type(ppq) is not int or not 1<=ppq<=32767 or not 1<=len(tempos)<=1024 or not 1<=len(notes)<=12000:
        raise ValueError('MIDI score bounds')
    prev=-1; times=[]; seconds=Fraction(0); us=500000
    for t in tempos:
        tick=t['tick']; value=t['us']
        if type(tick) is not int or type(value) is not int or not prev<tick<=0x0fffffff or not 1<=value<=0xffffff:
            raise ValueError('MIDI tempo bounds/order')
        seconds+=Fraction((tick-max(0,prev))*us,ppq*1000000)
        times.append((tick,seconds,value));prev=tick;us=value
    if times[0][0]!=0: raise ValueError('Initial MIDI tempo required')
    def frame(tick):
        if type(tick) is not int or not 0<=tick<=0x0fffffff:raise ValueError('MIDI tick range')
        at,sec,u=next(t for t in reversed(times) if t[0]<=tick)
        return round((sec+Fraction((tick-at)*u,ppq*1000000))*48000)
    rows=[]
    for n in notes:
        start,length,ch,pitch,v=(n[k] for k in ('start','length','channel','pitch','velocity'))
        if any(type(x) is not int for x in (start,length,ch,pitch,v)) or not(0<=start and length>0 and 0<=ch<16 and 0<=pitch<128 and 1<=v<=127):raise ValueError('Invalid MIDI note')
        a,b=frame(start),frame(start+length)
        if b<=a:raise ValueError('Note below sample resolution')
        rows.append([a,b,ch,pitch,v])
    end=max(frame(score['end']),max(r[1] for r in rows))
    # Keep a bounded 0.5 s release tail. The legacy worker enforces 180 seconds; Next has a smaller decoded stereo cache.
    frames=end+24000
    if not 1<=frames<=64*1024*1024//8:raise ValueError('MIDI render including tail exceeds Next 64 MiB decoded stereo PCM limit')
    return {'frames':frames,'notes':rows}

def vocal(score,track,channel,config):
    if not 0<=channel<16 or channel==9:raise ValueError('Select a non-percussion channel')
    notes=[n for n in score['notes'] if n['track']==track and n['channel']==channel]
    if not 1<=len(notes)<=128:raise ValueError('Select 1–128 vocal notes')
    legacy={'schema':1,'ppq':score['ppq'],'tempos':[{'tick':t['tick'],'usPerQuarter':t['us']} for t in score['tempos']],
            'notes':[{'id':n['id'],'start':n['start'],'duration':n['length'],'pitch':n['pitch'],'velocity':n['velocity'],'channel':channel,'program':score['programs'][channel]} for n in notes]}
    settings={**config,'schema':1,'lyrics':[{'noteId':n['id'],'lyric':n['lyric'],'alias':''} for n in notes],'expressions':[{**n['expression600'],'noteId':n['id']} for n in notes if 'expression600' in n]}
    return legacy,settings

def main():
    mode,source,dest=sys.argv[1:4]
    with open(source,encoding='utf-8') as f:request=json.load(f)
    if mode=='plan':result=plan(request)
    elif mode=='vocal':
        score,settings=vocal(request['score'],request['track'],request['channel'],request['config']);result=score
        with open(sys.argv[4],'x',encoding='utf-8') as f:json.dump(settings,f,ensure_ascii=False)
    else:raise ValueError('Unknown score bridge operation')
    with open(dest,'x',encoding='utf-8') as f:json.dump(result,f,ensure_ascii=False,allow_nan=False)
if __name__=='__main__':main()
