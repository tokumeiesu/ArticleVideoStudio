"""App-bundled mobile preflight and in-process loopback lifecycle test.
No downloaded Python code is imported or executed. The probe is NOT a ComfyUI API.
Concatenated after the trusted source/frontend parsers by the mobile FFI host.
"""
import importlib.util, json, re, sys
from pathlib import Path

if 'serve_manifest482' not in globals():
    from comfy_source480 import prepare, read_json
    from comfy_frontend481 import serve_manifest482, dependency_report


def bundled_sites492():
    """Only metadata on the isolated interpreter's existing, app-bundled paths."""
    home=Path(sys.prefix).resolve(strict=True)
    paths=[]
    for item in sys.path:
        if not item or not Path(item).is_absolute():
            continue
        p=Path(item).resolve()
        if p.is_relative_to(home) and p.is_dir() and p not in paths:
            paths.append(p)
    if not paths:
        raise ValueError('no app-bundled Python search paths')
    return paths


def mobile_preflight492(req):
    root=Path(req['root']);commit=req['commit']
    source=prepare(root,commit);front=serve_manifest482(root,commit)
    receipt=read_json(root/commit/'receipt.json',8192)
    if front['wheel_sha256']!=req['wheel_sha256'] or receipt['sha256']!=req['source_sha256']:
        raise ValueError('mobile candidate identity changed')
    issues=dependency_report(source['requirements'],bundled_sites492(),front['version'])
    # find_spec for top-level modules only: never import torch/aiohttp or downloaded code.
    modules={n:importlib.util.find_spec(n) is not None for n in ('torch','aiohttp','numpy','PIL','safetensors','asyncio','socket','ssl')}
    return dict(commit=commit,source_sha256=receipt['sha256'],wheel_sha256=front['wheel_sha256'],
                python=sys.version.split()[0],platform=sys.platform,issues=issues,modules=modules,
                metadata_ready=not issues,executed=False,runtime_ready=False,
                code_policy='app-bundled-only')


async def loopback492(session,token,timeout=15):
    """Bind inside the embedded interpreter; serve only one nonce-bound probe.
    No background Python threads, global cwd/argv/env changes, or process exits.
    All accepted connections are closed before returning to the FFI host.
    """
    import asyncio
    completed=asyncio.Event();writers=set();tasks=set();expected=f'GET /avs-mobile-probe/{token} HTTP/1.1'.encode()
    async def handle(reader,writer):
        task=asyncio.current_task();tasks.add(task);writers.add(writer)
        try:
            # Bounded stream and per-client time; do not expose official routes.
            data=await asyncio.wait_for(reader.readuntil(b'\r\n\r\n'),2)
            good=(data.split(b'\r\n',1)[0]==expected and not completed.is_set())
            payload=json.dumps(dict(kind='avs-mobile-transport492',nonce=token,backend=False)).encode() if good else b'not found'
            status=b'200 OK' if good else b'404 Not Found'
            writer.write(b'HTTP/1.1 '+status+b'\r\nContent-Type: '+(b'application/json' if good else b'text/plain')+b'\r\nConnection: close\r\nContent-Length: '+str(len(payload)).encode()+b'\r\n\r\n'+payload)
            await asyncio.wait_for(writer.drain(),2)
            if good:completed.set()
        except (OSError,asyncio.TimeoutError,asyncio.IncompleteReadError,asyncio.LimitOverrunError):
            pass
        finally:
            writer.close()
            try:await asyncio.wait_for(writer.wait_closed(),1)
            except (OSError,asyncio.TimeoutError):pass
            finally:writers.discard(writer);tasks.discard(task)
    server=await asyncio.start_server(handle,'127.0.0.1',0,limit=8192,backlog=4)
    try:
        host,port=server.sockets[0].getsockname()[:2]
        if host!='127.0.0.1' or not port:raise ValueError('invalid loopback listener')
        temp=session/'ready.tmp';ready=session/'ready.json'
        with temp.open('x',encoding='utf8') as f:
            json.dump(dict(nonce=token,port=port),f)
        temp.rename(ready)
        try:await asyncio.wait_for(completed.wait(),timeout)
        except asyncio.TimeoutError:raise ValueError('mobile loopback probe timed out')
    finally:
        server.close();await server.wait_closed()
        for writer in tuple(writers):writer.close()
        # Drain or cancel every accepted connection before Android finalizes Python.
        pending=tuple(tasks)
        if pending:
            done,remaining=await asyncio.wait(pending,timeout=3)
            for task in remaining:task.cancel()
            await asyncio.gather(*pending,return_exceptions=True)
    return dict(nonce=token,transport_ok=True,listener_closed=True,executed=False,runtime_ready=False)


def mobile_transport492(req):
    token=req['nonce'];session=Path(req['session'])
    if (not isinstance(token,str) or not re.fullmatch(r'[0-9a-f]{32}',token) or not session.is_absolute()
        or session.parent.name!='comfy-mobile-probe-v1' or not session.name.startswith('session-')
        or session.resolve()!=session or not session.is_dir() or any(session.iterdir())):
        raise ValueError('invalid private probe session')
    import asyncio
    return asyncio.run(loopback492(session,token))


def dispatch(raw):
    try:
        req=json.loads(raw)
        if req['op']=='mobile_preflight492':result=mobile_preflight492(req)
        elif req['op']=='mobile_transport492':result=mobile_transport492(req)
        else:raise ValueError('unsupported mobile operation')
        return json.dumps(dict(ok=True,recipe=result),ensure_ascii=False)
    except Exception as e:return json.dumps(dict(ok=False,error=str(e)[:1000]),ensure_ascii=False)
