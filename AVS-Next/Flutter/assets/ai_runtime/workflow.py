"""AVS internal workflow compiler, port of StudioWorkflowExecuteR103.
No network, subprocess, arbitrary node import or model execution in this stage.
"""
import json
import math
import re


def compile_graph(raw, node='', prompt=''):
    def require(ok, message):
        if not ok:
            raise ValueError(message)
    def exact(obj, keys):
        require(type(obj) is dict and set(obj) == set(keys.split()), 'input fields')
    def integer(v, lo, hi):
        require(type(v) is int and lo <= v <= hi, 'integer range')
        return v
    def text(v, limit=8192):
        require(type(v) is str and len(v.encode('utf-8')) <= limit and not any(c in v for c in '\0<>[]'), 'text')
        return v
    require(type(raw) is str and len(raw.encode('utf-8')) <= 2_000_000, 'graph size')
    def pairs(items):
        result = {}
        for k,v in items:
            require(k not in result, 'duplicate JSON key')
            result[k]=v
        return result
    graph=json.loads(raw, object_pairs_hook=pairs)
    if type(graph) is dict and set(graph)=={'prompt'}:
        graph=graph['prompt']
    require(type(graph) is dict and len(graph)==7, 'exactly seven standard nodes required')
    for key, obj in graph.items():
        require(re.fullmatch(r'[A-Za-z0-9_-]{1,100}',key) is not None, 'node id')
        exact(obj, 'class_type inputs _meta' if type(obj) is dict and '_meta' in obj else 'class_type inputs')
        require(type(obj['inputs']) is dict and type(obj['class_type']) is str and type(obj.get('_meta',{})) is dict, 'node shape')
    used=set()
    def take(key, kind, fields):
        require(key in graph and graph[key]['class_type']==kind and key not in used, 'connection or node type: '+kind)
        used.add(key)
        obj=graph[key]['inputs'];exact(obj,fields);return obj
    def link(v, port):
        require(type(v) is list and len(v)==2 and type(v[0]) is str and v[0] in graph and type(v[1]) is int and v[1]==port, 'link/port')
        return v[0]
    saves=[k for k,v in graph.items() if v['class_type']=='SaveImage'];require(len(saves)==1,'one SaveImage')
    save=take(saves[0],'SaveImage','images filename_prefix');require(type(save['filename_prefix']) is str,'prefix') # never interpreted as path
    decode=take(link(save['images'],0),'VAEDecode','samples vae')
    sample=take(link(decode['samples'],0),'KSampler','model positive negative latent_image seed steps cfg sampler_name scheduler denoise')
    ck=link(sample['model'],0);require(ck==link(decode['vae'],2),'checkpoint mismatch')
    name=take(ck,'CheckpointLoaderSimple','ckpt_name')['ckpt_name']
    require(type(name) is str and len(name)<=256 and name.lower().endswith('.safetensors') and not any(c in name for c in '/\\:\0') and name not in ('.','..'),'model alias only')
    def encode(field):
        key=link(sample[field],0);x=take(key,'CLIPTextEncode','text clip');require(ck==link(x['clip'],1),'CLIP mismatch')
        original=text(x['text']);return text(prompt) if node==key else original
    positive=encode('positive');negative=encode('negative')
    require(not node or node in (link(sample['positive'],0),link(sample['negative'],0)), 'prompt override node')
    latent=take(link(sample['latent_image'],0),'EmptyLatentImage','width height batch_size')
    w=integer(latent['width'],256,512);h=integer(latent['height'],256,512)
    require(w%64==0 and h%64==0 and integer(latent['batch_size'],1,1)==1 and len(used)==7 and positive.strip(),'dimensions or graph')
    require(type(sample['denoise']) in (int,float) and sample['denoise']==1,'denoise')
    cfg=sample['cfg'];require(type(cfg) in (int,float) and math.isfinite(cfg) and 1<=cfg<=20,'cfg')
    sampler={'euler':'euler','euler_ancestral':'euler_a'}.get(sample['sampler_name']);scheduler={'normal':'discrete','karras':'karras'}.get(sample['scheduler']);require(sampler and scheduler,'sampler/scheduler')
    return dict(model=name,prompt=positive,negative=negative,width=w,height=h,steps=integer(sample['steps'],1,30),seed=integer(sample['seed'],0,2**63-1),cfg=cfg,sampler=sampler,scheduler=scheduler)



def compile_batch_graph(raw, node='', prompt=''):
    """Bounded DAG of existing seven-node diffusion recipes. No new inference backend."""
    if type(raw) is not str or len(raw.encode('utf-8'))>2_000_000:raise ValueError('graph size')
    def pairs(items):
        d={}
        for k,v in items:
            if k in d:raise ValueError('duplicate JSON key')
            d[k]=v
        return d
    graph=json.loads(raw,object_pairs_hook=pairs)
    if type(graph) is dict and set(graph)=={'prompt'}:graph=graph['prompt']
    if type(graph) is not dict or not 7<=len(graph)<=28:raise ValueError('batch graph requires 7..28 nodes')
    for k,n in graph.items():
        if not re.fullmatch(r'[A-Za-z0-9_-]{1,100}',k) or type(n) is not dict or type(n.get('class_type')) is not str or type(n.get('inputs')) is not dict:raise ValueError('node shape')
    sinks=sorted(k for k,n in graph.items() if n['class_type']=='SaveImage')
    if not 1<=len(sinks)<=4:raise ValueError('batch requires 1..4 SaveImage outputs')
    used=set();outputs=[];overridden=False
    for sink in sinks:
        subset={};active=set()
        def visit(k):
            if k in active:raise ValueError('graph cycle')
            if k in subset:return
            if k not in graph:raise ValueError('missing graph link')
            active.add(k)
            for v in graph[k]['inputs'].values():
                if type(v) is list:
                    if len(v)!=2 or type(v[0]) is not str or type(v[1]) is not int:raise ValueError('invalid graph link')
                    visit(v[0])
            active.remove(k);subset[k]=graph[k]
        visit(sink)
        override=node if node in subset else ''
        recipe=compile_graph(json.dumps(subset),override,prompt)
        overridden=overridden or bool(override)
        # Output labels are presentation only; do not treat them as filenames.
        label=graph[sink]['inputs']['filename_prefix']
        if not 1<=len(label)<=80 or not re.fullmatch(r'[\w .-]+',label) or label in ('.','..'):raise ValueError('invalid output label')
        used.update(subset);outputs.append(dict(node=sink,label=label,recipe=recipe))
    if used!=set(graph) or node and not overridden:raise ValueError('unused node or missing override')
    model=outputs[0]['recipe']['model']
    if any(o['recipe']['model']!=model for o in outputs):raise ValueError('batch requires one checkpoint alias')
    return dict(model=model,outputs=outputs,kind='diffusion_batch',executed=False)

def dispatch(request):
    try:
        args=json.loads(request)
        if type(args) is not dict or set(args) not in ({'workflow','node','prompt'},{'workflow','node','prompt','batch'}) or type(args.get('batch',False)) is not bool or type(args['node']) is not str or type(args['prompt']) is not str:
            raise ValueError('request shape')
        return json.dumps({'ok':True,'recipe':(compile_batch_graph if args.get('batch',False) else compile_graph)(args['workflow'],args['node'],args['prompt'])},ensure_ascii=False)
    except (ValueError,TypeError,KeyError,OverflowError,RecursionError) as exc:
        return json.dumps({'ok':False,'error':str(exc)[:512]},ensure_ascii=False)
