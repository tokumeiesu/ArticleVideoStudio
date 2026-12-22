"""Shared AOT source staging for the pinned Foundation mobile Core.
Only the isolated fetched source is adapted. No dynamic plugin loading or
replacement of the old renderer. Actual target compilation is mandatory.
"""
import re, xml.etree.ElementTree as ET, subprocess, pathlib, os, shutil, tempfile, json, sys, argparse


def neutral_project(text,core):
    root=ET.fromstring(text)
    targets=root.findall('PropertyGroup/TargetFramework')
    if len(targets)!=1 or targets[0].text not in ('net10.0-android','net10.0-ios'):
        raise ValueError('Expected Foundation mobile project')
    targets[0].text='net10.0'
    for pg in root.findall('PropertyGroup'):
        for x in list(pg):
            if x.tag in ('SupportedOSPlatformVersion','PublishTrimmed'):pg.remove(x)
    for group in root.findall('ItemGroup'):
        for x in list(group):
            if x.tag!='PackageReference':continue
            n=x.get('Include')
            if n in ('Microsoft.Maui.Essentials','System.Text.Json'):group.remove(x)
            elif core and n=='Microsoft.ML.OnnxRuntime':
                if x.get('Version')!='1.23.2':raise ValueError('ORT version drift')
                x.set('Include','Microsoft.ML.OnnxRuntime.Managed')
    if core and len([x for x in root.findall('ItemGroup/PackageReference') if x.get('Include')=='Microsoft.ML.OnnxRuntime.Managed' and x.get('Version')=='1.23.2'])!=1:
        raise ValueError('Managed ORT reference missing/duplicate')
    ET.indent(root);return ET.tostring(root,encoding='unicode')+'\n'


def patch_registry(text):
    """Pinned DocManager region verified against 70382fb. Keep Initialize,
    factory construction, factory ordering and renderer unchanged. The host
    registers the statically linked Builtin assembly before Core starts.
    """
    text=text.replace('\r\n','\n')
    start='public void SearchAllLegacyPlugins()'; end='#region Command Queue'
    if text.count(start)!=1 or text.count(end)!=1:raise ValueError('Pinned DocManager anchors changed')
    a=text.index(start);b=text.index(end,a);region=text[a:b]
    if not all(x in region for x in ('PluginLoader.LoadAll','public void SearchAllPlugins()', 'Assembly.LoadFile(file)', 'Assembly.Load("OpenUtau.Plugin.Builtin")','PhonemizerFactory.Get(type)','DistinctBy(factory => factory.type)','OrderBy(factory => factory.tag)')):
        raise ValueError('Pinned DocManager registry contract changed')
    return text[:a]+'''public void SearchAllLegacyPlugins() {
            Plugins = new Plugin[0]; // AVS does not execute external legacy plugins.
        }
        public void SearchAllPlugins() {
            var phonemizerFactories = new List<PhonemizerFactory>();
            foreach (var type in AvsMobileJob311.BuiltinTypes()) {
                var factory = PhonemizerFactory.Get(type);
                if (factory == null) throw new InvalidOperationException("Missing bundled phonemizer metadata: " + type.FullName);
                phonemizerFactories.Add(factory);
            }
            PhonemizerFactories = phonemizerFactories.DistinctBy(factory => factory.type)
                .OrderBy(factory => factory.tag).ToArray();
            if (PhonemizerFactories.Length == 0) throw new InvalidOperationException("No bundled Classic phonemizer");
        }
        '''+text[b:]


def patch_job(text):
    # The exact old Job API is preserved outside the registration boundary.
    start='    static Assembly? builtin;';end='    // Use the same fixed registry'
    if text.count(start)!=1 or text.count(end)!=1:raise ValueError('Pinned AVS job registry changed')
    a=text.index(start);b=text.index(end,a)
    if 'Assembly.Load("OpenUtau.Plugin.Builtin")' not in text[a:b]:raise ValueError('Pinned AVS job loader changed')
    return text[:a]+'''    static IReadOnlyDictionary<Type, Func<OpenUtau.Api.Phonemizer>>? builtinFactories;
    public static void RegisterBuiltin(Assembly assembly, IReadOnlyDictionary<Type, Func<OpenUtau.Api.Phonemizer>> factories) {
        if (assembly.GetName().Name != "OpenUtau.Plugin.Builtin" || factories.Count < 4 || factories.Count > 5 ||
            !factories.ContainsKey(typeof(DefaultPhonemizer)) || factories.Keys.Any(t =>
                !AllowedPhonemizer(t.FullName ?? "") || (t.Assembly != assembly && t != typeof(DefaultPhonemizer))))
            throw new InvalidDataException("Unexpected built-in registry");
        Interlocked.CompareExchange(ref builtinFactories, factories, null);
    }
    static IReadOnlyDictionary<Type, Func<OpenUtau.Api.Phonemizer>> GetBuiltin() =>
        builtinFactories ?? throw new InvalidOperationException("Builtin assembly was not registered");
    static void LoadBuiltin() { _ = GetBuiltin(); }
    internal static IEnumerable<Type> BuiltinTypes() => GetBuiltin().Keys;
    internal static OpenUtau.Api.Phonemizer CreateBuiltin(Type type) => GetBuiltin().TryGetValue(type, out var factory)
        ? factory() : throw new InvalidDataException("Unbundled phonemizer: " + type.FullName);
'''+text[b:]


def patch_factory(text):
    old='Activator.CreateInstance(type) as Phonemizer'
    if text.count(old)!=1 or 'type.GetCustomAttribute<PhonemizerAttribute>()' not in text:raise ValueError('Pinned phonemizer factory changed')
    return text.replace(old,'OpenUtau.Core.AvsMobileJob311.CreateBuiltin(type)')


def exports(text,tree):
    # Required classes are confirmed in the pinned source. A separately named
    # JapaneseCV implementation is optional: only register it if declared in
    # this fixed checkout. DefaultPhonemizer already implements CV alias lookup.
    classes=['JapaneseVCVPhonemizer','JapaneseCVVCPhonemizer','JapanesePresampPhonemizer']
    base=tree/'OpenUtau.Plugin.Builtin'
    optional=base/'JapaneseCVPhonemizer.cs'
    if optional.is_file():classes.append('JapaneseCVPhonemizer')
    for name in classes:
        content=(base/(name+'.cs')).read_text(encoding='utf-8-sig')
        if not re.search(r'\bnamespace\s+OpenUtau\.Plugin\.Builtin\b',content) or not re.search(r'\bpublic\s+class\s+'+name+r'\b',content):raise ValueError('Pinned phonemizer type mismatch '+name)
    names=['OpenUtau.Core.DefaultPhonemizer',*('OpenUtau.Plugin.Builtin.'+n for n in classes)]
    old='AvsMobileJob311.RegisterBuiltin(typeof(OpenUtau.Plugin.Builtin.JapaneseVCVPhonemizer).Assembly);'
    if text.count(old)!=1:raise ValueError('Pinned host registration changed')
    rows=',\n                '.join('[typeof('+n+')] = static () => new '+n+'()' for n in names)
    # Share exactly the same fixed registry between ABI and managed diagnostic.
    registry='''    public static void RegisterBuiltinForHost() {
        AvsMobileJob311.RegisterBuiltin(typeof(OpenUtau.Plugin.Builtin.JapaneseVCVPhonemizer).Assembly,
                new System.Collections.Generic.Dictionary<Type, Func<OpenUtau.Api.Phonemizer>> {
                '''+rows+'\n                });\n    }\n'
    anchor='public static class AvsOpenUtau312Exports {'
    if text.count(anchor)!=1:raise ValueError('Pinned ABI class changed')
    return text.replace(old,'RegisterBuiltinForHost();').replace(anchor,anchor+'\n'+registry)


def patch_interop(text):
    # NativeAOT exports are declared in the entry assembly only; do not
    # introduce a second unmanaged entry declaration in the referenced Core.
    text,count=re.subn(r'(?m)^    \[UnmanagedCallersOnly\(EntryPoint="avs_openutau311_(?:abi|call|cancel)"\)\]\n','',text)
    if count!=3:raise ValueError('Pinned Core ABI declarations changed')
    return text


def stage(tree):
    core=tree/'OpenUtau.Core';builtin=tree/'OpenUtau.Plugin.Builtin'
    changes={core/'OpenUtau.Core.csproj':lambda t:neutral_project(t,True),builtin/'OpenUtau.Plugin.Builtin.csproj':lambda t:neutral_project(t,False),core/'DocManager.cs':patch_registry,core/'Api/PhonemizerFactory.cs':patch_factory,core/'AvsMobileJob311.cs':patch_job,core/'AvsMobileInterop311.cs':patch_interop}
    # Validate all transformations before writing any result.
    outputs={p:fn(p.read_text(encoding='utf-8-sig')) for p,fn in changes.items()}
    for p,t in outputs.items():p.write_text(t,encoding='utf8')


def source_project(tree,native,target):
    if target not in ('android','ios'):raise ValueError('AOT target')
    root=ET.Element('Project',Sdk='Microsoft.NET.Sdk');pg=ET.SubElement(root,'PropertyGroup')
    settings={'TargetFramework':'net10.0','AssemblyName':'libavs_openutau' if target=='android' else 'AvsOpenUtau','PublishAot':'true','PublishAotUsingRuntimePack':'true','NativeLib':'Shared','IlcGenerateCompleteTypeMetadata':'true','IlcGenerateStackTraceData':'true','InvariantGlobalization':'false','Nullable':'enable','TrimmerSingleWarn':'false'}
    for k,v in settings.items():ET.SubElement(pg,k).text=v
    group=ET.SubElement(root,'ItemGroup')
    for n in ('OpenUtau.Core','OpenUtau.Plugin.Builtin'):
        ET.SubElement(group,'ProjectReference',Include=str((tree/n/(n+'.csproj')).resolve()));ET.SubElement(group,'TrimmerRootAssembly',Include=n)
    # Keep metadata for the existing YAML/JSON paths; this is not proof that
    # their dynamic generic instantiations are AOT-safe.
    for n in ('YamlDotNet','Newtonsoft.Json'):ET.SubElement(group,'TrimmerRootAssembly',Include=n)
    ET.SubElement(group,'DirectPInvoke',Include='avs_mobwl' if target=='android' else '@rpath/avs_mobwl.framework/avs_mobwl')
    ET.SubElement(group,'NativeLibrary',Include=str(native.resolve()))
    flags=('-Wl,-z,max-page-size=16384','-Wl,-soname,libavs_openutau.so','-Wl,--no-undefined') if target=='android' else ('-Wl,-headerpad_max_install_names',)
    for flag in flags:ET.SubElement(group,'LinkerArg',Include=flag)
    ET.indent(root);return ET.tostring(root,encoding='unicode')+'\n'


def compile_managed(dotnet,project,log,env):
    """Compile the actual Core/Builtin first (not a dummy AOT library).
    Separate this stage from target ILC/link failures. Never fake success.
    """
    with log.open('wb') as f:
        try:subprocess.run([dotnet,'build',str(project),'-c','Release','-f','net10.0','-p:PublishAot=false','-p:PublishAotUsingRuntimePack=false','-p:EnableTrimAnalyzer=true','-p:EnableAotAnalyzer=true'],cwd=project.parent,env=env,stdout=f,stderr=subprocess.STDOUT,check=True,timeout=1800)
        except (subprocess.CalledProcessError,subprocess.TimeoutExpired) as e:
            f.flush()
            with log.open('rb') as r:r.seek(max(0,log.stat().st_size-16384));tail=r.read().decode('utf8',errors='replace')
            raise RuntimeError('OpenUtau managed compilation failed before NativeAOT:\n'+tail) from e


def patch_singleton319(text):
    # The actual pinned Core uses private constructors via Activator. Preserve
    # the original lazy singleton semantics but declare the trim requirement.
    old='class SingletonBase<T> where T : class'
    if text.count(old)!=1 or text.count('Activator.CreateInstance(typeof(T), true)')!=1:
        raise ValueError('Pinned SingletonBase contract changed')
    return text.replace(old,'class SingletonBase<[System.Diagnostics.CodeAnalysis.DynamicallyAccessedMembers(System.Diagnostics.CodeAnalysis.DynamicallyAccessedMemberTypes.PublicConstructors | System.Diagnostics.CodeAnalysis.DynamicallyAccessedMemberTypes.NonPublicConstructors)] T> where T : class')


def patch_preferences319(text,kind):
    models={'preferences':('SerializablePreferences','PreferencesModel'),'presets':('SerializableNotePresets','NotePresetsModel')}
    name,model=models[kind]
    old='JsonConvert.SerializeObject(Default, Formatting.Indented)'
    load='JsonConvert.DeserializeObject<'+name+'>('
    # Only replace the two private Core persistence paths, not all upstream JSON.
    if text.count(old)!=1 or text.count(load)!=1:
        raise ValueError('Pinned Core private JSON contract changed: '+kind)
    text=text.replace(old,'System.Text.Json.JsonSerializer.Serialize(Default, AvsCoreJson319.Default.'+model+')')
    expr=re.compile(re.escape(load)+r'\s*(File.ReadAllText\(PathManager.Inst.[A-Za-z]+, Encoding.UTF8\))\)')
    text,count=expr.subn(lambda m:'System.Text.Json.JsonSerializer.Deserialize('+m[1]+', AvsCoreJson319.Default.'+model+')',text)
    if count!=1:raise ValueError('Pinned Core private JSON input changed: '+kind)
    if kind=='presets':
        # Upstream constructor parameter names differ from serialized field names.
        for cls in ('PortamentoPreset','VibratoPreset'):
            pattern=r'public '+cls+r'\s*\(string name,'
            text,n=re.subn(pattern,lambda m:'public '+cls+'() { }\n            '+m[0],text)
            if n!=1:raise ValueError('Pinned preset constructor changed: '+cls)
        # Match Preferences' existing null protection. A null preset file must
        # not break UNote or UVibrato construction.
        anchor='AvsCoreJson319.Default.NotePresetsModel);'
        if text.count(anchor)!=1:raise ValueError('Pinned note presets load drift')
        text=text.replace(anchor,anchor+'\n                    if (Default == null) Reset();')
    return text


def stage_models319(tree):
    import mobile_openutau311 as prior
    core=tree/'OpenUtau.Core'
    host=core/'AvsMobileCoreHostE10d2g.cs'
    original=host.read_text(encoding='utf-8-sig')
    old='Yaml.DefaultDeserializer.Deserialize<UProject>(File.ReadAllText(score,Encoding.UTF8))'
    if original.count(old)!=1:raise ValueError('Pinned Core score reader changed')
    changes={host:original.replace(old,'AvsMobileProject319.Parse(File.ReadAllText(score,Encoding.UTF8))'),
        core/'Util/SingletonBase.cs':patch_singleton319((core/'Util/SingletonBase.cs').read_text(encoding='utf-8-sig')),
        core/'Util/Preferences.cs':patch_preferences319((core/'Util/Preferences.cs').read_text(encoding='utf-8-sig'),'preferences'),
        core/'Util/NotePresets.cs':patch_preferences319((core/'Util/NotePresets.cs').read_text(encoding='utf-8-sig'),'presets')}
    dest=core/'AvsAotModels319.cs'
    if dest.exists():raise ValueError('AOT model source collision')
    content=(prior.ANDROID/'MobileCoreE10d2g/AvsAotModels319.cs').read_bytes()
    for path,code in changes.items():path.write_text(code,encoding='utf8')
    dest.write_bytes(content)


def prepare_managed_source(tree,target):
    """Reuse the exact pinned Foundation preparation without Android SDK or a native compiler."""
    import mobile_openutau311 as prior
    if target not in ('android','ios'):raise ValueError('mobile target required')
    legacy=prior.load('ou318_legacy',prior.ANDROID/'Prepare-OpenUtauMobile-E10d2g.py')
    legacy.prepare(tree,None,defer_native=True,managed_only=True)
    receipt=json.loads((tree/'avs-mobile-receipt.json').read_text())
    if receipt.get('commit')!=prior.CORE or receipt.get('native_state')!='PENDING':raise ValueError('Expected pinned pending source')
    if target=='ios':
        wl=tree/'OpenUtau.Core/Render/Worldline.cs';text=wl.read_text(encoding='utf8')
        text,count=re.subn(r'(DllImport\s*\(\s*)"avs_mobwl"',r'\g<1>"@rpath/avs_mobwl.framework/avs_mobwl"',text)
        if not count:raise ValueError('WORLDLINE iOS import conversion missing')
        wl.write_text(text,encoding='utf8')
    stage(tree)
    stage_models319(tree)


def write_host_project(tree,host,native,target):
    import mobile_openutau311 as prior
    host.mkdir(parents=True,exist_ok=True)
    project=host/'AvsOpenUtau.csproj'
    project.write_text(source_project(tree,native,target),encoding='utf8')
    (host/'Exports.cs').write_text(exports((prior.IOS/'AvsOpenUtau312Exports.cs').read_text(encoding='utf8'),tree),encoding='utf8')
    return project


def compile_entry(dotnet,project,log,env,*,probe=False):
    """Compile all three real managed assemblies, including the ABI entry assembly.
    No native library or target runtime pack is needed for this step. A successful
    process alone is not sufficient: check the actual managed assembly outputs.
    """
    check=project.parent.parent/'managed318-check'
    check.mkdir(exist_ok=False)
    output=check/'out';output.mkdir()
    # A plain managed project must not evaluate target-specific linker inputs
    # or share its obj directory with the subsequent NativeAOT publish.
    doc=ET.parse(project);root=doc.getroot()
    for pg in root.findall('PropertyGroup'):
        for x in list(pg):
            if x.tag in ('PublishAot','PublishAotUsingRuntimePack','NativeLib','IlcGenerateCompleteTypeMetadata','IlcGenerateStackTraceData'):pg.remove(x)
    for group in root.findall('ItemGroup'):
        for x in list(group):
            if x.tag in ('DirectPInvoke','NativeLibrary','LinkerArg','TrimmerRootAssembly'):group.remove(x)
    if probe:
        pg=root.find('PropertyGroup');ET.SubElement(pg,'OutputType').text='Exe';ET.SubElement(pg,'UseAppHost').text='false'
        (check/'ModelProbe319.cs').write_text('''using System;
public static class AvsModelProbe319 {
    public static int Main(string[] args) {
        if (args.Length != 1) return 2;
        AvsOpenUtau312Exports.RegisterBuiltinForHost();
        OpenUtau.Core.AvsMobileProject319.ManagedProbe(args[0]);
        return 0;
    }
}
''',encoding='utf8')
    managed=check/project.name;doc.write(managed,encoding='utf-8',xml_declaration=True)
    shutil.copy2(project.parent/'Exports.cs',check/'Exports.cs')
    with log.open('wb') as f:
        try:
            subprocess.run([dotnet,'build',str(managed),'-c','Release','-f','net10.0','-o',str(output),'-p:PublishAot=false','-p:PublishAotUsingRuntimePack=false','-p:EnableTrimAnalyzer=true','-p:EnableAotAnalyzer=true','-p:TrimmerSingleWarn=false'],cwd=check,env=env,stdout=f,stderr=subprocess.STDOUT,check=True,timeout=1800)
        except (OSError,subprocess.CalledProcessError,subprocess.TimeoutExpired) as e:
            f.flush()
            with log.open('rb') as r:r.seek(max(0,log.stat().st_size-16384));tail=r.read().decode('utf8',errors='replace')
            raise RuntimeError('OpenUtau entry managed compilation failed before native build:\n'+tail) from e
    import mobile_openutau311 as prior
    assembly=ET.parse(project).findtext('PropertyGroup/AssemblyName')
    if assembly not in ('libavs_openutau','AvsOpenUtau'):raise ValueError('Unexpected AOT entry name')
    results={}
    for name in ('OpenUtau.Core','OpenUtau.Plugin.Builtin',assembly):
        path=output/(name+'.dll');prior.plain(path)
        if not path.is_file() or path.stat().st_size<512:raise ValueError('Missing managed assembly '+name)
        # This validates a PE/CLI image header, not runtime or NativeAOT success.
        import struct
        with path.open('rb') as f:
            if f.read(2)!=b'MZ':raise ValueError('Managed PE header '+name)
            f.seek(60);offset=struct.unpack('<I',f.read(4))[0]
            if not 64<=offset<=path.stat().st_size-256:raise ValueError('Managed PE offset '+name)
            f.seek(offset);header=f.read(24)
            if header[:4]!=b'PE\0\0':raise ValueError('Managed PE signature '+name)
            length=struct.unpack_from('<H',header,20)[0];optional=f.read(length)
            magic=struct.unpack_from('<H',optional)[0] if len(optional)>=2 else 0
            start={0x10b:96,0x20b:112}.get(magic,0)
            if not start or len(optional)<start+15*8 or not all(struct.unpack_from('<II',optional,start+14*8)):raise ValueError('Missing CLI directory '+name)
        results[path.name]=prior.sha(path)
    if probe:
        # Actual JIT managed smoke test, no native/worldline invocation. Keep
        # the same log name so WSL and iOS diagnostics retain this output.
        with log.open('ab') as f:
            f.write(b'\n--- AVS managed model probe (no NativeAOT) ---\n');f.flush()
            try:
                result=subprocess.run([dotnet,str(output/(assembly+'.dll')),str(check/'private-root')],cwd=check,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=120,check=False)
                f.write(result.stdout)
                if result.returncode or b'AVS_OPENUTAU319_MANAGED_MODELS_OK' not in result.stdout.splitlines():raise RuntimeError('OpenUtau managed model probe failed: '+result.stdout[-8192:].decode('utf8',errors='replace'))
            except (OSError,subprocess.TimeoutExpired) as e:
                f.write(str(e).encode('utf8',errors='replace'));raise RuntimeError('OpenUtau managed model probe could not run') from e
    return results


def managed_diagnostic(target,dest):
    """Independent real compiler diagnostic, useful before NDK/Xcode setup.
    Outputs a log and receipt, never a usable AOT candidate or runtime receipt.
    """
    import mobile_openutau311 as prior
    dest=dest.absolute();dest.mkdir(parents=True,exist_ok=False);prior.plain(dest)
    record={'target':target,'coreCommit':prior.CORE,'status':'FAILED','runtimeVerified':False,'nativeCompiled':False}
    try:
        dotnet=shutil.which('dotnet')
        if not dotnet:raise RuntimeError('.NET 10 SDK missing')
        version=subprocess.check_output([dotnet,'--version'],text=True,timeout=60).strip()
        if not re.fullmatch(r'10\.0\.\d+(?:[-+][a-zA-Z0-9.-]+)?',version):raise RuntimeError('.NET 10 SDK required: '+version)
        record['sdk']=version
        with tempfile.TemporaryDirectory(prefix='avs-ou318-managed-') as td:
            work=pathlib.Path(td);tree=work/'source';prepare_managed_source(tree,target)
            native=tree/('avs-native/arm64-v8a/libavs_mobwl.so' if target=='android' else 'avs-native/avs_mobwl.framework/avs_mobwl')
            project=write_host_project(tree,work/'host',native,target)
            record['assemblies']=compile_entry(dotnet,project,dest/'managed.log',dict(os.environ),probe=True)
        record['status']='MANAGED_COMPILED_NOT_NATIVE_AOT'
    except Exception as e:
        record['error']=str(e)[-16384:];raise
    finally:(dest/'managed-diagnostic.json').write_text(json.dumps(record,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
    return record

if __name__=='__main__':
    cli=argparse.ArgumentParser(description='Real pinned OpenUtau managed compiler diagnostic (no NDK or Xcode required)')
    cli.add_argument('--managed-diagnostic',choices=('android','ios'),required=True)
    cli.add_argument('--out',type=pathlib.Path,required=True);args=cli.parse_args()
    print(json.dumps(managed_diagnostic(args.managed_diagnostic,args.out),indent=2))
