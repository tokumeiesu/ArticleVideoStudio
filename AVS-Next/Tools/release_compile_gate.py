#!/usr/bin/env python3
"""Developer release gate: actual analyzer + cargo check + test compile, on an SDK-equipped host.
Run from any directory. Missing SDK or failed commands are fatal; source is copied.
"""
import argparse, os, shutil, subprocess, sys, tempfile
from pathlib import Path
sys.dont_write_bytecode=True
import build as b

def main():
    p=argparse.ArgumentParser();p.add_argument('target',choices=b.TARGETS);a=p.parse_args()
    root=b.ROOT; folder,_=b.adapter_info(a.target)
    b.run(sys.executable,'-B',root/'Tests/dart_source_gate582.py')
    b.run(sys.executable,'-B',root/'Tests/startup556_imports.py')
    flutter=b.executable('flutter');cargo=b.executable('cargo')
    with tempfile.TemporaryDirectory(prefix='avs-release-gate-') as td:
        work=Path(td);app=work/'app';core=work/'Core';shutil.copytree(root/'Core',core)
        b.run(flutter,'--version');b.run(cargo,'--version')
        b.run(flutter,'create','--no-pub','--platforms='+a.target,'--project-name','avs_next','--org','org.articlevideo.next',app,cwd=work)
        b.stage_gui(root,app,folder)
        b.run(flutter,'pub','get',cwd=app)
        b.run(flutter,'analyze','--no-fatal-infos','--no-fatal-warnings',cwd=app)
        b.run(flutter,'test',cwd=app)
        old=os.environ.get('CARGO_TARGET_DIR');os.environ['CARGO_TARGET_DIR']=str(work/'cargo-target')
        try:b.run(cargo,'check','--workspace','--all-targets',cwd=core);b.run(cargo,'test','--workspace',cwd=core)
        finally:
            if old is None:os.environ.pop('CARGO_TARGET_DIR',None)
            else:os.environ['CARGO_TARGET_DIR']=old
    print('[PASS] actual release compile gate (host '+a.target+'; not device verification)')
if __name__=='__main__':main()
