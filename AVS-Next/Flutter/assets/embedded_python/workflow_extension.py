# Only the old metadata planner is used; custom node execution is never invoked.
_legacy_compile_dispatch=dispatch

def dispatch(request):
    result=json.loads(_legacy_compile_dispatch(request))
    if result.get('ok') is True and result['recipe'].get('kind')!='diffusion_batch':
        from avs_graph_e11c4c import _api_plan
        graph=json.loads(json.loads(request)['workflow'])
        if set(graph)=={'prompt'}: graph=graph['prompt']
        plan=_api_plan(graph)
        result['recipe']['dependencyPlan']={'dependencies':plan['dependency_hints'],'runnable':plan['runnable'],'blocked':plan['blocked'],'executed':False}
    return json.dumps(result,ensure_ascii=False)
