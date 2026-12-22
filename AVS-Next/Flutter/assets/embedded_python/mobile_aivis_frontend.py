"""AVS mobile adapter for the unchanged Foundation JP-Extra frontend.
Only bundled code and bounded JSON inputs; no inference or invented BERT features.
"""
import json
import re

# Foundation StudioSpeechProvidersR141ifix14a.ParseHub, bounded public catalogue.
def _hub_catalog(raw):
    if not isinstance(raw,str) or not 0<len(raw.encode("utf8"))<=512*1024:
        raise ValueError("AivisHub response size")
    rows=json.loads(raw)
    if isinstance(rows,dict):
        rows=next((rows[k] for k in ("aivm_models","models","items","results","data") if isinstance(rows.get(k),list)),None)
    if not isinstance(rows,list):raise ValueError("AivisHub catalogue format")
    def field(row,*keys):
        return next((row[k] for k in keys if isinstance(row.get(k),str)),"")
    result=[];seen=set()
    for row in rows:
        if not isinstance(row,dict):continue
        uid=field(row,"model_uuid","aivm_model_uuid","uuid","id").lower()
        name=field(row,"name","model_name","title").strip()
        if not re.fullmatch(r"[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}",uid) or uid=="00000000-0000-0000-0000-000000000000" or uid in seen or not name:continue
        license=field(row,"license_type","license","license_name")
        if not license and isinstance(row.get("license"),dict):license=field(row["license"],"type","name","license_type")
        seen.add(uid);result.append({"id":uid,"name":name[:160],"license":license[:160],"description":field(row,"description")[:300]})
        if len(result)==30:break
    return {"models":result}

# Port of StudioAivisOnnx343.Frontend.LoadVocabulary / Bert token alignment.
def _bert_token_plan(tokenizer, plan):
    if not isinstance(tokenizer,str) or not 0<len(tokenizer.encode('utf8'))<=1024*1024:
        raise ValueError('tokenizer size')
    def unique(pairs):
        out={}
        for k,v in pairs:
            if k in out:raise ValueError('duplicate tokenizer key')
            out[k]=v
        return out
    model=json.loads(tokenizer,object_pairs_hook=unique)['model']
    if model['type']!='WordLevel':raise ValueError('tokenizer type')
    vocab=model['vocab']
    if not isinstance(vocab,dict) or len(vocab)!=22012 or any(type(x) is not int or not 0<=x<len(vocab) for x in vocab.values()) or len(set(vocab.values()))!=len(vocab) or any(vocab.get(k)!=i for i,k in enumerate(('[PAD]','[CLS]','[SEP]','[UNK]'))):
        raise ValueError('tokenizer vocabulary mismatch')
    text=plan['bert_text'];repeats=plan['repeats'];phones=plan['phones']
    if not isinstance(text,str) or not 1<=len(text)<=200 or not isinstance(repeats,list) or not isinstance(phones,list) or not 3<=len(phones)<=256 or len(repeats)!=len(text)+2 or any(type(n) is not int or n<0 for n in repeats) or sum(repeats)!=len(phones):
        raise ValueError('BERT alignment mismatch')
    ids=[vocab['[CLS]']]+[vocab.get(ch,-1) for ch in text]+[vocab['[SEP]']]
    if any(n<5 for n in ids[1:-1]):raise ValueError('BERT unsupported character')
    return {'input_ids':ids,'attention_mask':[1]*len(ids),'token_type_ids':[0]*len(ids),'repeats':repeats,'phone_count':len(phones),'vocab_size':len(vocab)}

def dispatch(raw):
    try:
        request=json.loads(raw)
        op=request.get('op')
        if op=='jp_segments' and set(request)=={'op','text'}:
            result=_jp_segments(request['text'])
        elif op=='jp_long_segments' and set(request)=={'op','text'}:
            result=_jp_long_segments(request['text'])
        elif op=='jp_reading_plan' and set(request)=={'op','text','phrases','add_blank'}:
            result=_jp_reading_plan(request['text'],request['phrases'],request['add_blank'])
        elif op=='jp_original_plan' and set(request)=={'op','text','phrases','add_blank','spans'}:
            result=_jp_original_plan(request['text'],request['phrases'],request['add_blank'],request['spans'])
        elif op=='bert_token_plan' and set(request)=={'op','tokenizer','plan'}:
            result=_bert_token_plan(request['tokenizer'],request['plan'])
        elif op=='hub_catalog' and set(request)=={'op','raw'}:
            result=_hub_catalog(request['raw'])
        elif op=='inspect_aivmx' and set(request)=={'op','path'}:
            result=inspect_aivmx278(request['path'])
        else:
            raise ValueError('unsupported Aivis frontend operation')
        return json.dumps({'ok':True,'recipe':result},ensure_ascii=False,allow_nan=False)
    except Exception as ex:
        return json.dumps({'ok':False,'error':str(ex)[:1000]},ensure_ascii=False)
