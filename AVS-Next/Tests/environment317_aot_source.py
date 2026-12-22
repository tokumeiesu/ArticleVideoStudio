"""SDK-free source staging tests; no claim of C# or AOT compilation."""
import pathlib, tempfile, sys, unittest, xml.etree.ElementTree as ET, subprocess, os
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'Tools'))
import openutau_aot317 as a
import mobile_openutau311 as prior
import ios_openutau312 as ios
import android_openutau313 as android
# Minimal anchor fixture matching the actual pinned DocManager API, not upstream source.
REG='''public void Initialize() { SearchAllPlugins(); SearchAllLegacyPlugins(); }
public void SearchAllLegacyPlugins() { Plugins = PluginLoader.LoadAll(path); }
public void SearchAllPlugins() {
Assembly.LoadFile(file); Assembly.Load("OpenUtau.Plugin.Builtin"); PhonemizerFactory.Get(type);
PhonemizerFactories = factories.DistinctBy(factory => factory.type).OrderBy(factory => factory.tag).ToArray();
}
#region Command Queue
void Unchanged() {}
'''
PROJ='<Project Sdk="Microsoft.NET.Sdk"><PropertyGroup><TargetFrameworks>net9.0</TargetFrameworks></PropertyGroup><ItemGroup><PackageReference Include="Microsoft.ML.OnnxRuntime" Version="1.16.0"/><PackageReference Include="Microsoft.Maui.Essentials" Version="9.0.30"/><PackageReference Include="YamlDotNet" Version="15.1.2"/></ItemGroup></Project>'
class Test(unittest.TestCase):
    def setUp(self):
        td=tempfile.TemporaryDirectory();self.addCleanup(td.cleanup);self.root=pathlib.Path(td.name);self.core=self.root/'OpenUtau.Core';self.builtin=self.root/'OpenUtau.Plugin.Builtin';self.core.mkdir();self.builtin.mkdir()
        self.legacy=prior.load('legacy317',prior.ANDROID/'Prepare-OpenUtauMobile-E10d2g.py');self.legacy_ios=prior.load('legacyios317',prior.IOS/'Prepare-OpenUtauIos384.py')
        for n in ('AvsMobileJob311.cs','AvsMobileInterop311.cs'):(self.core/n).write_bytes((prior.ANDROID/'MobileCoreE10d2g'/n).read_bytes())
        (self.core/'DocManager.cs').write_text(REG)
        (self.core/'Api').mkdir();(self.core/'Api/PhonemizerFactory.cs').write_text('var phonemizer = Activator.CreateInstance(type) as Phonemizer; var attr = type.GetCustomAttribute<PhonemizerAttribute>();')
        for n in ('JapaneseVCVPhonemizer','JapaneseCVVCPhonemizer','JapanesePresampPhonemizer'):(self.builtin/(n+'.cs')).write_text('namespace OpenUtau.Plugin.Builtin { public class '+n+' : Phonemizer {} }')
    def projects(self,kind):
        f=self.legacy.project if kind=='android' else self.legacy_ios.project_ios
        for p in (self.core,self.builtin):(p/(p.name+'.csproj')).write_text(f(PROJ,p==self.core))
    def test_android_source_staging(self):
        self.projects('android');a.stage(self.root);self.assert_staged()
    def test_ios_source_staging(self):
        self.projects('ios');a.stage(self.root);self.assert_staged()
    def assert_staged(self):
        doc=(self.core/'DocManager.cs').read_text();self.assertNotIn('Assembly.Load',doc);self.assertNotIn('PluginLoader.LoadAll',doc);self.assertIn('AvsMobileJob311.BuiltinTypes()',doc);self.assertNotIn('GetExportedTypes()',doc);self.assertIn('PhonemizerFactory.Get(type)',doc);self.assertIn('void Unchanged()',doc);self.assertIn('SearchAllPlugins(); SearchAllLegacyPlugins();',doc)
        job=(self.core/'AvsMobileJob311.cs').read_text();self.assertNotIn('Assembly.Load(',job);self.assertIn('Builtin assembly was not registered',job);self.assertIn('CreateBuiltin(Type type)',job);self.assertNotIn('Activator.CreateInstance',(self.core/'Api/PhonemizerFactory.cs').read_text())
        self.assertNotIn('[UnmanagedCallersOnly', (self.core/'AvsMobileInterop311.cs').read_text())
        for p in (self.core,self.builtin):
            x=ET.parse(p/(p.name+'.csproj'));self.assertEqual(x.findtext('PropertyGroup/TargetFramework'),'net10.0');self.assertNotIn('Microsoft.Maui.Essentials',ET.tostring(x.getroot(),encoding='unicode'))
    def test_drift_transaction(self):
        self.projects('android');p=self.core/'DocManager.cs';p.write_text(REG.replace('Assembly.LoadFile(file)','Different()'));old={f:f.read_bytes() for f in self.root.rglob('*') if f.is_file()}
        with self.assertRaises(ValueError):a.stage(self.root)
        self.assertEqual(old,{f:f.read_bytes() for f in old})
    def test_registry_keeps_real_factory_and_order(self):
        t=a.patch_registry(REG);self.assertIn('DistinctBy(factory => factory.type)',t);self.assertIn('OrderBy(factory => factory.tag)',t);self.assertIn('Plugins = new Plugin[0]',t)
    def test_missing_builtin_does_not_load(self):
        t=a.patch_job((self.core/'AvsMobileJob311.cs').read_text());self.assertNotIn('Assembly.Load(',t);self.assertIn('throw new InvalidOperationException',t)
    def test_abi_entry_only(self):
        t=a.patch_interop((self.core/'AvsMobileInterop311.cs').read_text());self.assertIn('public static int CallManaged',t);self.assertNotIn('UnmanagedCallersOnly',t);exports=(prior.IOS/'AvsOpenUtau312Exports.cs').read_text();self.assertEqual(exports.count('[UnmanagedCallersOnly'),3)
    def test_explicit_builtin_constructors(self):
        original=(prior.IOS/'AvsOpenUtau312Exports.cs').read_text();t=a.exports(original,self.root)
        for n in ('JapaneseVCVPhonemizer','JapaneseCVVCPhonemizer','JapanesePresampPhonemizer'):
            self.assertIn('new OpenUtau.Plugin.Builtin.'+n+'()',t)
        self.assertIn('new OpenUtau.Core.DefaultPhonemizer()',t);self.assertNotIn('new OpenUtau.Plugin.Builtin.JapaneseCVPhonemizer()',t)
        (self.builtin/'JapaneseCVPhonemizer.cs').write_text('namespace OpenUtau.Plugin.Builtin { public class JapaneseCVPhonemizer : Phonemizer {} }')
        self.assertIn('new OpenUtau.Plugin.Builtin.JapaneseCVPhonemizer()',a.exports(original,self.root))
        (self.builtin/'JapaneseVCVPhonemizer.cs').write_text('wrong');self.assertRaises(ValueError,a.exports,original,self.root)
    def test_factory_drift_refused(self):
        self.assertRaises(ValueError,a.patch_factory,'different implementation')
    def test_projects_direct_link(self):
        for target in ('android','ios'):
            p=ET.fromstring(a.source_project(self.root,self.root/'lib',target));self.assertEqual(len(p.findall('ItemGroup/ProjectReference')),2);self.assertEqual(p.findall('ItemGroup/Reference'),[]);self.assertEqual(p.findtext('PropertyGroup/PublishAot'),'true');self.assertEqual(p.findtext('PropertyGroup/TrimmerSingleWarn'),'false');self.assertEqual(p.find('ItemGroup/NativeLibrary').get('Include'),str(self.root/'lib'));self.assertEqual(p.find('ItemGroup/DirectPInvoke').get('Include'),'avs_mobwl' if target=='android' else '@rpath/avs_mobwl.framework/avs_mobwl');self.assertEqual(p.findtext('PropertyGroup/AssemblyName'),'libavs_openutau' if target=='android' else 'AvsOpenUtau')
    def test_real_subprocess_compile_stage_success(self):
        # executable fixture records args; NOT a compiler.
        p=self.root/'fixture-dotnet';p.write_text('#!/bin/sh\nprintf "%s\\n" "$@"\n');p.chmod(0o755);log=self.root/'log';a.compile_managed(str(p),self.builtin/'x.csproj',log,dict(os.environ));t=log.read_text();self.assertIn('build\n',t);self.assertIn('-p:PublishAot=false',t);self.assertIn('-p:EnableAotAnalyzer=true',t)
    def test_real_subprocess_compile_failure_keeps_diagnostic(self):
        p=self.root/'fixture-dotnet';p.write_text('#!/bin/sh\necho CS0000 fixture-error\nexit 1\n');p.chmod(0o755);log=self.root/'log';self.assertRaisesRegex(RuntimeError,'fixture-error',a.compile_managed,str(p),self.builtin/'x.csproj',log,dict(os.environ));self.assertIn('fixture-error',log.read_text())
    def test_ios_source_only_and_android_stage_wiring(self):
        self.assertIn('source_only=True',(ROOT/'Tools/ios_openutau312.py').read_text());self.assertIn('if not source_only:build_managed',(prior.IOS/'Prepare-OpenUtauIos384.py').read_text());self.assertIn('aot317.prepare_managed_source(tree',(ROOT/'Tools/android_openutau313.py').read_text());self.assertIn('aot317.compile_entry',(ROOT/'Tools/ios_openutau312.py').read_text());self.assertIn('aot317.compile_entry',(ROOT/'Tools/android_openutau313.py').read_text())
    def test_cache_invalidated_and_source_isolation(self):
        import openutau_cache316 as c
        self.assertIn('Tools/openutau_aot317.py',c.source_files());self.assertIn("'openutau_aot317'",(ROOT/'Tools/build.py').read_text())
if __name__=='__main__':unittest.main(verbosity=2)
