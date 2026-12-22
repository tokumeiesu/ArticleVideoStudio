"""Explicit iOS probe of the build-time, signed-app Python torch only.
No downloaded code, no sys.path edits, no Python reinitialization. A native crash
can still kill the app; never invoke this automatically during an update.
"""
if 'tensor497' not in globals():
    from comfy_probe496 import tensor497,dispatch as dispatch496
else:
    dispatch496=dispatch
import importlib,importlib.machinery,importlib.util,json,os,re,sys
from pathlib import Path


if 'ios_identity506' not in globals():
    from comfy_ios_identity521 import regular506,ios_identity506,same_file506,ios_core506


def ios_torch506(req):
    if sys.platform!='ios':raise ValueError('signed iOS bundle required')
    if req.get('approved') is not True:raise ValueError('explicit probe approval required')
    row,package,marker,binary=ios_identity506(sys.prefix)
    # Verify origin before executing torch; signed app resources have already
    # passed the Dart manifest check. No third-party candidate directories used.
    spec=importlib.util.find_spec('torch')
    if spec is None or not same_file506(spec.origin,package):raise ValueError('torch package origin mismatch')
    # Persistent interpreter: never unload/reload native modules. Only request
    # no CPU fallback at first import. This is not proof of GPU kernel dispatch.
    already='torch' in sys.modules
    if not already:os.environ['PYTORCH_ENABLE_MPS_FALLBACK']='0'
    torch=importlib.import_module('torch')
    if not same_file506(getattr(torch,'__file__',None),package) or str(getattr(torch,'__version__',''))!=row['version']:raise ValueError('torch package identity mismatch')
    result=tensor497(torch,lambda _:False,core_check=lambda core:ios_core506(core,marker,binary))
    return dict(source='ios-signed-wheelhouse506',id=row['closure_id'],executed=True,runtime_ready=False,official_backend=False,tensor497=result,imports=[dict(module='torch',import_ok=True)],native_extensions=['torch._C'] if result['native_core'] else [],already_loaded=already,mps_fallback_requested_off=not already)


def dispatch(raw):
    try:
        req=json.loads(raw)
        if req.get('op')!='mobile_ios_torch506':return dispatch496(raw)
        return json.dumps(dict(ok=True,recipe=ios_torch506(req)),ensure_ascii=False)
    except Exception as e:return json.dumps(dict(ok=False,error=str(e)[:1000]),ensure_ascii=False)
