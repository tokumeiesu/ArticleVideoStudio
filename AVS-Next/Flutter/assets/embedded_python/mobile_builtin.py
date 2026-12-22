"""Bundled validation ABI: only the Avalonia standard and bounded solid DAG evaluators.
No user-provided Python, wheel imports, custom nodes, or external processes.
"""
import json

def dispatch(raw):
    try:
        from avs_graph_e11c4c import builtin_outputs,builtin_pixel_dag
        req=json.loads(raw)
        if set(req)=={'op','workflow'} and req['op']=='builtin':outputs=builtin_outputs(req['workflow'])
        elif set(req)=={'op','workflow','images'} and req['op']=='pixel_graph':outputs=builtin_pixel_dag(req['workflow'],req['images'])
        else:raise ValueError('unsupported bundled operation')
        return json.dumps({'ok':True,'recipe':{'executed':True,'outputs':outputs}},ensure_ascii=False)
    except Exception as ex:
        return json.dumps({'ok':False,'error':str(ex)[:1000]},ensure_ascii=False)
