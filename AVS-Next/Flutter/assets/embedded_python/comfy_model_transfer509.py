"""App-owned model transfer: native HTTPS download, Python approval/commit."""
import json, os, re
from pathlib import Path
if 'model_store509' not in globals():
    from comfy_model_store509 import model_store509
    from comfy_models478 import declarations, path_for, status, digest


def transfer509(req):
    root=model_store509(req['base']);items=declarations(req['workflow'])
    if req['op']=='model_plan509':return {'models':[dict(i,state=status(root,i)) for i in items],'executed':False}
    if req['op']!='model_commit509' or req.get('approved') is not True or req.get('models')!=items:raise ValueError('model approval mismatch')
    item=req['item']
    if item not in items or not item.get('url'):raise ValueError('unknown model transfer')
    stage=Path(req['stage'])
    if stage.parent!=root.parent or not re.fullmatch(r'\.mobile-model509-[A-Za-z0-9_-]+',stage.name) or stage.resolve()!=stage or not stage.is_dir():raise ValueError('invalid transfer staging')
    src=stage/'payload.part'
    if src.is_symlink() or not src.is_file():raise ValueError('missing transfer payload')
    size=src.stat().st_size
    if size<=0 or item['size'] is not None and size!=item['size']:raise ValueError('model size mismatch')
    sha=digest(src)
    if item['sha256'] and sha!=item['sha256']:raise ValueError('model SHA-256 mismatch')
    dest=path_for(root,item);dest.parent.mkdir(parents=True,exist_ok=True);dest=path_for(root,item)
    # Atomic no-overwrite publication on the same private filesystem.
    os.link(src,dest)
    src.unlink()
    return {'model':dict(item,state='verified' if item['sha256'] else 'downloaded_unverified',actual_sha256=sha,actual_size=size),'executed':False}


def dispatch(raw):
    try:return json.dumps({'ok':True,'recipe':transfer509(json.loads(raw))},ensure_ascii=False)
    except Exception as e:return json.dumps({'ok':False,'error':str(e)[:1000]},ensure_ascii=False)
