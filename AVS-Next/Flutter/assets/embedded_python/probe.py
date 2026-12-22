# Port of StudioManagedPythonR141a.ProbeCode; execute the copied legacy resolver,
# not third-party code or a project-supplied script.
import sys,struct,json,platform,os,ssl,zlib,hashlib
from avs_dependencies_e11c import validate,discover,parse_requirements
from avs_graph_e11c4c import _api_plan,builtin_outputs,builtin_pixel_dag,pixel_dag_probe

def dispatch(request):
    entries={'foo':{'version':'1.0'},'bar':{'version':'2.0'}}
    meta={'foo':{'requires_python':'>=3.10','requires_dist':['bar>=2']},'bar':{'requires_python':'unspecified','requires_dist':[]}}
    assert validate(entries,meta)['edges']['foo']==['bar']
    try: validate({'foo':entries['foo']},meta)
    except ValueError: pass
    else: raise RuntimeError('dependency rejection failed')
    roots=parse_requirements('foo>=1\n# comment')['roots']
    catalog={'foo':['1.0'],'bar':['1.0','2.0']}
    releases={}
    for name,versions in catalog.items():
        for version in versions:
            releases[name+'=='+version]={'requires_python':'>=3.10','requires_dist':['bar>=2'] if name=='foo' else [],'files':[{'filename':f'{name}-{version}-py3-none-any.whl','sha256':'a'*64,'size':100,'yanked':False}]}
    draft=discover(roots,catalog,releases,'desktop-py3')
    assert draft['state']=='draft' and [(p['name'],p['version']) for p in draft['lock']['packages']]==[('bar','2.0'),('foo','1.0')]
    assert discover(roots,{}, {},'desktop-py3')['state']=='metadata'
    try: parse_requirements('-r requirements.txt')
    except ValueError: pass
    else: raise RuntimeError('unsafe requirement accepted')
    graph={'1':{'class_type':'CheckpointLoaderSimple','inputs':{'ckpt_name':'test.safetensors'}},'2':{'class_type':'SaveImage','inputs':{'images':['1',0],'filename_prefix':'probe'}}}
    plan=_api_plan(graph)
    assert plan['ok'] and not plan['runnable'] and not plan['executed'] and {'torch','safetensors'}<={p['name'] for p in plan['dependency_hints']}
    solid={'a':dict(class_type='EmptyImage',inputs=dict(width=2,height=1,batch_size=1,color=0xff0000)),'b':dict(class_type='EmptyImage',inputs=dict(width=2,height=1,batch_size=1,color=0x0000ff)),'m':dict(class_type='AVSBlendSolidImages',inputs=dict(a=['a',0],b=['b',0],weight=50)),'s':dict(class_type='SaveImage',inputs=dict(images=['m',0],filename_prefix='probe'))}
    assert builtin_outputs(solid)[0]['rgb']==0x800080
    req,png=pixel_dag_probe();assert builtin_pixel_dag(req['workflow'],req['images'])[0]['png']==png
    req,png=pixel_dag_probe();req['images']['a']={'width':1024,'height':1024,'rgb_hex':'0000ffff8000'*(1024*512)}
    from avs_graph_e11c4c import _png_pixels
    import base64
    result=builtin_pixel_dag(req['workflow'],req['images'])[0]
    assert result['width']==1024 and result['height']==1024 and base64.b64decode(result['png'])==_png_pixels(1024,1024,bytes.fromhex('ffff00007fff')*(1024*512))
    assert zlib.decompress(zlib.compress(b'AVS'))==b'AVS' and ssl.OPENSSL_VERSION and hashlib.sha256(b'AVS').digest()
    return json.dumps(dict(ok=True,implementation=sys.implementation.name,version=list(sys.version_info[:3]),bits=struct.calcsize('P')*8,machine=platform.machine(),isolated=bool(sys.flags.isolated),no_site=bool(sys.flags.no_site),ignore_environment=bool(sys.flags.ignore_environment),no_user_site=bool(sys.flags.no_user_site),paths=[os.path.abspath(p) for p in sys.path],resolver=True,graph=True))
