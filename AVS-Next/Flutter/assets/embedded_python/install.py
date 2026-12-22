"""Build an app-private desktop CPython runtime from the approved local SDK.
Port of legacy managed Python isolation and native CPython staging. No pip,
network, external ComfyUI or caller-selected scripts. Windows copies its
approved CPython executable and runtime DLLs; Unix builds the existing C host.
The OS C runtime and native library dependencies are still required.
"""
import hashlib,json,os,pathlib,platform,re,shutil,struct,subprocess,sys,sysconfig,tempfile,zipfile
P=pathlib.Path
VENDOR_SHA='1fa7d13c59c6bc7ee8b22ade97c7e6de1bec706acb409b656f34ea8746a1c204'
def digest(p):
 h=hashlib.sha256()
 with p.open('rb') as f:
  for b in iter(lambda:f.read(1024*1024),b''):h.update(b)
 return h.hexdigest()
def sdk():
 if sys.platform not in ('linux','darwin','win32') or sys.implementation.name!='cpython' or struct.calcsize('P')!=8 or sys.version_info[:2] not in [(3,x) for x in range(10,14)] or platform.machine().lower() not in ('x86_64','amd64','aarch64','arm64'):raise ValueError('unsupported CPython SDK')
 minor='%d.%d'%sys.version_info[:2];std=P(sysconfig.get_path('stdlib')).resolve();base=P(sys.base_prefix).resolve()
 if not (std/'encodings/__init__.py').is_file():raise ValueError('missing CPython standard library')
 if sys.platform=='win32':
  exe=base/'python.exe';dll=base/('python'+minor.replace('.','')+'.dll')
  if not exe.is_file() or not dll.is_file() or not (base/'DLLs').is_dir():raise ValueError('matching Windows CPython runtime missing')
  return None,dll,minor,std
 inc=P(sysconfig.get_config_var('INCLUDEPY') or '/nonexistent');libdir=P(sysconfig.get_config_var('LIBDIR') or '/nonexistent')
 if not (inc/'Python.h').is_file() or not (std/'lib-dynload').is_dir():raise ValueError('matching Python development SDK missing')
 if sys.platform=='linux':
  name=sysconfig.get_config_var('INSTSONAME')
  if not isinstance(name,str) or not re.fullmatch(r'libpython3\.\d+\.so(?:\.\d+)*',name) or not (libdir/name).is_file():raise ValueError('matching Python shared library missing')
  lib=libdir/name
 else:
  # python.org/Homebrew framework and non-framework layouts. Do not load a
  # different interpreter or fall back to a system dylib of another minor.
  candidates=[base/'Python',libdir/('libpython'+minor+'.dylib')]
  for key in ('LDLIBRARY','INSTSONAME'):
   name=sysconfig.get_config_var(key)
   if isinstance(name,str) and name and not name.endswith('.a'):candidates.append(libdir/name)
  lib=next((x for x in candidates if x.is_file()),None)
  if lib is None:raise ValueError('matching macOS CPython dylib/framework missing')
 return inc,lib,minor,std

def host_command(root,mode):
 if sys.platform=='win32':return [str(root/'avs-python-host.exe'),'-I','-S','-B',str(root/'windows_host.py'),mode]
 return [str(root/'avs-python-host'),str(root),mode]

def host_environment():
 if sys.platform=='win32':return {k:os.environ[k] for k in ('SystemRoot','WINDIR','PROCESSOR_ARCHITECTURE','PROCESSOR_ARCHITEW6432','TEMP','TMP') if k in os.environ}
 return {'LANG':'C.UTF-8','LC_ALL':'C.UTF-8'}

def stage_windows(stage,base,minor,assets,private):
 # Reuse the approved official CPython runtime, not the user's installed
 # packages. The DLL ._pth takes precedence over executable discovery.
 dll='python'+minor.replace('.','')+'.dll'
 shutil.copyfile(base/'python.exe',stage/'avs-python-host.exe')
 for name in (dll,'python3.dll','vcruntime140.dll','vcruntime140_1.dll'):
  if (base/name).is_file():shutil.copyfile(base/name,stage/name)
  elif name==dll:raise ValueError('matching Python DLL missing')
 extensions=private/'lib-dynload';extensions.mkdir(parents=True,exist_ok=True)
 for file in (base/'DLLs').iterdir():
  if file.is_file() and file.suffix.lower() in ('.dll','.pyd'):
   shutil.copyfile(file,extensions/file.name)
 if not (extensions/'_ssl.pyd').is_file():raise ValueError('Windows CPython SSL extension missing')
 paths='lib/python'+minor+'\nlib/python'+minor+'/lib-dynload\n'
 for name in ('python'+minor.replace('.','')+'._pth','avs-python-host._pth'):(stage/name).write_text(paths,encoding='ascii')
 for name in ('windows_host.py','probe.py','workflow.py','workflow_extension.py'):shutil.copyfile(assets/name,stage/name)

def mac_tool(*args):
 return subprocess.check_output(args,text=True,timeout=30).strip()

def mac_dependencies(file):
 # install names may contain spaces; preserve all characters before version metadata.
 return [line.strip().split(' (compatibility version',1)[0] for line in mac_tool('/usr/bin/otool','-arch',platform.machine(),'-L',str(file)).splitlines()[1:] if ' (compatibility version' in line]

def relocate_macos(stage,lib,private,exe,minor):
 dylib=stage/'lib'/('libpython'+minor+'.dylib')
 original=mac_tool('/usr/bin/otool','-arch',platform.machine(),'-D',str(lib)).splitlines()[-1].strip()
 if not original:raise ValueError('missing macOS CPython install name')
 def python_dep(name):
  return name==original or name.endswith('/libpython'+minor+'.dylib') or ('/Python.framework/Versions/'+minor+'/Python') in name
 subprocess.run(['/usr/bin/install_name_tool','-id','@rpath/'+dylib.name,str(dylib)],check=True,timeout=30)
 for file in [exe,*sorted((private/'lib-dynload').glob('*.so'))]:
  changed=False
  for dep in mac_dependencies(file):
   if python_dep(dep):
    rel=os.path.relpath(dylib,file.parent).replace(os.sep,'/')
    subprocess.run(['/usr/bin/install_name_tool','-change',dep,'@loader_path/'+rel,str(file)],check=True,timeout=30);changed=True
  if changed or file==exe:subprocess.run(['/usr/bin/codesign','--force','--sign','-',str(file)],check=True,timeout=30)
 subprocess.run(['/usr/bin/codesign','--force','--sign','-',str(dylib)],check=True,timeout=30)
 if '@loader_path/lib/'+dylib.name not in mac_dependencies(exe):raise ValueError('macOS host not linked to private CPython')

def inventory(root):
 result={}
 for p in root.rglob('*'):
  if p.is_symlink():raise ValueError('symlink in private runtime')
  if p.is_file() and p!=root/'receipt.json':result[p.relative_to(root).as_posix()]=digest(p)
  elif not p.is_file() and not p.is_dir():raise ValueError('nonregular entry')
 return result

def run(root,mode,request='{}'):
 p=subprocess.run(host_command(root,mode),input=request,text=True,capture_output=True,encoding='utf-8',timeout=30,check=False,env=host_environment())
 if p.returncode:raise RuntimeError('private CPython host failed: '+p.stderr[-2000:])
 if len(p.stdout)>100000:raise ValueError('host output limit')
 return json.loads(p.stdout)

def probe(root,minor):
 r=run(root,'probe');paths=[str(root/'lib'/('python'+minor)),str(root/'lib'/('python'+minor)/'lib-dynload')]
 if r.get('ok') is not True or r.get('implementation')!='cpython' or r.get('bits')!=64 or '.'.join(map(str,r['version'][:2]))!=minor or not all(r.get(k) is True for k in ('isolated','no_site','ignore_environment','no_user_site','resolver','graph')) or r['version']!=list(sys.version_info[:3]) or r['machine'].lower()!=platform.machine().lower() or [os.path.normcase(os.path.normpath(x)) for x in r['paths']]!=[os.path.normcase(os.path.normpath(x)) for x in paths]:raise ValueError('private CPython ABI/path validation failed: '+str(r))
 return r

def install(root,cc,assets):
 inc,lib,minor,std=sdk();root=root.resolve();root.mkdir(parents=True,exist_ok=True);dest=root/'installed'
 if dest.is_symlink():raise ValueError('invalid installed runtime')
 with tempfile.TemporaryDirectory(prefix='.stage-',dir=root) as tmp:
  stage=P(tmp)/'content';stage.mkdir();libdst=stage/'lib';libdst.mkdir();private=libdst/('python'+minor)
  # Copy approved stdlib only, never site-packages, distro packages, .pth or user modules.
  ignored={'site-packages','dist-packages','__pycache__','test','tests','ensurepip','venv','idlelib','tkinter'}
  for p in std.rglob('*'):
   rel=p.relative_to(std)
   if any(x in ignored or x.startswith('config-') for x in rel.parts) or p.suffix in ('.pyc','.pyo','.pth'):continue
   if p.is_dir() and not p.is_symlink():continue
   if p.is_symlink():
    # Some distro stdlib modules are symlinks to OS-maintained shared files.
    # Only regular files under the approved stdlib itself are accepted.
    if not p.resolve().is_relative_to(std) or not p.is_file():continue
   if not p.is_file():continue
   d=private/rel;d.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(p,d)
  if not (private/'LICENSE.txt').is_file():
   license_path=next((x for x in (P(sys.base_prefix)/'LICENSE.txt',P(sys.base_prefix)/'LICENSE') if x.is_file()),None)
   if license_path is None:raise ValueError('CPython license missing')
   shutil.copyfile(license_path,private/'LICENSE.txt')
  if sys.platform=='win32':stage_windows(stage,P(sys.base_prefix).resolve(),minor,assets,private)
  else:shutil.copyfile(lib,libdst/('libpython'+minor+'.dylib' if sys.platform=='darwin' else lib.name))
  for name in ('avs_dependencies_e11c.py','avs_graph_e11c4c.py','dependency_setup.py','native_numpy.py','native_torch.py','torch_extensions475.py','comfy_models478.py','comfy_source480.py','comfy_frontend481.py','comfy_backend483.py','comfy_gpu527.py','comfy_dependencies484.py','comfy_registry485.py'):shutil.copyfile(assets/name,private/name)
  vendor=assets/'Packaging-E11c-25.0.zip'
  if digest(vendor)!=VENDOR_SHA:raise ValueError('legacy packaging hash mismatch')
  with zipfile.ZipFile(vendor) as z:
   for e in z.infolist():
    if not re.fullmatch(r'_avs_packaging_e11c/[A-Za-z0-9_]+\.py|licenses/packaging-25\.0/LICENSE(?:\.APACHE|\.BSD)?',e.filename):raise ValueError('unexpected vendor entry')
    d=private/e.filename;d.parent.mkdir(parents=True,exist_ok=True);d.write_bytes(z.read(e))
  print('Preparing private CPython host',flush=True)
  # Emit C byte arrays rather than interpolate source as C literals.
  header=P(tmp)/'sources.h'
  workflow=(assets/'workflow.py').read_bytes()+b'\n'+(assets/'workflow_extension.py').read_bytes()
  header.write_text('\n'.join('static const char '+n+'[]={'+','.join(map(str,b))+',0};' for n,b in [('workflow_source',workflow),('probe_source',(assets/'probe.py').read_bytes()),('dependency_source',b'from dependency_setup import dispatch')]),encoding='ascii')
  if sys.platform!='win32':
   flags=['-Wl,-headerpad_max_install_names','-Wl,-rpath,@loader_path/lib'] if sys.platform=='darwin' else ['-Wl,-rpath,$ORIGIN/lib']
   link=lib if sys.platform=='darwin' else libdst/lib.name
   exe=stage/'avs-python-host'
   subprocess.run([cc,'-O2','-I'+str(inc),'-I'+tmp,'-DAVS_PRIVATE_HOME','-DAVS_PY_MINOR="'+minor+'"',str(assets/'host.c'),str(assets/'bridge.c'),str(link),*flags,'-o',str(exe)],check=True,timeout=120)
   if sys.platform=='darwin':relocate_macos(stage,lib,private,exe,minor)
  r=probe(stage,minor);print('Private CPython '+'.'.join(map(str,r['version']))+' verified',flush=True)
  (stage/'receipt.json').write_text(json.dumps({'schema':1,'platform':sys.platform,'host_kind':'windows' if sys.platform=='win32' else 'native','minor':minor,'version':r['version'],'machine':r['machine'],'files':inventory(stage),'sources':{p.name:digest(p) for p in assets.iterdir() if p.is_file()}},sort_keys=True),encoding='utf-8')
  # Validate before publishing; restore the old directory if the rename fails.
  backup=P(tmp)/'previous'
  if dest.exists():dest.rename(backup)
  try:stage.rename(dest)
  except BaseException:
   if backup.exists():backup.rename(dest)
   raise
  try:probe(dest,minor)
  except BaseException:
   dest.rename(stage)
   if backup.exists():backup.rename(dest)
   raise
 print('Embedded CPython and legacy metadata resolver ready',flush=True)
if __name__=='__main__':
 if sys.argv[1:]==['--sdk']:
  try:sdk()
  except ValueError as e:print(str(e),file=sys.stderr);sys.exit(42)
 else:install(P(sys.argv[1]),sys.argv[2],P(sys.argv[3]))
