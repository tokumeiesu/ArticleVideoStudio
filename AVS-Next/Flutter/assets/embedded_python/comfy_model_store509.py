"""Shared mobile model store. No model loading or downloaded code execution."""
import json, os, re, stat
from pathlib import Path


def model_store509(base):
    base=Path(base)
    if not base.is_absolute() or base.resolve()!=base or base.name!='ai-runtime' or not base.is_dir():
        raise ValueError('invalid model store parent')
    root=base/'comfy-models-v1'/'models'
    for p in (root.parent,root):
        if p.is_symlink():raise ValueError('linked model store')
        p.mkdir(exist_ok=True)
        if not p.is_dir():raise ValueError('invalid model store')
    return root


def check_model_tree509(root):
    # Do not hash, copy or size-limit the model collection on startup.
    def fail(exc):raise exc
    for parent,dirs,files in os.walk(root,followlinks=False,onerror=fail):
        for name in dirs+files:
            p=Path(parent)/name
            mode=p.lstat().st_mode
            if not (stat.S_ISDIR(mode) or stat.S_ISREG(mode)):
                raise ValueError('linked or special model asset: '+name)
    return root


def shared_model_args509(req):
    if req.get('op')!='mobile_backend_session508' or req.get('shared_models509') is not True:return []
    root=Path(req['root'])
    if root.name!='comfy-upstream-v1' or root.resolve()!=root:raise ValueError('invalid upstream root')
    return ['--models-directory',str(check_model_tree509(model_store509(root.parent)))]


def manager_model_args527(req,session):
    if req.get('manager_shared_models527',False) is False:return []
    if req.get('manager_shared_models527') is not True or req.get('manager515') is not True or req.get('manager_approved515') is not True or req.get('shared_models509') is not False or req.get('op')!='mobile_backend_session508':raise ValueError('explicit Manager model lookup approval required')
    root=Path(req['root'])
    if root.name!='comfy-upstream-v1' or root.resolve()!=root:raise ValueError('invalid upstream root')
    models=check_model_tree509(model_store509(root.parent));path=str(models)
    if any(c in path for c in ('\n','\r','$','%')):raise ValueError('ambiguous shared model root')
    config={'base_path':path,'is_default':False}
    for category in 'checkpoints text_encoders diffusion_models clip_vision configs controlnet embeddings loras upscale_models vae vae_approx audio_encoders model_patches style_models hypernetworks photomaker gligen classifiers latent_upscale_models diffusers background_removal frame_interpolation geometry_estimation optical_flow detection'.split():
        names=[category]+{'text_encoders':['clip'],'diffusion_models':['unet'],'controlnet':['t2i_adapter']}.get(category,[])
        existing=[n for n in names if (models/n).is_dir()]
        if existing:config[category]='\n'.join(existing)
    p=Path(session)/'avs-manager-model-paths527.yaml'
    with p.open('x',encoding='utf8') as f:json.dump({'avs_shared_models':config},f)
    return ['--extra-model-paths-config',str(p)]
