"""Shared bounded JP-Extra frontend; real Open JTalk mora input required."""
import re
# E10d1b: bounded experimental Japanese frontend. Actual Open JTalk analysis is
# supplied by the Android adapter; this does not replace the upstream full-context G2P.
import unicodedata

# JP-Extra's shared symbol inventory: Style-Bert-VITS2 nlp/symbols.py.
# IDs are formed by sorting the union; language and tone offsets are model conventions.
_JP_ZH='E En a ai an ang ao b c ch d e ei en eng er f g h i i0 ia ian iang iao ie in ing iong ir iu j k l m n o ong ou p q r s sh t u ua uai uan uang ui un uo v van ve vn w x y z zh AA EE OO'.split()
_JP_JA='N a a: b by ch d dy e e: f g gy h hy i i: j k ky m my n ny o o: p py q r ry s sh t ts ty u u: w y z zy'.split()
_JP_EN='aa ae ah ao aw ay b ch d dh eh er ey f g hh ih iy jh k l m n ng ow oy p r s sh t th uh uw V w y z zh'.split()
_JP_SYMBOLS=['_']+sorted(set(_JP_ZH+_JP_JA+_JP_EN))+['!','?','…',',','.','\'','-','SP','UNK']
_JP_IDS={s:i for i,s in enumerate(_JP_SYMBOLS)}

def _jp_normalize(text):
    if not isinstance(text,str) or not 1<=len(text)<=200 or any(unicodedata.category(c) in ('Cc','Cf','Cs') for c in text):
        raise ValueError('invalid Japanese text (1..200 characters, no control characters)')
    s=unicodedata.normalize('NFKC',text).translate(str.maketrans({'。':'.','、':',','｡':'.','､':',','！':'!','？':'?'})).strip()
    if not 1<=len(s)<=200: raise ValueError('normalized text length')
    return s

def _jp_segments(text):
    normal=_jp_normalize(text)
    # Do not silently reinterpret a decimal point or comma in a number.
    if re.search(r'\d[.,]\d',normal): raise ValueError('decimal/grouped numbers require explicit reading')
    if normal[0] in ',.!?;:': raise ValueError('leading punctuation')
    parts=[]
    for match in re.finditer(r'([^,.!?;:]+)([,.!?;:]*)',normal):
        body=match.group(1).strip(); marks=match.group(2)
        if not body: continue
        if len(body)>64: raise ValueError('one clause exceeds 64 characters; add punctuation')
        end=next((c for c in reversed(marks) if c in '.!?'),'')
        parts.append({'text':body+end,'pause_ms':220 if end else 120 if marks else 0})
    if not 1<=len(parts)<=12: raise ValueError('one utterance requires 1..12 clauses')
    parts[-1]['pause_ms']=0
    return {'ok':True,'parts':parts}


def _jp_long_segments(text):
    """Bridge desktop-sized dialogue to bounded existing mobile model jobs."""
    if not isinstance(text,str) or not 1<=len(text)<=12000:
        raise ValueError('Aivis dialogue character limit')
    text=re.sub(r'[\t\r\n]+',' ',text).strip()
    if not text or any(unicodedata.category(c) in ('Cc','Cf','Cs') for c in text):
        raise ValueError('invalid Japanese text')
    normal=unicodedata.normalize('NFKC',text).translate(str.maketrans({'。':'.','、':',','｡':'.','､':',','！':'!','？':'?'})).strip()
    if not 1<=len(normal)<=12000 or re.search(r'\d[.,]\d',normal) or normal[0] in ',.!?;:':
        raise ValueError('Aivis dialogue needs explicit reading for ambiguous numbers or punctuation')
    parts=[]
    for match in re.finditer(r'([^,.!?;:]+)([,.!?;:]*)',normal):
        body,marks=match.group(1).strip(),match.group(2)
        if not body:
            continue
        end=next((c for c in reversed(marks) if c in '.!?'),'')
        # Reserve the end mark and keep phone / BERT limits in the original
        # reading plan; do not pretend to know the pronunciation of a split.
        while len(body)>63:
            cut=body.rfind(' ',32,63)
            cut=63 if cut<0 else cut
            parts.append({'text':body[:cut].strip(),'pause_ms':0})
            body=body[cut:].strip()
        if body:
            parts.append({'text':body+end,'pause_ms':220 if end else 120 if marks else 0})
        if len(parts)>256:
            raise ValueError('Aivis dialogue has too many clauses')
    if not parts:
        raise ValueError('Aivis dialogue is empty')
    parts[-1]['pause_ms']=0
    return {'parts':parts}



def _jp_katakana(s):
    return ''.join(chr(ord(c)+0x60) if '\u3041'<=c<='\u3096' else c for c in s)

def _jp_plan(text, phrases, add_blank):
    # Only literal kana-to-mora alignment is allowed. No global distribution over
    # kanji, unknown readings, pauses or hidden fallback to zero features.
    s=_jp_normalize(text)
    if len(s)>64 or type(add_blank) is not bool: raise ValueError('kana synthesis limit: 64 characters')
    end=s[-1] if s[-1] in '.!?' else ''
    body=s[:-1] if end else s
    if not body or any(not ('\u3041'<=c<='\u3096' or '\u30a1'<=c<='\u30fa' or c=='ー') for c in body):
        raise ValueError('experimental synthesis requires kana only and optional final punctuation; kanji text is analysis-only')
    if not isinstance(phrases,list) or not 1<=len(phrases)<=64: raise ValueError('invalid accent phrases')
    katakana=_jp_katakana(body); at=0; phones=['_']; tones=[0]; repeats=[1]
    for phrase in phrases:
        moras=phrase['moras']; accent=phrase['accent']
        if not isinstance(moras,list) or not moras or type(accent) is not int or not 0<=accent<=len(moras): raise ValueError('invalid accent phrase')
        if phrase.get('pause_mora') is not None: raise ValueError('internal pause not supported')
        for j,m in enumerate(moras):
            reading=m['text']; consonant=m.get('consonant'); vowel=m['vowel']
            if not isinstance(reading,str) or not reading or not katakana.startswith(reading,at):
                raise ValueError('kana reading does not align with input; use explicit phonetic kana')
            at+=len(reading)
            # Open JTalk's devoiced vowels retain the underlying phoneme; cl is JP-Extra q.
            v={'A':'a','I':'i','U':'u','E':'e','O':'o','cl':'q'}.get(vowel,vowel)
            units=([consonant] if consonant else [])+[v]
            if any(p not in _JP_JA for p in units): raise ValueError('unsupported Japanese phoneme')
            # Accent nucleus is a mora index. Approximate phrase-local binary contour;
            # full-context label equivalence has not been established.
            high=int(j==0) if accent==1 else int(j>0 and (accent==0 or j<accent))
            phones.extend(units);tones.extend([high]*len(units))
            q,r=divmod(len(units),len(reading));repeats.extend([q+int(k<r) for k in range(len(reading))])
    if at!=len(body): raise ValueError('unconsumed kana')
    if end: phones.append(end);tones.append(0);repeats.append(1)
    phones.append('_');tones.append(0);repeats.append(1)
    ids=[_JP_IDS[p] for p in phones];tone_ids=[v+6 for v in tones];language=[1]*len(ids)
    if add_blank:
        def intersperse(v): return [0]+[x for item in v for x in (item,0)]
        ids=intersperse(ids);tone_ids=intersperse(tone_ids);language=intersperse(language)
        repeats=[n*2 for n in repeats];repeats[0]+=1
    if len(ids)>256 or len(repeats)!=len(s)+2 or sum(repeats)!=len(ids): raise ValueError('phoneme / BERT alignment limit')
    return {'ok':True,'text':s,'phones':ids,'tones':tone_ids,'language':language,'repeats':repeats,'phonemes':phones,'experimental':True}


# E10d1c: phonetic reading fallback. BERT sees reading, not original orthography.
def _jp_reading_plan(text, phrases, add_blank):
    normal=_jp_normalize(text)
    if not isinstance(phrases,list) or not 1<=len(phrases)<=64: raise ValueError('invalid accent phrases')
    body=normal[:-1] if normal[-1] in '.!?' else normal
    if any(c in '.!?,;' for c in body): raise ValueError('internal punctuation/pause not supported')
    try:
        exact=_jp_plan(normal,phrases,add_blank)
        exact.update(original_text=normal,bert_text=normal,reading_fallback=False)
        return exact
    except ValueError:
        pass
    reading=''.join(m['text'] for phrase in phrases for m in phrase['moras'])
    if normal[-1] in '.!?': reading+=normal[-1]
    result=_jp_plan(reading,phrases,add_blank)
    result.update(original_text=normal,bert_text=reading,reading_fallback=True)
    return result

def _jp_original_plan(text, phrases, add_blank, spans):
    result=_jp_reading_plan(text,phrases,add_blank)
    result['alignment_mode']='reading_fallback' if result['reading_fallback'] else 'literal_kana'
    if not result['reading_fallback']:return result
    normal=result['original_text'];end=normal[-1] if normal[-1] in '.!?' else '';body=normal[:-1] if end else normal
    if not isinstance(spans,list) or not 1<=len(spans)<=12:return result
    if any(not isinstance(x,dict) or not isinstance(x.get('surface'),str) or not isinstance(x.get('reading'),str) or not x['surface'] or not x['reading'] for x in spans):return result
    if ''.join(x['surface'] for x in spans)!=body:return result
    reading=''.join(m['text'] for p in phrases for m in p['moras'])
    if ''.join(x['reading'] for x in spans)!=reading:return result
    boundaries={0};at=0
    for p in phrases:
        for m in p['moras']:at+=len(m['text']);boundaries.add(at)
    repeats=result['repeats'];out=[repeats[0]];at=0
    for span in spans:
        end_at=at+len(span['reading'])
        if end_at not in boundaries:return result
        count=sum(repeats[1+at:1+end_at]);q,r=divmod(count,len(span['surface']))
        if q==0:return result
        out.extend(q+int(i<r) for i in range(len(span['surface'])));at=end_at
    out.extend(repeats[1+at:])
    if len(out)!=len(normal)+2 or sum(out)!=len(result['phones']):return result
    result.update(bert_text=normal,repeats=out,reading_fallback=False,alignment_mode='original_spans_approximate')
    return result

