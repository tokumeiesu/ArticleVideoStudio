"""Experimental speech-like UTAU synthesis, using CORE only for Japanese prosody."""
import argparse, hashlib, importlib.util, json, math, pathlib, statistics, sys, wave, array
P=pathlib.Path(__file__).resolve().parent

def load_module(name,path):
    spec=importlib.util.spec_from_file_location(name,path)
    module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module);return module

def hira(s):
    return ''.join(chr(ord(c)-0x60) if 'ァ'<=c<='ヶ' else c for c in s)

def score(phrases,speed=1.,pitch=0.,intonation=1.):
    if not .5<=speed<=2 or not -.15<=pitch<=.15 or not 0<=intonation<=2:raise ValueError('speech settings')
    voiced=[m.pitch for p in phrases for m in p.moras if m.pitch>0]
    center=statistics.median(voiced) if voiced else math.log(220.)
    notes=[];lyrics=[];t=0;previous=62
    for phrase in phrases:
        for m in phrase.moras:
            dur=max(35,round(960*((m.consonant_length or 0)+m.vowel_length)/speed))
            # A closure mora is a gap, not a sustained sung syllable.
            if m.text=='ッ' or m.vowel=='cl':t+=dur;continue
            # Sustained vowel mark is timing, not a separate unknown bank alias.
            if m.text=='ー' and notes and notes[-1]['start']+notes[-1]['duration']==t:
                notes[-1]['duration']+=dur;t+=dur;continue
            tone=round(62+12/math.log(2)*(m.pitch-center)*intonation+pitch*12/math.log(2)) if m.pitch>0 else previous
            tone=max(48,min(78,tone));previous=tone
            ident=len(notes)+1;lyric=hira(m.text)
            if not lyric.strip():raise ValueError('empty mora')
            notes.append(dict(id=ident,start=t,duration=dur,pitch=tone,velocity=90,channel=0,program=0));lyrics.append(dict(noteId=ident,lyric=lyric,alias=''));t+=dur
        if phrase.pause_mora is not None:t+=max(0,round(960*phrase.pause_mora.vowel_length/speed))
    if not notes or len(notes)>4096 or t>960*300:raise ValueError('empty or too long speech score')
    return dict(schema=1,ppq=480,tempos=[dict(tick=0,usPerQuarter=500000)],notes=notes),lyrics

def main():
    p=argparse.ArgumentParser();p.add_argument('voice',type=pathlib.Path);p.add_argument('voice_hash');p.add_argument('bundle',type=pathlib.Path);p.add_argument('bundle_hash');p.add_argument('job',type=pathlib.Path);a=p.parse_args()
    v=load_module('avs_voice',P/'worker.py');root=a.voice/'voicevox'
    if hashlib.sha256((root/'manifest.json').read_bytes()).hexdigest()!=a.voice_hash:raise ValueError('CORE manifest changed')
    d=json.loads((a.job/'input.json').read_text(encoding='utf-8-sig'));text=v.text(d['text'],1024);gain=v.number(d['volume'],0,2)
    onnx,dictionary,models,_=v.manifest(root,{2})
    from voicevox_core.blocking import Onnxruntime,OpenJtalk,Synthesizer,VoiceModelFile
    synth=Synthesizer(Onnxruntime.load_once(filename=str(onnx)),OpenJtalk(str(dictionary)),acceleration_mode='CPU',cpu_num_threads=v.cpu_threads())
    for path,ids in models:
        with VoiceModelFile.open(str(path)) as model:
            if not ids<={s.id for speaker in model.metas for s in speaker.styles}:raise ValueError('CORE style mismatch')
            synth.load_voice_model(model)
    q=synth.create_audio_query(text,2);draft,lyrics=score(q.accent_phrases,d['speed'],d['pitch'],d['intonation']);del q,synth
    ou=load_module('avs_openutau',P.parent/'MidiR129a/openutau.py');inp=a.job/'score.json';inp.write_text(json.dumps(draft,ensure_ascii=False),encoding='utf-8')
    reg=ou.run(a.bundle,a.bundle_hash,'openutau-list',inp,a.job/'list',None)['registry']
    singers=[s for s in reg['singers'] if '重音テト' in s['name'] or 'teto' in s['name'].lower()]
    if not singers and len(reg['singers'])==1:singers=reg['singers'] # verified official Teto-only bundle
    if not singers:raise ValueError('official Teto bank not recognized')
    # Official integrated bank may expose more than one singer. Do not assume the
    # first registry row or one phonemizer is the voice that supports the phrase.
    ordered=sorted(singers,key=lambda x:('通常' not in x['name'], '囁' in x['name'] or 'ささやき' in x['name'],x['name'],x['id']))
    phones=list(dict.fromkeys(x for suffix in ('JapaneseVCVPhonemizer','JapanesePresampPhonemizer','JapaneseCVVCPhonemizer','JapaneseCVPhonemizer','DefaultPhonemizer') for x in reg['phonemizers'] if x.endswith('.'+suffix)))
    if not phones:raise ValueError('Japanese phonemizer not available: '+', '.join(reg['phonemizers'])[:2000])
    attempts=[]
    candidates=[(s['id'],phone) for s in ordered[:3] for phone in phones][:12]
    for attempt,(singer,phone) in enumerate(candidates):
        cfg=dict(schema=1,singer=singer,phonemizer=phone,source='https://kasaneteto.jp/assets/download/utau/TETO-OUset240323.zip',license='https://kasaneteto.jp/guideline/voice.html',lyrics=lyrics,expressions=[])
        extra=a.job/f'config-{attempt}.json';extra.write_text(json.dumps(cfg,ensure_ascii=False),encoding='utf-8')
        render=a.job/f'r{attempt}'
        try:
            ou.run(a.bundle,a.bundle_hash,'openutau-render',inp,render,extra)
            render.rename(a.job/'render')
            break
        except (RuntimeError,ValueError) as e:
            log=render/'core.stderr.log';out=render/'core.stdout.log'
            detail=str(e)+'\n'+(log.read_text(encoding='utf-8',errors='replace') if log.is_file() else '')+'\n'+(out.read_text(encoding='utf-8',errors='replace') if out.is_file() else '')
            attempts.append(f'{singer} / {phone}: {detail}')
            (a.job/'teto-render-errors.txt').write_text('\n\n'.join(attempts),encoding='utf-8')
            # Only retry verified singer/phonemizer alternatives, not DLL or host errors.
            if not any(marker in detail.lower() for marker in ('phonemization produced errors','phonemizer not found','no render phrases','no vocal signal','silent output','voice project not ready','classic singer not found','silent singer/phonemizer fallback rejected')):raise
    else:raise RuntimeError('All Japanese singer/phonemizer candidates failed; see '+str(a.job/'teto-render-errors.txt'))
    # Convert rendered PCM gain without changing timing. Keep stereo and 44.1kHz.
    with wave.open(str(a.job/'render'/'singing.wav'),'rb') as w, wave.open(str(a.job/'speech.wav'),'wb') as out:
        out.setparams(w.getparams())
        while b:=w.readframes(8192):
            samples=array.array('h');samples.frombytes(b)
            if sys.byteorder!='little':samples.byteswap()
            for i,s in enumerate(samples):samples[i]=max(-32768,min(32767,round(s*gain)))
            if sys.byteorder!='little':samples.byteswap()
            out.writeframesraw(samples.tobytes())
    print('Teto speech-like output complete')
if __name__=='__main__':main()
