"""DAW entry point for the unmodified reviewed legacy OpenUtau worker."""
import argparse, hashlib, json, os, pathlib, runpy, shutil, subprocess, tempfile, wave as wave_module
P=pathlib.Path(__file__).resolve().parent

def parallel_candidate605(root,sha,count):
    # Optional acceleration only. Never refuse ordinary single-host synthesis.
    if count<4:return False
    try:
        cores=len(os.sched_getaffinity(0)) if hasattr(os,'sched_getaffinity') else (os.cpu_count() or 1)
        if cores<18:return False
        budget=runpy.run_path(str(P/'inference_budget.py'))
        need=budget['openutau_estimate']((root/'manifest.json').read_bytes(),sha,True)
        budget['guard_need']('OpenUtau optional second host',2*need,budget['available_memory']())
        return True
    except (OSError,ValueError,RuntimeError,OverflowError,subprocess.SubprocessError):return False

def parallel_batch605(worker,root,sha,jobs,session,work,shared,cancel_file):
    from concurrent.futures import ThreadPoolExecutor
    # Distinct verified singer trees and native caches: DocManager is not
    # thread-safe within one host. Each process owns its own cancellation.
    with worker['song_session373'](root,sha,shared/'parallel605') as (other,_):
        a=work/'host605-a';b=work/'host605-b';a.mkdir();b.mkdir()
        with ThreadPoolExecutor(max_workers=2) as pool:
            first=pool.submit(worker['render_batch595'],root,sha,jobs[::2],session,a,cancel_file=cancel_file)
            second=pool.submit(worker['render_batch595'],root,sha,jobs[1::2],other,b,cancel_file=cancel_file)
            first.result();second.result()


def execute(root,sha,mode,inp,out,extra=None):
    if mode not in ('openutau-list','openutau-render') or (mode=='openutau-render' and extra is None):raise ValueError('Invalid OpenUtau mode')
    runpy.run_path(str(P/'inference_budget.py'))['guard_openutau'](root,sha,mode=='openutau-render')
    return runpy.run_path(str(P/'MidiR129a/openutau.py'))['run'](root,sha,mode,inp,out,extra)

def execute_batch589(root,sha,mode,inp,out,cache,cancel_file=None):
    """One verified, locked singer/cache session for all missing phrases."""
    if mode not in ('openutau-list','openutau-batch'):raise ValueError('Invalid cached mode')
    worker=runpy.run_path(str(P/'MidiR129a/openutau.py'))
    worker['cancel_probe809'](cancel_file)
    runpy.run_path(str(P/'inference_budget.py'))['guard_openutau'](root,sha,mode=='openutau-batch')
    with worker['song_session373'](root,sha,cache,cancel_file=cancel_file) as (session,shared):
        if mode=='openutau-list':
            registry_cache=shared/'registry589.json'
            try:
                worker['plain'](registry_cache)
                if registry_cache.stat().st_size>1024*1024:raise ValueError('cached registry size')
                receipt=json.loads(registry_cache.read_text(encoding='utf-8'));registry=receipt['registry']
                if receipt['schema']!=1 or receipt['bundleManifestSha256']!=sha.lower() or not isinstance(registry['singers'],list) or not isinstance(registry['phonemizers'],list) or len(registry['singers'])>1024 or len(registry['phonemizers'])>1024:raise ValueError('cached registry identity')
                if any(not isinstance(r,dict) or set(r)!={'id','name'} or any(not isinstance(v,str) or len(v)>1024 for v in r.values()) for r in registry['singers']) or any(not isinstance(v,str) or len(v)>1024 for v in registry['phonemizers']):raise ValueError('cached registry format')
            except (OSError,ValueError,KeyError,TypeError):
                receipt=worker['run'](root,sha,mode,inp,out,None,session=session,cancel_file=cancel_file)
                tmp=None
                try:
                    with tempfile.NamedTemporaryFile(dir=shared,prefix='registry-',delete=False) as f:tmp=pathlib.Path(f.name)
                    shutil.copyfile(out/'receipt.json',tmp);os.replace(tmp,registry_cache)
                except OSError:pass
                finally:
                    if tmp is not None:tmp.unlink(missing_ok=True)
                return receipt
            worker['cancel_probe809'](cancel_file)
            out.mkdir();worker['base'].save_json(out/'registry.json',registry);worker['base'].save_json(out/'receipt.json',receipt);return receipt
        if inp.stat().st_size>8*1024*1024:raise ValueError('batch request size')
        rows=json.loads(inp.read_text(encoding='utf-8'))
        if not isinstance(rows,list) or not 1<=len(rows)<=1024:raise ValueError('batch size')
        bridge=runpy.run_path(str(P/'score_bridge.py'))['vocal']
        out.mkdir();total=0
        phrase_cache=shared/'avs-phrases589';phrase_cache.mkdir(exist_ok=True);worker['plain'](phrase_cache)
        worker['trim_cache373'](phrase_cache,limit=256*1024**2)
        missing595=[]
        for i,row in enumerate(rows):
            if cancel_file is not None and cancel_file.exists():raise InterruptedError('歌唱処理を中止しました')
            legacy,config=bridge(row['score'],row['track'],row['channel'],row['config'])
            total+=len(legacy['notes'])
            if total>1024:raise ValueError('batch note limit')
            request=out/f'input-{i}';request.mkdir()
            score=request/'score.json';settings=request/'config.json'
            score.write_text(json.dumps(legacy,ensure_ascii=False,allow_nan=False),encoding='utf-8')
            settings.write_text(json.dumps(config,ensure_ascii=False,allow_nan=False),encoding='utf-8')
            target=out/f'phrase-{i}'
            key=hashlib.sha256(json.dumps(['avs-phrase589-v1',sha,legacy,config],ensure_ascii=False,sort_keys=True,separators=(',',':'),allow_nan=False).encode()).hexdigest()
            wav=phrase_cache/(key+'.wav');meta=phrase_cache/(key+'.json');hit=False
            try:
                worker['plain'](wav);worker['plain'](meta)
                if meta.stat().st_size>512*1024 or wav.stat().st_size>48000*4*32+65536:raise ValueError('cached phrase size')
                receipt=json.loads(meta.read_text(encoding='utf-8'))
                if receipt['schema']!=1 or receipt['engine']!='OpenUtau 0.1.565' or receipt['bundleManifestSha256']!=sha.lower() or receipt['scoreSha256']!=worker['base'].digest(legacy) or any(receipt[k]!=config[k] for k in ('singer','phonemizer','source','license','expressions')) or receipt['wav']!=worker['wav_info'](wav):raise ValueError('cached phrase identity')
                target.mkdir();shutil.copyfile(wav,target/'singing.wav');shutil.copyfile(meta,target/'receipt.json');hit=True
                os.utime(wav,None);os.utime(meta,None)
            except (OSError,ValueError,KeyError,TypeError,EOFError,wave_module.Error):
                # Invalid / evicted cache is a miss, never a synthetic voice.
                if target.exists() and not hit:shutil.rmtree(target)
            if not hit:
                missing595.append((score,target,settings,wav,meta))
        def publish595(target,wav,meta):
            # Same-volume temporary files; a torn pair is detected as a miss.
            for source,destination in ((target/'singing.wav',wav),(target/'receipt.json',meta)):
                tmp=None
                try:
                    with tempfile.NamedTemporaryFile(dir=phrase_cache,prefix='stage-',delete=False) as f:tmp=pathlib.Path(f.name)
                    shutil.copyfile(source,tmp);os.replace(tmp,destination)
                except OSError:pass # A full cache must not invalidate real audio.
                finally:
                    if tmp is not None:tmp.unlink(missing_ok=True)
        if len(missing595)>1 and worker['batch_capable595'](session):
            try:
                jobs=[r[:3] for r in missing595]
                if parallel_candidate605(root,sha,len(jobs)):
                    print('OpenUtau 605: two isolated hosts',flush=True)
                    parallel_batch605(worker,root,sha,jobs,session,out,shared,cancel_file)
                else:worker['render_batch595'](root,sha,jobs,session,out,cancel_file=cancel_file)
            except InterruptedError:raise
            except (OSError,RuntimeError,subprocess.TimeoutExpired,ValueError,EOFError,wave_module.Error) as e:
                # A batch-specific failure must not disable the legacy path. Preserve diagnostics.
                (out/'batch595.failure.txt').write_text(str(e),encoding='utf-8')
                for _,target,_,_,_ in missing595:
                    if target.exists() and not (target/'receipt.json').is_file():shutil.rmtree(target)
            finally:
                for _,target,_,wav,meta in missing595:
                    if (target/'receipt.json').is_file():publish595(target,wav,meta)
        for score,target,settings,wav,meta in missing595:
            if cancel_file is not None and cancel_file.exists():raise InterruptedError('歌唱処理を中止しました')
            if not (target/'receipt.json').is_file():
                worker['run'](root,sha,'openutau-render',score,target,settings,session=session,cancel_file=cancel_file)
                publish595(target,wav,meta)
        worker['trim_cache373'](phrase_cache,limit=256*1024**2)
        if cancel_file is not None and cancel_file.exists():raise InterruptedError('歌唱処理を中止しました')
        return {'count':len(rows)}

def main():
    p=argparse.ArgumentParser();p.add_argument('mode',choices=['openutau-list','openutau-render','openutau-batch']);p.add_argument('input',type=pathlib.Path);p.add_argument('output',type=pathlib.Path);p.add_argument('--extra',type=pathlib.Path);p.add_argument('--runtime',type=pathlib.Path,required=True);p.add_argument('--sha256',required=True);p.add_argument('--cache',type=pathlib.Path);p.add_argument('--cancel-file',type=pathlib.Path);a=p.parse_args()
    if a.cache is not None: result=execute_batch589(a.runtime.absolute(),a.sha256,a.mode,a.input.absolute(),a.output.absolute(),a.cache.absolute(),a.cancel_file)
    else: result=execute(a.runtime.absolute(),a.sha256,a.mode,a.input.absolute(),a.output.absolute(),a.extra)
    print(json.dumps(result,ensure_ascii=False))
if __name__=='__main__':main()
