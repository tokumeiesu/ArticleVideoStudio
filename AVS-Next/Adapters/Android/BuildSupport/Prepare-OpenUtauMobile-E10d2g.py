"""Prepare the pinned mobile Core, not the MAUI GUI. Never install executable code from voicebanks."""
import argparse, hashlib, io, json, pathlib, re, shutil, subprocess, tarfile, tempfile, xml.etree.ElementTree as ET
P=pathlib.Path(__file__).resolve().parent
COMMIT='70382fb81b4357df6d37a30d8d12e9684843fda6'
URL='https://github.com/vocoder712/OpenUtauMobile.git'
OLD='libworldline.so'; NEW='libavs_mobwl.so'

def project(text, core):
    root=ET.fromstring(text)
    # The pinned Core and Builtin projects declare the platform-neutral net9.0.
    # Preserve the earlier Android-only/multitarget fixture contract, but never
    # accept unknown frameworks or ambiguous conditional framework declarations.
    frameworks=[(group, item) for group in root.findall('PropertyGroup')
                for item in group if item.tag in ('TargetFramework', 'TargetFrameworks')]
    if len(frameworks)!=1:
        raise ValueError(f'unexpected mobile framework declarations: {len(frameworks)}')
    group, framework=frameworks[0]
    targets=[part.strip() for part in (framework.text or '').split(';')]
    allowed={'net9.0', 'net9.0-android'}
    if (group.get('Condition') or framework.get('Condition') or
        not targets or len(targets)!=len(set(targets)) or set(targets)-allowed or
        (framework.tag=='TargetFramework' and len(targets)!=1)):
        raise ValueError(f'unexpected mobile framework: {framework.tag}={framework.text!r}')
    framework.tag='TargetFramework';framework.text='net10.0-android'
    for group in list(root):
        if group.tag in ('ItemGroup','PropertyGroup') and 'IsOSPlatform' in group.get('Condition',''):root.remove(group)
    if core:
        found=False
        for group in root.findall('ItemGroup'):
            for item in list(group):
                name=item.get('Include','')
                if item.tag=='PackageReference' and name in ('Microsoft.ML.OnnxRuntime.Managed','Microsoft.ML.OnnxRuntime.DirectML','Vortice.DXGI'):group.remove(item)
                elif item.tag=='PackageReference' and name=='Microsoft.ML.OnnxRuntime':item.set('Version','1.23.2');found=True
        if not found:raise ValueError('missing ORT reference')
    pg=ET.SubElement(root,'PropertyGroup');ET.SubElement(pg,'SupportedOSPlatformVersion').text='26';ET.SubElement(pg,'PublishTrimmed').text='false';ET.SubElement(pg,'LangVersion').text='latest'
    ET.indent(root);return ET.tostring(root,encoding='unicode')+'\n'

def world_synthesis_tokens(block):
    # The pinned pair contains ordinary C# identifiers, punctuation and one
    # string literal (the library name). Keep lexical boundaries and literals;
    # do not compare by deleting whitespace from the raw text.
    if any(mark in block for mark in ('//', '/*', "'", '@', '$', '#')):
        raise ValueError('unexpected syntax in duplicate WorldSynthesis block')
    tokens=re.findall(r'"(?:\\.|[^"\\])*"|[A-Za-z_][A-Za-z_0-9]*|[0-9]+|==|!=|<=|>=|=>|\+\+|--|&&|\|\||\?\?|\?\.|::|<<|>>|[+*/%&|^\-]=|[^\s]',block)
    if [t for t in tokens if t.startswith('"')]!=['"worldline"']:
        raise ValueError('unexpected WorldSynthesis literal')
    return tokens

def patch_worldline(text):
    # Locate the declaration and wrapper independently of line layout. The
    # pinned source uses multiline parameters and nested unsafe blocks. Match
    # tokens, not indentation; count braces rather than guess the closing line.
    text=text.replace('\r\n','\n')
    native_pattern=r'\[\s*DllImport\s*\(\s*"worldline"\s*,\s*CallingConvention\s*=\s*CallingConvention\s*\.\s*Cdecl\s*\)\s*\]\s*static\s+extern\s+int\s+WorldSynthesis\s*\([^;{}]*?\)\s*;'
    wrapper_pattern=r'public\s+static\s+double\s*\[\s*\]\s+WorldSynthesis\s*\([^;{}]*?\)\s*\{'
    natives=list(re.finditer(native_pattern,text)); wrappers=list(re.finditer(wrapper_pattern,text))
    native_count=len(re.findall(r'\bstatic\s+extern\s+int\s+WorldSynthesis\s*\(',text))
    wrapper_count=len(re.findall(r'\bpublic\s+static\s+double\s*\[\s*\]\s+WorldSynthesis\s*\(',text))
    if len(natives) not in (1,2) or len(natives)!=len(wrappers) or native_count!=len(natives) or wrapper_count!=len(wrappers):
        raise ValueError(f'WorldSynthesis declaration mismatch: native={native_count}/{len(natives)}, wrapper={wrapper_count}/{len(wrappers)}')
    blocks=[]
    for n,w in zip(natives,wrappers):
        if n.end()>w.start() or text[n.end():w.start()].strip():raise ValueError('WorldSynthesis wrapper is not adjacent to extern')
        depth=1; end=None
        # Fail closed on unfamiliar syntax in this small, pinned wrapper.
        for m in re.finditer(r'"(?:\\.|[^"\\])*"|//[^\n]*|/\*.*?\*/|[{}]',text[w.end():],re.S):
            t=m.group()
            if t=='{':depth+=1
            elif t=='}':
                depth-=1
                if depth==0:end=w.end()+m.end();break
        if end is None:raise ValueError('unbalanced WorldSynthesis wrapper')
        start=n.start(); line=text.rfind('\n',0,start)+1
        if not text[line:start].strip():start=line
        suffix=re.match(r'[ \t]*(?:\n|$)',text[end:]);end+=suffix.end() if suffix else 0
        block=text[start:end];tokens=world_synthesis_tokens(block)
        if block.count('DllImport')!=1 or 'StructLayout' in block:raise ValueError('unexpected declaration within WorldSynthesis wrapper')
        blocks.append((start,end,tokens))
    if len(blocks)==2:
        a,b=blocks
        if a[1]>b[0] or text[a[1]:b[0]].strip():raise ValueError('WorldSynthesis duplicates are not adjacent')
        if a[2]!=b[2]:
            i=next((i for i,(x,y) in enumerate(zip(a[2],b[2])) if x!=y),min(len(a[2]),len(b[2])))
            raise ValueError(f'non-identical WorldSynthesis declarations: first differing token {i}: {a[2][i:i+1]!r} != {b[2][i:i+1]!r}')
        text=text[:b[0]]+text[b[1]:]
    if not re.search(r'\bstruct\s+SynthRequest\b',text) or not re.search(r'\bstatic\s+extern\s+int\s+Resample\b',text):raise ValueError('unexpected legacy ABI')
    text,count=re.subn(r'(DllImport\s*\(\s*)"worldline"',r'\g<1>"avs_mobwl"',text)
    if not count or re.search(r'DllImport\s*\(\s*"worldline"',text):raise ValueError('legacy import patch failed')
    if len(re.findall(r'\bstatic\s+extern\s+int\s+WorldSynthesis\s*\(',text))!=1 or len(re.findall(wrapper_pattern,text))!=1:raise ValueError('WorldSynthesis deduplication postcondition failed')
    return text

def patch_pinned_worldline(text):
    """Preserve BOTH real overloads; only the vector crosses the native ABI."""
    text=text.replace('\r\n','\n')
    # The caller verified the committed source SHA before entering this routine.
    native=r'\[\s*DllImport\s*\(\s*"worldline"\s*,\s*CallingConvention\s*=\s*CallingConvention\.Cdecl\s*\)\s*\]\s*static\s+extern\s+int\s+WorldSynthesis\s*\([^;{}]*?\)\s*;'
    matches=list(re.finditer(native,text))
    if len(matches)!=2:raise ValueError('pinned WorldSynthesis overloads missing')
    a,b=matches
    matrix=a.group(); vector=b.group()
    for name in ('mgcOrSp','bapOrAp'):
        if matrix.count('double[,] '+name)!=1 or vector.count('double[] '+name)!=1:raise ValueError('unexpected matrix/vector signature')
        matrix=matrix.replace('double[,] '+name,'double[] '+name)
    if world_synthesis_tokens(matrix)!=world_synthesis_tokens(vector):raise ValueError('unexpected native signature difference')
    # Preserve the matrix API but flatten its inputs to row-major vectors explicitly.
    wrapper_start=text.index('public static double[] WorldSynthesis(',a.end())
    wrapper_end=b.start()
    body=text[wrapper_start:wrapper_end]
    if body.count('double[,]')!=2 or body.count('Marshal.Copy(buffer, data, 0, size);')!=1 or body.count('Marshal.FreeCoTaskMem(buffer);')!=1:raise ValueError('unexpected pinned matrix wrapper')
    body_start=body.index('{')
    declaration=body[:body_start]
    wrapper=declaration+'''{
            if (mgcOrSp == null || bapOrAp == null || f0 == null ||
                mgcOrSp.GetLength(0) != f0.Length || bapOrAp.GetLength(0) != f0.Length)
                throw new ArgumentException("WorldSynthesis matrix shape mismatch");
            var mgcFlat = new double[mgcOrSp.Length];
            var bapFlat = new double[bapOrAp.Length];
            Buffer.BlockCopy(mgcOrSp, 0, mgcFlat, 0, checked(mgcFlat.Length * sizeof(double)));
            Buffer.BlockCopy(bapOrAp, 0, bapFlat, 0, checked(bapFlat.Length * sizeof(double)));
            return WorldSynthesis(f0, mgcFlat, isMgc, mgcSize, bapFlat, isBap, fftSize,
                framePeriod, fs, gender, tension, breathiness, voicing);
        }
        '''
    text=text[:a.start()]+wrapper+text[b.start():]
    # C++ bool is a single byte, not the default Win32 BOOL.
    remaining=list(re.finditer(native,text))
    if len(remaining)!=1:raise ValueError('vector import postcondition failed')
    v=remaining[0];sig=v.group().replace('bool isMgc','[MarshalAs(UnmanagedType.I1)] bool isMgc').replace('bool isBap','[MarshalAs(UnmanagedType.I1)] bool isBap')
    if sig.count('UnmanagedType.I1')!=2:raise ValueError('bool ABI patch failed')
    text=text[:v.start()]+sig+text[v.end():]
    # Validate all input arrays before passing raw pointers to the C++ engine.
    anchor='public static double[] WorldSynthesis('
    vector_start=text.index(anchor,text.index(anchor)+len(anchor))
    brace=text.index('{',vector_start)+1
    text=text[:brace]+'''
            if (f0 == null || f0.Length == 0 || fs < 8000 || fs > 192000 ||
                !(framePeriod > 0) || double.IsInfinity(framePeriod) || fftSize < 2 || fftSize > 65536 ||
                (fftSize & (fftSize - 1)) != 0 || (isMgc && mgcSize <= 0))
                throw new ArgumentException("Invalid WorldSynthesis dimensions");
            int bapWidth = isBap ? AvsMobBapSize(fs) : fftSize / 2 + 1;
            int spWidth = isMgc ? mgcSize : fftSize / 2 + 1;
            if (mgcOrSp == null || bapOrAp == null || bapWidth < 0 ||
                mgcOrSp.Length != checked(f0.Length * spWidth) ||
                bapOrAp.Length != checked(f0.Length * bapWidth) ||
                new[] { gender, tension, breathiness, voicing }.Any(x => x != null && x.Length != f0.Length) ||
                (f0.Length - 1) * framePeriod / 1000.0 * fs > 120000000)
                throw new ArgumentException("WorldSynthesis vector shape mismatch");
    '''+text[brace:]
    # Free with the allocator that produced the native result, including F0
    # (which previously leaked). Never call Marshal.FreeCoTaskMem on new[].
    frees=0
    def copy_result(m):
        nonlocal frees
        indent,kind,allocation,count,oldfree=m.groups();frees+=1
        fn='AvsMobFreeDouble' if kind=='double' else 'AvsMobFreeFloat'
        return (indent+'try {\n'+indent+'    if (size < 0 || (size > 0 && buffer == IntPtr.Zero)) throw new InvalidDataException("Invalid Worldline output");\n'+indent+'    var data = new '+kind+'['+allocation+'];\n'+indent+'    if (data.Length > 0) Marshal.Copy(buffer, data, 0, '+count+');\n'+indent+'    return data;\n'+indent+'} finally { '+fn+'(buffer); }')
    # DecodeMgc/Bap return a matrix after copying. Handle those separately.
    matrix_copy=r'(?m)^([ \t]*)var data = new double\[f0Length \* size\];\s*Marshal.Copy\(buffer, data, 0, data.Length\);\s*Marshal.FreeCoTaskMem\(buffer\);'
    def matrix_result(m):
        i=m.group(1)
        return i+'double[] data;\n'+i+'try {\n'+i+'    if (size <= 0 || buffer == IntPtr.Zero) throw new InvalidDataException("Invalid Worldline matrix");\n'+i+'    data = new double[checked(f0Length * size)];\n'+i+'    Marshal.Copy(buffer, data, 0, data.Length);\n'+i+'} finally { AvsMobFreeDouble(buffer); }'
    text,n=re.subn(matrix_copy,matrix_result,text)
    if n!=2:raise ValueError('unexpected decoder ownership contract')
    pat=r'(?m)^([ \t]*)var data = new (double|float)\[(size)\];\s*Marshal.Copy\(buffer, data, 0, (size)\);\s*(Marshal.FreeCoTaskMem\(buffer\);\s*)?return data;'
    text=re.sub(pat,copy_result,text)
    if frees!=4 or 'Marshal.FreeCoTaskMem(buffer)' in text:raise ValueError(f'unexpected Worldline buffer ownership: {frees}')
    text=text.replace('public static class Worldline {','public static class Worldline {\n        [DllImport("avs_mobwl", CallingConvention = CallingConvention.Cdecl)]\n        static extern void AvsMobFreeDouble(IntPtr p);\n        [DllImport("avs_mobwl", CallingConvention = CallingConvention.Cdecl)]\n        static extern void AvsMobFreeFloat(IntPtr p);\n        [DllImport("avs_mobwl", CallingConvention = CallingConvention.Cdecl)]\n        static extern int AvsMobBapSize(int fs);',1)
    text,count=re.subn(r'(DllImport\s*\(\s*)"worldline"',r'\g<1>"avs_mobwl"',text)
    if count!=10 or 'DllImport("worldline"' in text:raise ValueError(f'unexpected pinned native import count {count}')
    return text

def patch_path(text):
    anchor='public PathManager() {'
    if text.count(anchor)!=1:raise ValueError('PathManager anchor mismatch')
    # Replace body, not UI/Maui initialization. Private directory is set before singleton creation.
    start=text.index(anchor)+len(anchor); end=text.index('        public string RootPath',start)
    patched=text[:start]+'''
            string avsRoot = Environment.GetEnvironmentVariable("AVS_MOBILE_OPENUTAU_ROOT") ?? throw new InvalidOperationException("Private AVS OpenUtau root missing");
            if (!Path.IsPathRooted(avsRoot) || !Directory.Exists(avsRoot)) throw new InvalidOperationException("Invalid AVS OpenUtau root");
            RootPath = DataPath = Path.GetFullPath(avsRoot);
            CachePath = Path.Combine(DataPath, "Cache");
            Directory.CreateDirectory(CachePath);
            HomePathIsAscii = DataPath.All(c => c < 128);
            IsInstalled = false;
        }
'''+text[end:]
    return re.sub(r'(?m)^\s*using Microsoft\.Maui\.(?:Devices|Storage);[ \t]*\n', '\n',patched)

def patch_android_onnx(text):
    if text.count('using Vortice.DXGI;')!=1:raise ValueError('unexpected pinned Onnx DXGI import')
    text=text.replace('using Vortice.DXGI;', '')
    a=text.index('public static List<string> getRunnerOptions()');b=text.index('public static InferenceSession getInferenceSession(byte[] model)',a)
    region=text[a:b]
    if not all(x in region for x in ('DXGI.CreateDXGIFactory1','AppendExecutionProvider_DML','AppendExecutionProvider_CoreML','getOnnxSessionOptions')):raise ValueError('unexpected pinned Onnx runner implementation')
    # The original Android branch was CPU-only. AVS's own ONNX EP selection
    # is not changed; do not pretend Windows DirectML or Apple CoreML exists.
    return text[:a]+'''public static List<string> getRunnerOptions() => new List<string> { "CPU" };
        public static List<GpuInfo> getGpuInfo() => new List<GpuInfo> { new GpuInfo { deviceId = 0 } };
        private static SessionOptions getOnnxSessionOptions() => new SessionOptions();
        '''+text[b:]

def readelf(tool,p):return subprocess.check_output([str(tool),'-d','--dyn-syms','-l','-W',str(p)],text=True,errors='replace',timeout=40)
def native(tool,source,target):
    import struct
    data=source.read_bytes()
    if not 64<=len(data)<=64*1024*1024 or data[:6]!=b'\x7fELF\x02\x01' or struct.unpack_from('<HH',data,16)!=(3,183):raise ValueError('Mobile legacy library not ARM64 ELF (LFS pointer or missing library?)')
    out=readelf(tool,source)
    need=set(re.findall(r'\(NEEDED\).*?\[(.*?)\]',out));allowed={'libc.so','libm.so','libdl.so','liblog.so','libandroid.so'}
    errors=[]
    if need-allowed:errors.append('Mobile Worldline dependencies not isolated: '+str(sorted(need-allowed)))
    loads=[l.split() for l in out.splitlines() if l.lstrip().startswith('LOAD ')]
    if not loads or any(int(l[-1],16)<16384 for l in loads):errors.append('Mobile Worldline requires 16 KiB rebuild; LOAD alignments='+repr([l[-1] for l in loads]))
    exports={c[7].split('@')[0] for l in out.splitlines() if len(c:=l.split())>=8 and c[0].endswith(':') and c[4] in ('GLOBAL','WEAK') and c[6]!='UND'}
    required={'F0','DecodeMgc','DecodeBap','WorldSynthesis','Resample','PhraseSynthNew','PhraseSynthDelete','PhraseSynthAddRequest','PhraseSynthSetCurves','PhraseSynthSynth'}
    if required-exports:errors.append('Legacy Worldline symbols missing: '+str(sorted(required-exports)))
    # Do not bind the legacy API to AVS's newer caller-buffer ABI.
    if 'F0FrameCount' in exports or 'WorldSynthesisSampleCount' in exports:errors.append('Unexpected modern Worldline ABI')
    if errors:raise ValueError('; '.join(errors)+'; SHA256='+hashlib.sha256(data).hexdigest())
    soname=re.findall(r'\(SONAME\).*?\[(.*?)\]',out)
    if soname:
        if soname!=[OLD] or data.count(OLD.encode()+b'\0')!=1 or len(OLD)!=len(NEW):raise ValueError('cannot isolate legacy SONAME safely')
        data=data.replace(OLD.encode()+b'\0',NEW.encode()+b'\0')
    target.parent.mkdir(parents=True,exist_ok=True);target.write_bytes(data)
    if soname and re.findall(r'\(SONAME\).*?\[(.*?)\]',readelf(tool,target))!=[NEW]:raise ValueError('legacy SONAME rewrite failed')
    return {'original_sha256':hashlib.sha256(source.read_bytes()).hexdigest(),'packaged_sha256':hashlib.sha256(data).hexdigest(),'abi':'legacy mobile'}

def git(args,cwd=None):return subprocess.check_output(['git',*args],cwd=cwd,timeout=600)
def prepare(dest,tool,sdk=None,defer_native=False,archive_cache=None,managed_only=False):
    if managed_only and not defer_native:raise ValueError("Managed-only requires deferred native build")
    dest=dest.resolve();dest.parent.mkdir(parents=True,exist_ok=True)
    # Build in a fresh directory; no mutable remote branch or reuse of unverified binary.
    stage=pathlib.Path(tempfile.mkdtemp(prefix='mobile-core-',dir=dest.parent));repo=stage/'repo';tree=stage/'tree';tree.mkdir()
    try:
        git(['init',str(repo)]);git(['-C',str(repo),'fetch','--depth=1',URL,COMMIT]);head=git(['-C',str(repo),'rev-parse','FETCH_HEAD']).decode().strip()
        if head!=COMMIT:raise ValueError('Mobile source revision mismatch')
        raw=git(['-C',str(repo),'archive','--format=tar',COMMIT])
        with tarfile.open(fileobj=io.BytesIO(raw)) as t:
            for m in t.getmembers():
                path=pathlib.PurePosixPath(m.name)
                if not (m.isfile() or m.isdir()) or path.is_absolute() or '..' in path.parts or '\\' in m.name:raise ValueError('unsafe source archive')
            t.extractall(tree,filter='data')
        core=tree/'OpenUtau.Core';builtin=tree/'OpenUtau.Plugin.Builtin'
        errors=[]
        def convert(f,fn):
            try:
                original=f.read_bytes();converted=fn(original.decode('utf-8-sig'))
                f.write_text(converted,encoding='utf-8')
                print('[PASS] converted '+f.name,flush=True)
            except (ValueError,OSError,ET.ParseError) as exc:
                digest=hashlib.sha256(original).hexdigest() if 'original' in locals() else 'unavailable'
                errors.append(f'{f.relative_to(tree)}: {exc}; source SHA256={digest}')
        # Audit all independent transformations and the real ELF before failing.
        # This reports multiple blockers in one run, not just the first one.
        for proj,iscore in [(core/'OpenUtau.Core.csproj',True),(builtin/'OpenUtau.Plugin.Builtin.csproj',False)]:
            convert(proj,lambda text,flag=iscore:project(text,flag))
        convert(core/'Util/PathManager.cs',patch_path)
        if sdk is not None or managed_only:convert(core/'Util/Onnx.cs',patch_android_onnx)
        def actual_worldline(text):
            return patch_pinned_worldline(text)
        wl=core/'Render/Worldline.cs'
        if (sdk is not None or managed_only) and wl.is_file() and hashlib.sha256(wl.read_bytes()).hexdigest()!='fccbf8f3a14d4d7f15840f294171b965d66fcf9e441793a2ac7eb5ef2f2227e7':
            errors.append('Worldline.cs: pinned source SHA256 mismatch')
        else:convert(wl,actual_worldline if sdk is not None or managed_only else patch_worldline)
        lib=tree/'OpenUtauMobile/Platforms/Android/Lib/arm64-v8a/libworldline.so'
        receipt=None
        try:
            if not lib.is_file():raise ValueError(f'pinned legacy native library missing: {lib.relative_to(tree)}')
            if sdk is None and not managed_only:raise ValueError('NDK is required to rebuild Mobile Worldline')
            original_hash=hashlib.sha256(lib.read_bytes()).hexdigest()
            if original_hash!='374bcf24ddfe377f1fd250d56f6e258d46cdbc287386e2dbdd45434de966f9ba':raise ValueError('unexpected original Mobile Worldline SHA256')
            if not errors and defer_native:
                receipt={'original_sha256':original_hash,'native_state':'PENDING','abi':'legacy mobile source rebuild'}
            elif not errors:
                import importlib.util
                spec=importlib.util.spec_from_file_location('legacy_builder',P/'Build-MobileWorldline-Fix12.py');builder=importlib.util.module_from_spec(spec);spec.loader.exec_module(builder)
                cache=dest.parent.parent/'Worldline-E10d2e'
                receipt=builder.build(sdk,cache,tree/'avs-native/arm64-v8a'/NEW,tool,archive_cache=archive_cache)
                receipt['original_sha256']=original_hash
                print('[PASS] rebuilt isolated legacy ARM64 library; runtime not tested',flush=True)
        except (ValueError,OSError,subprocess.SubprocessError) as exc:
            errors.append('Legacy Worldline: '+str(exc))
        if errors:
            print('[FAIL] Mobile preparation audit: '+str(len(errors))+' independent blockers',flush=True)
            for error in errors:print('  '+error,flush=True)
            raise ValueError('Mobile preparation audit failed; no staged project published')
        shutil.copyfile(P/'MobileCoreE10d2g'/'AvsCoreRenderR128.cs',core/'AvsCoreRenderR128.cs')
        shutil.copyfile(P/'MobileCoreE10d2g'/'AvsMobileCoreHostE10d2g.cs',core/'AvsMobileCoreHostE10d2g.cs')
        for name in ('AvsMobileScore311.cs','AvsMobileJob311.cs','AvsMobileInterop311.cs'):
            shutil.copyfile(P/'MobileCoreE10d2g'/name,core/name)
        # Retain upstream license and exact revision. Only Core/Builtin + native lib are referenced by AVS.
        receipt.update(commit=COMMIT,source=URL,mode='managed stage; native pending' if defer_native else 'source-integrated; not runtime verified')
        (tree/'avs-mobile-receipt.json').write_text(json.dumps(receipt,indent=2))
        if dest.exists():raise ValueError('destination exists; use fresh stage')
        tree.rename(dest);print(json.dumps(receipt))
    finally:shutil.rmtree(stage,ignore_errors=True)

if __name__=='__main__':
    a=argparse.ArgumentParser();a.add_argument('--dest',type=pathlib.Path,required=True);a.add_argument('--readelf',type=pathlib.Path,required=True);a.add_argument('--sdk',type=pathlib.Path,required=True);a.add_argument('--defer-native',action='store_true');args=a.parse_args();prepare(args.dest,args.readelf,args.sdk,args.defer_native)
