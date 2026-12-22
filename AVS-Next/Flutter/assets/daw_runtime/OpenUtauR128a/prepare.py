"""Prepare a separate source tree from a locally reviewed tag; never edit original checkout."""
import argparse, os, pathlib, subprocess, shutil, tarfile, io, re
P=pathlib.Path(__file__).resolve().parent

def patch_path(s):
    anchor='public PathManager() {'
    if s.count(anchor)!=1 or 'AVS_OPENUTAU_PRIVATE_ROOT' in s:raise ValueError('PathManager anchor mismatch')
    return s.replace(anchor,anchor+'''
            var avsRoot = Environment.GetEnvironmentVariable("AVS_OPENUTAU_PRIVATE_ROOT");
            if (string.IsNullOrEmpty(avsRoot) || !Path.IsPathRooted(avsRoot) || !Directory.Exists(avsRoot))
                throw new InvalidOperationException("AVS private data root required");
            if (avsRoot != null) {
                RootPath = AppContext.BaseDirectory;
                DataPath = Path.GetFullPath(avsRoot);
                CachePath = Path.Combine(DataPath, "Cache");
                Directory.CreateDirectory(CachePath);
                HomePathIsAscii = DataPath.All(c => c < 128);
                IsInstalled = false;
                return;
            }
''')

def prepare(src,dest,expected):
    if dest.exists():raise ValueError('destination exists')
    def git(*args):return subprocess.check_output([os.environ.get('AVS_SETUP_GIT') or 'git','-C',str(src),*args])
    tag=git('rev-parse','0.1.565^{commit}').decode().strip()
    if tag!=expected or git('rev-parse','HEAD').decode().strip()!=tag or git('status','--porcelain').strip():raise ValueError('reviewed exact tag and clean checkout required')
    if git('ls-files','--stage').decode().find('160000 ')>=0:raise ValueError('submodules require explicit review')
    # Extract only regular files and directories into new destination, reject links.
    with tarfile.open(fileobj=io.BytesIO(git('archive','--format=tar',tag))) as t:
        for m in t.getmembers():
            if not (m.isfile() or m.isdir()) or pathlib.PurePosixPath(m.name).is_absolute() or '..' in pathlib.PurePosixPath(m.name).parts:raise ValueError('unsafe source archive')
        dest.mkdir();t.extractall(dest,filter='data')
    core=dest/'OpenUtau.Core';host=dest/'AvsOpenUtauHost';host.mkdir()
    cs=core/'OpenUtau.Core.csproj';txt=cs.read_text(encoding='utf-8-sig');anchor='<TargetFramework>netstandard2.1</TargetFramework>'
    if txt.count(anchor)!=1 or '<LangVersion>' in txt:raise ValueError('unexpected Core build settings')
    cs.write_text(txt.replace(anchor,anchor+'<LangVersion>latest</LangVersion>'),encoding='utf-8')
    p=core/'Util/PathManager.cs';p.write_text(patch_path(p.read_text(encoding='utf-8-sig')),encoding='utf-8')
    for name,source in [('AvsCoreRenderR128.cs',P.parent/'OpenUtauR128/AvsCoreRenderR128.cs'),('AvsHeadlessR128a.cs',P/'AvsHeadlessR128a.cs')]:
        shutil.copyfile(source,core/name)
    for name in ['Program.cs','AvsOpenUtauHost.csproj']:shutil.copyfile(P/name,host/name)
    print('Prepared reviewed source:',tag,'\nBuild separately: dotnet publish',host/'AvsOpenUtauHost.csproj','-c Release -r <desktop-RID> --self-contained true -o <bundle>/host')
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('checkout',type=pathlib.Path);p.add_argument('destination',type=pathlib.Path);p.add_argument('--commit',required=True);a=p.parse_args();prepare(a.checkout.resolve(),a.destination.resolve(),a.commit)
