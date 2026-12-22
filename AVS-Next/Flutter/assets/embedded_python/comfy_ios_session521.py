"""Experimental one-session-per-process iOS backend. Never kill/finalize the app.
Only known official worker loop layouts are admitted; explicitly approved modes only.
The immutable upstream file is not rewritten. In-memory AST adaptation changes
only the worker stop condition, idle wait and tracked thread constructor.
"""
import ast, asyncio, importlib, importlib.util, json, os, sys, threading, time, types, shutil, gc
from pathlib import Path
if 'device527' not in globals():
    from comfy_gpu527 import device527,gpu_environment527,gpu_args527,gpu_probe527,gpu_model_device527,idle_release528
if 'ios_identity506' not in globals():
    from comfy_ios_identity521 import ios_identity506,same_file506,ios_core506
if 'inputs507' not in globals():
    from comfy_backend507 import (inputs507,session507,report507,guard508,inspect507,
        archive_loop511,output_catalog510,persist_outputs511,snapshot_dependencies514,shared_model_args509,manager_model_args527,
        snapshot_nodes513,manager_mode515,registry_candidates513,stable493,install_mobile_nodes536,NATIVE_FOLDER536)
    from comfy_manager_commands518 import install_manager518
    from comfy_source480 import inventory,read_json
else:
    dispatch507=dispatch


def named521(node,name):
    return isinstance(node,ast.Name) and node.id==name


def attribute521(node,owner,name):
    return isinstance(node,ast.Attribute) and node.attr==name and named521(node.value,owner)


def compile_main521(source,filename):
    """Fail closed when upstream changes the integration contract."""
    tree=ast.parse(source,filename=filename)
    defs={n.name:n for n in tree.body if isinstance(n,(ast.FunctionDef,ast.AsyncFunctionDef))}
    start=defs.get('start_comfyui');worker=defs.get('prompt_worker');loop=defs.get('prompt_worker_loop',worker)
    if not isinstance(start,ast.FunctionDef) or not isinstance(worker,ast.FunctionDef) or loop is None:raise ValueError('unsupported official start_comfyui/worker contract')
    is_async=isinstance(loop,ast.AsyncFunctionDef)
    if loop is not worker and not is_async:raise ValueError('unsupported worker loop type')
    if not loop.args.args or loop.args.args[0].arg!='q':raise ValueError('unsupported queue parameter')
    loops=[n for n in loop.body if isinstance(n,ast.While) and isinstance(n.test,ast.Constant) and n.test.value is True]
    if len(loops)!=1:raise ValueError('unsupported official worker loop layout')
    main_loop=loops[0]
    if is_async and not any(isinstance(n,ast.Assign) and any(named521(t,'running') for t in n.targets) for n in loop.body):raise ValueError('unsupported concurrent worker layout')
    # Idle loops wake at least four times a second; running jobs are NOT cancelled.
    if is_async:
        waits=[n for n in ast.walk(main_loop) if isinstance(n,ast.Call) and attribute521(n.func,'asyncio','wait_for') and len(n.args)==2 and isinstance(n.args[0],ast.Call) and attribute521(n.args[0].func,'changed','wait')]
        if len(waits)!=1:raise ValueError('unsupported official async idle wait')
        waits[0].args[1]=ast.Call(func=ast.Name(id='_avs_idle521',ctx=ast.Load()),args=[waits[0].args[1]],keywords=[])
    else:
        gets=[k for n in ast.walk(main_loop) if isinstance(n,ast.Call) and attribute521(n.func,'q','get') for k in n.keywords if k.arg=='timeout']
        if len(gets)!=1:raise ValueError('unsupported official sync queue wait')
        gets[0].value=ast.Call(func=ast.Name(id='_avs_idle521',ctx=ast.Load()),args=[gets[0].value],keywords=[])
    stop=ast.parse('not _avs_stop521.is_set()'+(' or bool(running)' if is_async else ''),mode='eval').body
    main_loop.test=stop
    # Park at a worker iteration boundary, after all async tasks are reaped.
    gate=ast.parse("_avs_park522(locals().get('e'))").body[0]
    if is_async:gate=ast.If(test=ast.parse('not running',mode='eval').body,body=[gate],orelse=[])
    main_loop.body.insert(0,gate)
    threads=[n for n in ast.walk(start) if isinstance(n,ast.Call) and attribute521(n.func,'threading','Thread') and any(k.arg=='target' and named521(k.value,'prompt_worker') for k in n.keywords)]
    if len(threads)!=1:raise ValueError('unsupported official worker launch')
    threads[0].func=ast.Name(id='_avs_thread521',ctx=ast.Load())
    # Remove only the CLI entry block which calls start_comfyui. Keep earlier
    # __main__-conditional setup, including the upstream CLI argument parsing.
    entries=[n for n in tree.body if isinstance(n,ast.If) and ast.unparse(n.test) in ("__name__ == '__main__'", "'__main__' == __name__") and any(isinstance(c,ast.Call) and named521(c.func,'start_comfyui') for c in ast.walk(n))]
    if len(entries)!=1:raise ValueError('unsupported official CLI entry')
    tree.body.remove(entries[0]);return compile(ast.fix_missing_locations(tree),filename,'exec')


class Lifecycle521:
    def __init__(self,session,req):
        self.session=session;self.req=req;self.stop=threading.Event();self.thread=None;self.worker_error=None;self.draining=False;self.writes=0;self.runner=None;self.host=None
        self.park_request=threading.Event();self.park_ack=threading.Event();self.park_state="active";self.park_error=None;self.queue=None
    def requested(self):
        p=self.session/'stop521'
        return p.is_file() and not p.is_symlink() and p.stat().st_size==32 and p.read_text()==self.req['nonce']
    def thread_factory(self,*,target,daemon,args):
        if self.thread is not None or daemon is not True:raise ValueError('unexpected worker launch')
        def worker():
            try:target(*args)
            except BaseException as e:self.worker_error=type(e).__name__+': '+str(e)
        self.thread=threading.Thread(target=worker,daemon=True,name='avs-comfy-ios521');return self.thread
    def worker_park522(self,executor):
        if not self.park_request.is_set():return
        try:
            mm=sys.modules.get('comfy.model_management')
            if executor is None or not callable(getattr(executor,'reset',None)) or mm is None:
                raise RuntimeError('unsupported official executor/cache release contract')
            failures=[]
            for name,owner,method in [('unload',mm,'unload_all_models'),('reset',executor,'reset'),('gc',gc,'collect'),('cache',mm,'soft_empty_cache')]:
                try:getattr(owner,method)()
                except BaseException as e:failures.append(name+': '+type(e).__name__+': '+str(e))
            if failures:raise RuntimeError('; '.join(failures))
        except BaseException as e:
            self.park_error=type(e).__name__+': '+str(e)
        self.park_ack.set()
        try:
            while self.park_request.is_set() and not self.stop.is_set():self.stop.wait(.1)
        finally:self.park_ack.clear()
    def tick_park522(self):
        if self.park_state=='parking' and not self.writes and self.queue.get_tasks_remaining()==0:
            self.park_request.set()
            if self.park_ack.is_set():self.park_state='failed' if self.park_error else 'parked'
        elif self.park_state=='resuming' and not self.park_ack.is_set():self.park_state='active'
    def control522(self,op=None):
        if self.draining:raise ValueError('session stopping')
        if manager_mode515(self.req):raise ValueError('Manager session park unsupported: background operations are not tracked')
        if op=='park':
            if self.park_state=='active':self.park_state='parking'
            elif self.park_state not in ('parking','parked'):raise ValueError('cannot park in '+self.park_state)
        elif op=='resume':
            if self.park_state=='parked':self.park_state='resuming';self.park_request.clear()
            elif self.park_state not in ('resuming','active'):raise ValueError('cannot resume in '+self.park_state)
        elif op is not None:raise ValueError('unknown session operation')
        return dict(state=self.park_state,release_attempted=self.park_ack.is_set(),error=self.park_error,interpreter_retained=True)
    def middleware(self,binding,root):
        from aiohttp import web
        auth=guard508(self.req['nonce'],binding,root,(self.session,self.req))
        @web.middleware
        async def access(request,handler):
            async def checked(r):
                if r.path=='/avs/session522':
                    if r.headers.get('X-AVS-Session')!=self.req['nonce']:raise web.HTTPForbidden()
                    if r.method not in ('GET','POST'):raise web.HTTPMethodNotAllowed(r.method,['GET','POST'])
                    op=None
                    if r.method=='POST':
                        if r.content_length not in (4,6):raise web.HTTPBadRequest(text='invalid session operation')
                        op=await r.text()
                        if op not in ('park','resume'):raise web.HTTPBadRequest(text='invalid session operation')
                    try:return web.json_response(self.control522(op),headers={'Cache-Control':'no-store'})
                    except ValueError as e:raise web.HTTPConflict(text=str(e))
                if self.draining and r.headers.get('X-AVS-Session')!=self.req['nonce']:raise web.HTTPServiceUnavailable(text='AVS closing')
                write=r.method not in ('GET','HEAD','OPTIONS')
                if (self.draining or self.park_state!='active') and write:raise web.HTTPServiceUnavailable(text='AVS closing or parked')
                if write:self.writes+=1
                try:return await handler(r)
                finally:
                    if write:self.writes-=1
            return await auth(request,checked)
        return access
    async def drain(self,queue):
        self.draining=True
        while self.writes or queue.get_tasks_remaining()!=0:
            if self.thread is None or not self.thread.is_alive():raise RuntimeError('worker exited with pending jobs')
            await asyncio.sleep(.1)
        self.stop.set()
        while self.thread is not None and self.thread.is_alive():await asyncio.sleep(.1)
        if self.worker_error:raise RuntimeError('official worker failed: '+self.worker_error)


def idle521(value):return min(.25,max(0,float(value))) if value is not None else .25


def run_ios_server521(session,req,tree,static,data,code,names=()):
    """Run the official embedding entry point in the reserved interpreter.
    The C bridge is sealed even after return; do not claim reusable interpreter.
    """
    manager=manager_mode515(req)
    if manager and (req.get('manager_approved515') is not True or req.get('shared_models509') is not False or bool(names)!=bool(req.get('manager_registry524'))):raise ValueError('explicit isolated iOS Manager approval required')
    if names and (req.get('registry513') is not True or req.get('registry_approved513') is not True):raise ValueError('explicit iOS Registry approval required')
    from aiohttp.web import TCPSite,AppRunner
    restore_commands=None
    ctl=Lifecycle521(session,req);binding={};original_start=TCPSite.start;original_setup=AppRunner.setup
    previous_path=list(sys.path);previous_argv=sys.argv;previous_cwd=os.getcwd();previous_main=sys.modules.get('__main__')
    loop=None;server=None;task=None;archive=None;ready=False;error=None
    async def setup(runner):
        if ctl.runner is not None:raise RuntimeError('multiple backend applications refused')
        ctl.runner=runner;runner.app.middlewares.insert(0,ctl.middleware(binding,data/'output'));await original_setup(runner)
    async def start(site):
        if site._host!='127.0.0.1' or ctl.host is not None or ctl.runner is None:raise RuntimeError('unexpected backend bind refused')
        gpu_model_device527(device527(req))
        if not idle_release528():print("AVS automatic model release unavailable",file=sys.stderr,flush=True)
        await original_start(site);sockets=site._server.sockets
        if len(sockets)!=1 or sockets[0].getsockname()[0]!='127.0.0.1':raise RuntimeError('unexpected backend bind')
        ctl.host='127.0.0.1:'+str(sockets[0].getsockname()[1]);binding['host']=ctl.host
    async def serve(start_all):
        nonlocal task,archive,ready
        task=asyncio.create_task(start_all())
        until=time.monotonic()+90
        while ctl.host is None:
            if task.done():task.result();raise RuntimeError('official backend exited before bind')
            if ctl.requested():return
            if time.monotonic()>until:raise TimeoutError('official backend bind timeout')
            await asyncio.sleep(.05)
        if ctl.requested():return
        port=int(ctl.host.rsplit(':',1)[1]);info=await inspect507(port,req['nonce'],persistent=True,manager=manager,native536=NATIVE_FOLDER536 in names)
        if ctl.thread is None or not ctl.thread.is_alive():raise RuntimeError('official worker not running')
        report507(session,req,official_backend=True,persistent=True,port=port,shared_models509=req.get('shared_models509') is True,manager_shared_models527=req.get('manager_shared_models527') is True,ios_session521=True,**info);ready=True
        archive=asyncio.create_task(archive_loop511(session,req,ctl.host,data/'output'))
        while not ctl.requested():
            ctl.tick_park522()
            if task.done():task.result();raise RuntimeError('official backend exited')
            if not ctl.thread.is_alive():raise RuntimeError('official worker exited')
            await asyncio.sleep(.1)
    async def finish():
        nonlocal error
        ctl.draining=True
        ctl.park_request.clear()
        if server is not None:
            try:await ctl.drain(server.prompt_queue)
            except BaseException as e:error=error or str(e)
        # Even a broken queue contract cannot authorize force termination.
        ctl.stop.set()
        while ctl.thread is not None and ctl.thread.is_alive():await asyncio.sleep(.1)
        if ready and ctl.host:
            try:persist_outputs511(session,req,await output_catalog510(ctl.host,req['nonce'],data/'output'))
            except Exception as e:error=error or ('archive: '+str(e))
        for t in (archive,task):
            if t is not None:t.cancel();await asyncio.gather(t,return_exceptions=True)
        if ctl.runner is not None:
            try:await ctl.runner.cleanup()
            except Exception as e:error=error or str(e)
    try:
        if ctl.requested():return dict(stopped=True,started=False,requires_restart=True,worker_stopped=True)
        TCPSite.start=start;AppRunner.setup=setup
        if manager:restore_commands=install_manager518(session,deferred=False)
        sys.path.insert(0,str(tree));os.chdir(tree)
        sys.argv=[str(tree/'main.py'),'--listen','127.0.0.1','--port','0','--disable-auto-launch','--disable-all-custom-nodes',*gpu_args527(device527(req),tree),'--front-end-root',str(static),'--base-directory',str(data),*shared_model_args509(req),*manager_model_args527(req,session),*(['--whitelist-custom-nodes',*names] if names else []),*(['--enable-manager'] if manager else [])]
        module=types.ModuleType('__main__');module.__file__=str(tree/'main.py');module.__dict__.update(_avs_stop521=ctl.stop,_avs_idle521=idle521,_avs_thread521=ctl.thread_factory,_avs_park522=ctl.worker_park522);sys.modules['__main__']=module
        exec(code,module.__dict__)
        loop=asyncio.new_event_loop();returned,server,start_all=module.start_comfyui(asyncio_loop=loop)
        if returned is not loop or not callable(start_all) or not callable(getattr(getattr(server,'prompt_queue',None),'get_tasks_remaining',None)):raise ValueError('official embedding return contract changed')
        ctl.queue=server.prompt_queue
        loop.run_until_complete(serve(start_all))
    except BaseException as e:error=type(e).__name__+': '+str(e)
    finally:
        try:
            if loop is not None:
                loop.run_until_complete(finish())
                # Only after all tracked inference work has ended.
                if ctl.thread is None or not ctl.thread.is_alive():
                    manager=getattr(server,'asset_manager',None)
                    mm=sys.modules.get('comfy.model_management')
                    actions=[(gc,'collect')]
                    if manager is not None:actions.insert(0,(manager,'shutdown'))
                    if mm is not None:actions.extend([(mm,'unload_all_models'),(mm,'soft_empty_cache')])
                    for owner,method in actions:
                        try:getattr(owner,method)()
                        except BaseException as e:error=error or ('cleanup '+method+': '+str(e))
                pending=asyncio.all_tasks(loop)
                for t in pending:t.cancel()
                if pending:loop.run_until_complete(asyncio.gather(*pending,return_exceptions=True))
                loop.run_until_complete(loop.shutdown_asyncgens());loop.close()
            else:
                ctl.stop.set()
                while ctl.thread is not None and ctl.thread.is_alive():time.sleep(.1)
        except BaseException as e:error=error or ('cleanup: '+str(e))
        finally:
            TCPSite.start=original_start;AppRunner.setup=original_setup
            if restore_commands is not None:restore_commands()
            asyncio.set_event_loop(None);sys.path[:]=previous_path;sys.argv=previous_argv;os.chdir(previous_cwd)
            if previous_main is not None:sys.modules['__main__']=previous_main
            else:sys.modules.pop('__main__',None)
    if not ready and not (session/'result.json').exists():report507(session,req,official_backend=False,ios_session521=True,error=error or 'startup cancelled')
    if error:raise RuntimeError(error)
    return dict(stopped=True,started=ready,requires_restart=True,worker_stopped=ctl.thread is None or not ctl.thread.is_alive())


def ios_inputs521(req):
    manager=manager_mode515(req)
    if req.get('shared_models509') is not (not manager):raise ValueError('invalid iOS model store policy')
    if req.get('registry513') is True and not req.get('registry_sha513'):raise ValueError('missing Registry identity')
    candidate,front,sites,_,pure,issues=inputs507(req)
    row,package,marker,binary=ios_identity506(sys.prefix)
    main=candidate/'prepared480/tree/main.py'
    code=compile_main521(main.read_text(encoding='utf8'),str(main))
    return candidate,front,sites,pure,issues,(row,package,marker,binary),code


def launch_ios521(req):
    if sys.platform!='ios' or req.get('approved') is not True or req.get('ios_session521') is not True or req.get('disposable_process') is not False:raise ValueError('explicit signed iOS session approval required')
    if req.get('registry513') is True and req.get('registry_approved513') is not True:raise ValueError('explicit iOS Registry approval required')
    if manager_mode515(req) and req.get('manager_approved515') is not True:raise ValueError('explicit iOS Manager approval required')
    session=session507(req);candidate,front,sites,pure,issues,identity,_=ios_inputs521(req)
    if issues:raise ValueError('official dependencies not satisfied: '+'; '.join(issues))
    tree=session/'upstream';static=session/'frontend';data=session/'data';data.mkdir()
    shutil.copytree(candidate/'prepared480/tree',tree);shutil.copytree(candidate/'frontend481/static',static)
    if inventory(tree)!=read_json(candidate/'prepared480/receipt.json',8*1024**2)['files'] or inventory(static)!=front['assets']:raise ValueError('backend snapshot mismatch')
    code=compile_main521((tree/'main.py').read_text(encoding='utf8'),str(tree/'main.py'))
    if pure is not None:
        copied=snapshot_dependencies514(req,pure,session);sites=[copied if p==pure else p for p in sites]
    names=snapshot_nodes513(req,data)
    if any((tree/'custom_nodes'/name).exists() for name in names):raise ValueError('upstream custom node name collision')
    names=install_mobile_nodes536(session,req,tree,data,names)
    old_path=list(sys.path)
    try:
        sys.path.extend(str(p) for p in sites if str(p) not in sys.path)
        if manager_mode515(req):
            expected=[p/'comfyui_manager/__init__.py' for p in sites if (p/'comfyui_manager/__init__.py').is_file()]
            spec=importlib.util.find_spec('comfyui_manager')
            if len(expected)!=1 or spec is None or not same_file506(spec.origin,expected[0]):raise ValueError('Manager import origin mismatch')
        row,package,marker,binary=identity;spec=importlib.util.find_spec('torch')
        if spec is None or not same_file506(spec.origin,package):raise ValueError('signed torch origin mismatch')
        device=device527(req)
        if device=='mps' and 'torch' in sys.modules and os.environ.get('PYTORCH_ENABLE_MPS_FALLBACK')!='0':raise ValueError('restart app before Metal session')
        gpu_environment527(device)
        torch=importlib.import_module('torch')
        if str(torch.__version__)!=row['version'] or not ios_core506(torch._C,marker,binary) or (torch.tensor([1.,2.])+1).tolist()!=[2.,3.]:raise ValueError('signed torch CPU validation failed')
        gpu_probe527(torch,device)
        return run_ios_server521(session,req,tree,static,data,code,names)
    finally:sys.path[:]=old_path


def dispatch(raw):
    try:
        req=json.loads(raw)
        if req.get('ios_session521') is not True:return dispatch507(raw)
        if sys.platform!='ios':raise ValueError('iOS session only')
        if req['op']=='mobile_backend_preflight507':
            *_,issues,identity,code=ios_inputs521(req);value=dict(issues=issues,executed=False,runtime_ready=False,ios_session521=True)
            if manager_mode515(req):value['manager515']=True
            if req.get('registry513') is True:
                nodes=registry_candidates513(Path(req['root']).parent)
                if stable493(nodes)!=req.get('registry_sha513'):raise ValueError('approved Registry candidates changed')
                value['registry_nodes513']=nodes
        elif req['op']=='mobile_backend_session508':value=launch_ios521(req)
        else:raise ValueError('invalid iOS session request')
        return json.dumps(dict(ok=True,recipe=value),ensure_ascii=False)
    except BaseException as e:return json.dumps(dict(ok=False,error=(type(e).__name__+': '+str(e))[:1000]),ensure_ascii=False)
