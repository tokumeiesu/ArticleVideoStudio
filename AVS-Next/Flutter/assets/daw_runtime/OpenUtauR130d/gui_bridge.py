"""GUI bridge for R129e. No trust inference and no host execution."""
import argparse, importlib.util, json, pathlib, os
P=pathlib.Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('avs_manager',P.parent/'OpenUtauR129e/manage.py')
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--receipt',type=pathlib.Path,required=True)
    sub=parser.add_subparsers(dest='mode',required=True)
    b=sub.add_parser('build');b.add_argument('--work',type=pathlib.Path,required=True);b.add_argument('--commit',required=True)
    for arg in ('checkout','voicebanks','native'):b.add_argument('--'+arg,type=pathlib.Path)
    for mode in ('verify','install'):
        v=sub.add_parser(mode);v.add_argument('--bundle',type=pathlib.Path,required=True);v.add_argument('--sha256',required=True)
        if mode=='install':v.add_argument('--profile',type=pathlib.Path,required=True)
    a=parser.parse_args()
    # Reserve the unique GUI job receipt before any side effects. A failed run leaves an empty/partial receipt, never success.
    receipt=m.fresh(a.receipt)
    with receipt.open('x',encoding='utf-8') as f:
        if a.mode=='build':r=m.build(a.work,a.commit,a.checkout,a.voicebanks,a.native)
        elif a.mode=='install':r=m.install(a.bundle,a.profile,a.sha256)
        else:
            h=m.hexid(a.sha256,64);manifest=m.worker.verify(a.bundle.absolute(),h);m.require_host(a.bundle.absolute())
            r=dict(verified=True,manifestSha256=h,files=len(manifest['files']),engine=manifest['engine'])
        json.dump(dict(schema=1,mode=a.mode,result=r),f,ensure_ascii=False);f.flush();os.fsync(f.fileno())
if __name__=='__main__':main()
