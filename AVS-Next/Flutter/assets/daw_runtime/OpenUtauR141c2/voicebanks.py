"""Stage Classic UTAU voicebank ZIPs beside an approved OpenUtau bundle, without executing them."""
import argparse, hashlib, importlib.util, json, os, pathlib, re, shutil, stat, tempfile, urllib.request, urllib.parse, zipfile
P=pathlib.Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('avs_manager',P.parent/'OpenUtauR129e/manage.py')
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
TETO='https://kasaneteto.jp/assets/download/utau/TETO-OUset240323.zip'
TERMS='https://kasaneteto.jp/guideline/voice.html'
MAX_ARCHIVE=2*1024**3
MAX_EXPANDED=4*1024**3
ALLOWED={'.wav','.frq','.ini','.txt','.yaml','.yml','.png','.jpg','.jpeg','.bmp','.gif','.webp','.lab','.json','.map','.llsm','.mrq','.uspec','.dat','.md','.pdf','.html','.htm','.csv','.f0','.dio','.pmk','.stf'}

def safe_parts(name):
    parts=name.rstrip('/').split('/')
    for p in parts:
        if not p or p in ('.','..') or len(p)>240 or any(ord(c)<32 or c in '\\:*?"<>|' for c in p) or p.endswith((' ','.')) or p.split('.')[0].upper() in {'CON','PRN','AUX','NUL',*(f'COM{i}' for i in range(1,10)),*(f'LPT{i}' for i in range(1,10))}:raise ValueError('unsafe ZIP path')
    if len(parts)>24:raise ValueError('ZIP path depth')
    return parts

def ignored_backup(name):
    return pathlib.Path(name).suffix.lower() in {'.bak','.old','.tmp'}

def extract(archive,dest,encoding):
    m.worker.plain(archive)
    if not archive.is_file() or not 0<archive.stat().st_size<=MAX_ARCHIVE:raise ValueError('archive size')
    if encoding not in ('cp932','cp437'):raise ValueError('unsupported ZIP encoding')
    with zipfile.ZipFile(archive,metadata_encoding=encoding) as z:
        infos=z.infolist();seen=set();total=0
        if not 0<len(infos)<=m.worker.MAX_FILES:raise ValueError('ZIP entries limit')
        for i in infos:
            if i.orig_filename!=i.filename:raise ValueError('NUL ZIP path')
            parts=safe_parts(i.filename);key='/'.join(parts).casefold()
            if key in seen:raise ValueError('duplicate ZIP path')
            seen.add(key);kind=stat.S_IFMT(i.external_attr>>16)
            if kind not in (0,stat.S_IFREG,stat.S_IFDIR) or i.flag_bits&1:raise ValueError('unsupported ZIP entry')
            if i.is_dir():continue
            if ignored_backup(parts[-1]):continue
            if pathlib.Path(parts[-1]).suffix.lower() not in ALLOWED:raise ValueError('unsupported voicebank file: '+parts[-1])
            total+=i.file_size
            if total>MAX_EXPANDED:raise ValueError('expanded ZIP limit')
        if shutil.disk_usage(dest).free<total+64*1024**2:raise ValueError('insufficient storage')
        for i in infos:
            out=dest.joinpath(*safe_parts(i.filename))
            if not i.is_dir() and ignored_backup(out.name):continue
            if i.is_dir():out.mkdir(parents=True,exist_ok=True);continue
            out.parent.mkdir(parents=True,exist_ok=True)
            n=0
            with z.open(i) as src,out.open('xb') as dst:
                while block:=src.read(1024*1024):
                    n+=len(block)
                    if n>i.file_size:raise ValueError('ZIP size mismatch')
                    dst.write(block)
            if n!=i.file_size:raise ValueError('ZIP size mismatch')
    roots=sorted({p.parent for p in dest.rglob('*') if p.is_file() and p.name.lower() in ('character.txt','character.yaml','character.yml')})
    if len(roots)!=1:raise ValueError('one Classic voicebank root required')
    root=roots[0]
    if not any(p.is_file() and p.name.lower()=='oto.ini' for p in root.rglob('*')) or not any(p.is_file() and p.suffix.lower()=='.wav' for p in root.rglob('*')):raise ValueError('Classic oto.ini and WAV required')
    return root

class SameSite(urllib.request.HTTPRedirectHandler):
    def redirect_request(self,req,fp,code,msg,headers,newurl):
        u=urllib.parse.urlsplit(newurl)
        if u.scheme!='https' or u.netloc!='kasaneteto.jp':raise ValueError('unexpected official download redirect')
        return super().redirect_request(req,fp,code,msg,headers,newurl)

def download(path):
    opener=urllib.request.build_opener(SameSite())
    with opener.open(TETO,timeout=60) as response,path.open('xb') as out:
        n=0
        while block:=response.read(1024*1024):
            n+=len(block)
            if n>MAX_ARCHIVE:raise ValueError('download limit')
            out.write(block)

def stage(profile,base_hash,source,license,archive=None,encoding='cp932',reuse=False):
    profile=profile.absolute();m.worker.plain(profile)
    if not source.strip() or not license.strip() or max(len(source),len(license))>2048:raise ValueError('source and terms required')
    base=profile/'openutau';expected=m.hexid(base_hash,64);manifest=m.worker.verify(base,expected);m.require_host(base)
    dest=profile/'openutau-voices';dest.mkdir(exist_ok=True);m.worker.plain(dest)
    with tempfile.TemporaryDirectory(prefix='.stage-',dir=dest) as tmp:
        work=pathlib.Path(tmp);local=work/'source.zip'
        if archive is None:
            if source!=TETO or TERMS not in license:raise ValueError('official source/terms mismatch')
            download(local)
        else:
            archive=archive.absolute();m.worker.plain(archive)
            if not archive.is_file() or not 0<archive.stat().st_size<=MAX_ARCHIVE:raise ValueError('archive size')
            with archive.open('rb') as src,local.open('xb') as out:
                n=0
                while block:=src.read(1024*1024):
                    n+=len(block)
                    if n>MAX_ARCHIVE:raise ValueError('archive size')
                    out.write(block)
        archive_hash=m.worker.hashfile(local);unpacked=work/'unpacked';unpacked.mkdir();bank=extract(local,unpacked,encoding)
        size=sum(r['bytes'] for k,r in manifest['files'].items() if k.startswith('host/'))+sum(p.stat().st_size for p in bank.rglob('*') if p.is_file())
        if size>m.worker.MAX_BYTES or shutil.disk_usage(dest).free<size+64*1024**2:raise ValueError('bundle storage limit')
        candidate=work/'candidate';candidate.mkdir();bundle=candidate/'bundle';bundle.mkdir()
        for folder in ('host','voicebanks'):
            (bundle/folder).mkdir()
            if folder=='host':m.copy_reviewed(base/folder,bundle/folder)
        m.worker.verify(base,expected)
        # A stable ASCII directory name avoids encoding-dependent singer folder paths.
        name='avs-'+archive_hash[:24];bank_dest=bundle/'voicebanks'/name;bank_dest.mkdir();m.copy_reviewed(bank,bank_dest,voice=True)
        m.require_host(bundle);h=m.worker.seal(bundle);new_manifest=m.worker.verify(bundle,h)
        if {k:r for k,r in new_manifest['files'].items() if k.startswith('host/')}!={k:r for k,r in manifest['files'].items() if k.startswith('host/')}:raise ValueError('host copy mismatch')
        final=dest/h
        result=dict(schema=1,manifestSha256=h,baseManifestSha256=expected,archiveSha256=archive_hash,source=source,license=license,bankFolder=name,bundle=str(final/'bundle'),status='candidate; approval and actual singer diagnosis required')
        (candidate/'receipt.json').write_text(json.dumps(result,ensure_ascii=False),encoding='utf-8')
        if reuse and final.exists():
            m.worker.plain(final);m.worker.plain(final/'receipt.json')
            old=json.loads((final/'receipt.json').read_text(encoding='utf8'))
            if old!=result:raise ValueError('existing voicebank provenance differs')
            m.worker.verify(final/'bundle',h)
        else:
            m.fresh(final);candidate.rename(final)
        return result

def main():
    p=argparse.ArgumentParser();p.add_argument('--receipt',type=pathlib.Path,required=True);p.add_argument('mode',choices=['voice-import','voice-teto']);p.add_argument('--profile',type=pathlib.Path,required=True);p.add_argument('--base-sha256',required=True);p.add_argument('--source',required=True);p.add_argument('--license',required=True);p.add_argument('--archive',type=pathlib.Path);p.add_argument('--encoding',choices=['cp932','cp437'],default='cp932');a=p.parse_args()
    if (a.mode=='voice-import')!=(a.archive is not None):raise ValueError('archive mode mismatch')
    receipt=m.fresh(a.receipt)
    with receipt.open('x',encoding='utf-8') as f:
        r=stage(a.profile,a.base_sha256,a.source,a.license,a.archive,a.encoding);json.dump(dict(schema=1,mode=a.mode,result=r),f,ensure_ascii=False);f.flush();os.fsync(f.fileno())
if __name__=='__main__':main()
