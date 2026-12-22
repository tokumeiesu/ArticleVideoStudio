"""Source-stage and subprocess admission tests. Not a C# compiler or a synth."""
import pathlib, sys, tempfile, unittest, os, subprocess, xml.etree.ElementTree as ET
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'Tools'))
import openutau_aot317 as a
import mobile_openutau311 as prior
import environment318_managed_gate as gate
SINGLE='public abstract class SingletonBase<T> where T : class { static Lazy<T> inst = new Lazy<T>(() => (T)Activator.CreateInstance(typeof(T), true), isThreadSafe: true); }'
# Small anchor fixtures based on the fixed upstream source. No claim of real compilation.
def settings(kind):
    name='SerializablePreferences' if kind=='preferences' else 'SerializableNotePresets'
    path='PrefsFilePath' if kind=='preferences' else 'NotePresetsFilePath'
    return f'''File.WriteAllText(PathManager.Inst.{path}, JsonConvert.SerializeObject(Default, Formatting.Indented), Encoding.UTF8);
Default = JsonConvert.DeserializeObject<{name}>(\n File.ReadAllText(PathManager.Inst.{path}, Encoding.UTF8));\n'''+('public PortamentoPreset (string name, int length, int start) {}\npublic VibratoPreset(string name, float length, float period, float depth, float fadein, float fadeout, float shift, float drift, float volLink) {}' if kind=='presets' else '')
class Models(unittest.TestCase):
    def setUp(self):
        td=tempfile.TemporaryDirectory();self.addCleanup(td.cleanup);self.root=pathlib.Path(td.name)
        self.core=self.root/'OpenUtau.Core';self.util=self.core/'Util';self.util.mkdir(parents=True)
        (self.util/'SingletonBase.cs').write_text(SINGLE);(self.util/'Preferences.cs').write_text(settings('preferences'));(self.util/'NotePresets.cs').write_text(settings('presets'))
        self.host=self.core/'AvsMobileCoreHostE10d2g.cs';self.host.write_bytes((prior.ANDROID/'MobileCoreE10d2g'/self.host.name).read_bytes())
    def test_stage_models_keeps_renderer_and_validation(self):
        old=self.host.read_text();a.stage_models319(self.root);new=self.host.read_text()
        self.assertEqual(old.replace('Yaml.DefaultDeserializer.Deserialize<UProject>(File.ReadAllText(score,Encoding.UTF8))','AvsMobileProject319.Parse(File.ReadAllText(score,Encoding.UTF8))'),new)
        self.assertIn('project.AfterLoad()',new);self.assertIn('AvsCoreRenderR128.RenderAsync',new)
        self.assertEqual((self.core/'AvsAotModels319.cs').read_bytes(),(prior.ANDROID/'MobileCoreE10d2g/AvsAotModels319.cs').read_bytes())
    def test_singleton_annotation_preserves_private_creation(self):
        out=a.patch_singleton319(SINGLE);self.assertIn('DynamicallyAccessedMemberTypes.NonPublicConstructors',out);self.assertIn('Activator.CreateInstance(typeof(T), true)',out)
        self.assertIn('isThreadSafe: true',out)
    def test_settings_contract(self):
        for kind,model in [('preferences','PreferencesModel'),('presets','NotePresetsModel')]:
            t=a.patch_preferences319(settings(kind),kind);self.assertNotIn('JsonConvert.',t);self.assertEqual(t.count('AvsCoreJson319.Default.'+model),2)
            if kind=='presets':
                self.assertIn('public PortamentoPreset() { }',t);self.assertIn('public VibratoPreset() { }',t);self.assertIn('if (Default == null) Reset();',t)
    def test_stage_drift_no_partial_model_mutation(self):
        p=self.util/'NotePresets.cs';p.write_text('different');before={p:p.read_bytes() for p in self.core.rglob('*.cs')}
        with self.assertRaises(ValueError):a.stage_models319(self.root)
        self.assertEqual(before,{p:p.read_bytes() for p in self.core.rglob('*.cs')})
    def test_framework_json_package(self):
        xml='<Project><PropertyGroup><TargetFramework>net10.0-android</TargetFramework></PropertyGroup><ItemGroup><PackageReference Include="System.Text.Json" Version="9.0.2"/><PackageReference Include="YamlDotNet" Version="15.1.2"/></ItemGroup></Project>'
        t=a.neutral_project(xml,False);self.assertNotIn('System.Text.Json',t);self.assertIn('YamlDotNet',t)
    def test_real_managed_probe_wiring_and_preserved_source(self):
        t=(prior.ANDROID/'MobileCoreE10d2g/AvsAotModels319.cs').read_text();self.assertIn('JsonSourceGenerationOptions(IncludeFields=true',t);self.assertIn('PlaybackDeviceIndex=null',t);self.assertIn('new UExpression("vol")',t);self.assertIn('new PitchPoint(x,y,PitchPointShape.l)',t);self.assertIn('AvsMobileScore311.CoreScore(',t);self.assertIn('part.notes.Add(n)',t)
        for f in ('android_openutau313.py','ios_openutau312.py'):
            s=(ROOT/'Tools'/f).read_text();self.assertRegex(s,r'compile_entry\([^\n]+probe=True\)')
        self.assertIn('stage_models319(tree)',(ROOT/'Tools/openutau_aot317.py').read_text());self.assertIn('def source_files', (ROOT/'Tools/openutau_cache316.py').read_text())
    def test_cache_includes_new_actual_source(self):
        import openutau_cache316 as c
        self.assertIn('Adapters/Android/BuildSupport/MobileCoreE10d2g/AvsAotModels319.cs',c.source_files())
class Probe(unittest.TestCase):
    def run_fixture(self,mode):
        # Real subprocess with mock PE/CLI headers, not a C# compile.
        obj=gate.Gate();obj.setUp();self.addCleanup(obj.doCleanups);f=pathlib.Path(obj.fixture());src=f.read_text();entry='args=sys.argv[1:];'
        assert entry in src
        code='''args=sys.argv[1:]
if args[0]!='build':
    assert args[0].endswith('libavs_openutau.dll') and args[1].endswith('private-root')
    print('''+repr('AVS_OPENUTAU319_MANAGED_MODELS_OK' if mode=='pass' else 'fixture model error')+''')
    sys.exit('''+('1' if mode=='failure' else '0')+''')
assert (pathlib.Path(args[1]).parent/'ModelProbe319.cs').is_file()
assert '<OutputType>Exe</OutputType>' in pathlib.Path(args[1]).read_text()
args=sys.argv[1:];'''
        f.write_text(src.replace(entry,code,1));return obj,f
    def test_probe_success_marker_and_log(self):
        o,f=self.run_fixture('pass');r=a.compile_entry(str(f),o.project,o.log,dict(os.environ),probe=True);self.assertEqual(len(r),3);self.assertIn('AVS_OPENUTAU319_MANAGED_MODELS_OK',o.log.read_text());self.assertIn('no NativeAOT',o.log.read_text())
    def test_probe_missing_marker_rejected(self):
        o,f=self.run_fixture('missing');self.assertRaisesRegex(RuntimeError,'model probe failed',a.compile_entry,str(f),o.project,o.log,dict(os.environ),probe=True)
    def test_probe_exit_failure_rejected(self):
        o,f=self.run_fixture('failure');self.assertRaisesRegex(RuntimeError,'model probe failed',a.compile_entry,str(f),o.project,o.log,dict(os.environ),probe=True);self.assertIn('fixture model error',o.log.read_text())
if __name__=='__main__':unittest.main(verbosity=2)
