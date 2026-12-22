"""Mobile Registry/GitHub acquisition via app-owned HTTPS. Data-only.
The existing Registry parser and archive validator are shared with desktop.
No pip/install.py, native loads or node imports are run here.
"""
if 'github_plan488' not in globals():
    # Standalone host tests; mobile concatenates the trusted sources.
    from comfy_registry485 import dispatch as registry_dispatch512, url_ok, MAX_ARCHIVE
    import comfy_registry485 as _registry_module512
    from comfy_registry485 import manager_link490, manager_plan_data516, manager_copy_model490, github_plan488, github_stage488, stage as stage_node516, read_json, selection517, disabled517, candidates, github_id488
    from comfy_source480 import manager_read519, manager_write519, manager_rows519, manager_git_read520
    import re, os
    from pathlib import Path
    import json, re, shutil
else:
    registry_dispatch512=dispatch
    _registry_module512=None
    stage_node516=stage

class NeedTransport512(BaseException):
    """Yield to Dart even inside legacy per-node Exception handlers."""
    def __init__(self,url,host,limit):self.url=url;self.host=host;self.limit=limit

OPS512={'comfy_registry_search485','comfy_registry_stage485','comfy_registry_list485',
        'comfy_registry_refresh485','comfy_registry_workflow_plan487','comfy_registry_workflow_stage487',
        'comfy_registry_github_plan488','comfy_registry_github_stage488',
        'comfy_registry_manager_plan516','comfy_registry_manager_item516','comfy_registry_selection517',
        'comfy_registry_manager_pip_plan519','comfy_registry_manager_pip_apply519','comfy_registry_manager_pip_reset519'}


def manager_session516(base,session=None):
    """Only successful isolated Manager sessions. Caller holds the app runtime lease."""
    parent=base/'comfy-mobile-backend507'
    if manager_link490(parent):raise ValueError('linked mobile Manager root')
    if not parent.exists():return None
    if not parent.is_dir():raise ValueError('invalid mobile Manager root')
    if session is not None and (not isinstance(session,str) or not re.fullmatch(r'session-[A-Za-z0-9_-]{1,80}',session)):
        raise ValueError('invalid mobile Manager session ID')
    def verified(p):
        if not re.fullmatch(r'session-[A-Za-z0-9_-]{1,80}',p.name) or manager_link490(p) or not p.is_dir() or p.resolve()!=p:return False
        try:
            result=read_json(p/'result.json',8192);data=p/'data'
            return (all(result.get(k) is True for k in ('official_backend','manager515','manager_verified515','persistent','http_verified','websocket_verified'))
                    and result.get('shared_models509') is False and isinstance(result.get('nonce'),str) and re.fullmatch(r'[0-9a-f]{32}',result['nonce']) is not None
                    and not manager_link490(data) and data.is_dir() and data.resolve()==data)
        except (OSError,ValueError,TypeError,AttributeError):return False
    if session is not None:
        p=parent/session
        if not verified(p):raise ValueError('unverified mobile Manager session')
        return p
    choices=[p for p in parent.iterdir() if verified(p)]
    return max(choices,key=lambda p:((p/'result.json').stat().st_mtime_ns,p.name)) if choices else None



def manager_plan520(base,p,kind=None,only=None,repo=None):
    plan=manager_plan_data516(base,p/'data',p.name,kind=kind,only=only)
    if kind=='model':return plan
    existing={r['id'] for r in plan['nodes']};cached={r['id']:r for r in candidates(base)}
    for name in manager_git_read520(p/'git-requests520.json'):
        if repo is not None and name!=repo:continue
        identity=github_id488(name)
        if identity in existing:continue
        try:
            # Resolve the default again for approval; a moving branch requires review.
            row=github_plan488(name)
            prior=cached.get(identity)
            state='missing' if prior is None else 'cached' if prior['version']==row['version'] else 'conflict'
            plan['nodes'].append(dict(kind='github',id=identity,repo=name,version=row['version'],folder='deferred clone',state=state,deferred520=True))
        except Exception as exc:plan['skipped'].append(dict(path='Git request: '+name,reason=str(exc)[:300]))
    return plan

def manager_mobile516(root,base,req):
    op=req['op'];p=manager_session516(base,req.get('session'))
    if op=='comfy_registry_manager_plan516':
        if p is None:return dict(session=None,nodes=[],models=[],skipped=[],executed=False,runtime_ready=False)
        return manager_plan520(base,p)
    if req.get('approved') is not True or not isinstance(req.get('session'),str) or p is None:raise ValueError('mobile Manager import approval/session required')
    row=req.get('item');kind=req.get('kind')
    if kind not in ('node','model') or not isinstance(row,dict) or row.get('state')!='missing':raise ValueError('invalid mobile Manager selection')
    # Single item per transport operation. No partial multi-node commit before a
    # NeedTransport replay; revalidate the reviewed metadata on every invocation.
    if kind=='model' and not isinstance(row.get('path'),str):raise ValueError('invalid model selection')
    if kind=='node' and row.get('deferred520') is True:
        plan=manager_plan520(base,p,kind=kind,repo=row.get('repo'))
    else:plan=manager_plan_data516(base,p/'data',p.name,kind=kind,only=row.get('path') if kind=='model' else None)
    if row not in plan['nodes' if kind=='node' else 'models']:raise ValueError('mobile Manager candidate changed')
    if kind=='model':
        result=manager_copy_model490(p/'data',base,row)
    elif row['kind']=='github':
        github_plan488(row['repo'],row['version'])
        result=github_stage488(base,row['repo'],row['version'],False)
    else:result=stage_node516(base,row['id'],row['version'])
    return dict(item=result,kind=kind,executed=False,runtime_ready=False)

def manager_pip519(root,base,req):
    commit=req.get('commit');source_sha=req.get('source_sha256');wheel_sha=req.get('wheel_sha256')
    if not isinstance(commit,str) or not re.fullmatch(r'[0-9a-f]{40}',commit):raise ValueError('invalid Manager commit')
    if any(not isinstance(x,str) or not re.fullmatch(r'[0-9a-f]{64}',x) for x in (source_sha,wheel_sha)):raise ValueError('invalid Manager asset identity')
    candidate=root/commit
    if candidate.resolve()!=candidate or not candidate.is_dir():raise ValueError('invalid Manager candidate')
    if read_json(candidate/'receipt.json',8192).get('sha256')!=source_sha:raise ValueError('Manager source changed')
    path=candidate/'manager-approved519.json';old=manager_read519(path)
    if req['op']=='comfy_registry_manager_pip_reset519':
        if req.get('approved') is not True or req.get('requirements')!=old:raise ValueError('Manager deferred reset changed')
        manager_write519(path,[])
        return dict(requirements=[],executed=False,runtime_ready=False)
    p=manager_session516(base,req.get('session'))
    if p is None:return dict(session=None,requirements=[],existing=old,executed=False,runtime_ready=False)
    result=read_json(p/'result.json',8192)
    if any(result.get(k)!=v for k,v in (('commit',commit),('source_sha256',source_sha),('wheel_sha256',wheel_sha))):
        if req['op']=='comfy_registry_manager_pip_plan519' and req.get('session') is None:return dict(session=None,requirements=[],existing=old,executed=False,runtime_ready=False)
        raise ValueError('Manager session source/frontend changed')
    requested=manager_read519(p/'pip-requests519.json')
    pending=sorted(set(requested)-set(old))
    if req['op']=='comfy_registry_manager_pip_plan519':return dict(session=p.name,requirements=pending,existing=old,executed=False,runtime_ready=False)
    if req.get('approved') is not True or req.get('session')!=p.name or not pending or req.get('requirements')!=pending:raise ValueError('Manager deferred approval changed')
    approved=manager_write519(path,sorted(set(old+pending)))
    return dict(session=p.name,requirements=approved,executed=False,runtime_ready=False)

def run512(req):
    op=req.get('op')
    if op not in OPS512 or req.get('prepare_dependencies') is True:
        raise ValueError('mobile Registry acquisition only')
    root=Path(req['root']);base=root.parent
    if not root.is_absolute() or root.resolve()!=root or root.name!='comfy-upstream-v1' or base.name!='ai-runtime' or not root.is_dir():
        raise ValueError('invalid mobile Registry root')
    name=req['transport_stage']
    if not isinstance(name,str) or not re.fullmatch(r'\.registry512-[A-Za-z0-9_-]{1,80}',name):raise ValueError('invalid Registry transport stage')
    stage=base/name
    if not stage.is_dir() or stage.is_symlink() or stage.resolve()!=stage:raise ValueError('invalid Registry transport directory')
    responses=req.get('responses',{})
    if not isinstance(responses,dict) or len(responses)>512:raise ValueError('Registry transport limit')
    def fetch512(url,host,limit,out):
        url_ok(url,host)
        if not isinstance(limit,int) or not 0<limit<=MAX_ARCHIVE:raise ValueError('invalid Registry response limit')
        if url not in responses:raise NeedTransport512(url,host,limit)
        item=responses[url]
        if not isinstance(item,dict):raise ValueError('invalid Registry transport response')
        if 'error' in item:raise ValueError('Registry HTTPS failed: '+str(item['error'])[:300])
        filename=item.get('file')
        if not isinstance(filename,str) or not re.fullmatch(r'response-[0-9]{1,4}',filename):raise ValueError('invalid Registry response filename')
        p=stage/filename
        if p.is_symlink() or not p.is_file() or p.resolve()!=p or type(item.get('size')) is not int or p.stat().st_size!=item['size'] or not 0<p.stat().st_size<=limit:raise ValueError('Registry transport response size/path mismatch')
        with p.open('rb') as f:shutil.copyfileobj(f,out,1024*1024)
    namespace=globals() if _registry_module512 is None else vars(_registry_module512)
    old=namespace['fetch'];namespace['fetch']=fetch512
    try:
        if op in ('comfy_registry_list485','comfy_registry_selection517'):
            return dict(state='done',result=selection517(base,req if op=='comfy_registry_selection517' else None))
        if op in ('comfy_registry_manager_pip_plan519','comfy_registry_manager_pip_apply519','comfy_registry_manager_pip_reset519'):
            return dict(state='done',result=manager_pip519(root,base,req))
        result=manager_mobile516(root,base,req) if op in ('comfy_registry_manager_plan516','comfy_registry_manager_item516') else registry_dispatch512(root,base,req)
        if op=='comfy_registry_workflow_plan487':
            disabled=set(disabled517(base))
            for row in result['packs']:
                if row['state']=='cached' and row['id'].lower() in disabled:row['state']='disabled'
        return dict(state='done',result=result)
    except NeedTransport512 as need:
        return dict(state='transport',url=need.url,host=need.host,limit=need.limit)
    finally:namespace['fetch']=old

def dispatch(raw):
    try:return json.dumps(dict(ok=True,recipe=run512(json.loads(raw))),ensure_ascii=False)
    except Exception as e:return json.dumps(dict(ok=False,error=str(e)[:1000]),ensure_ascii=False)
