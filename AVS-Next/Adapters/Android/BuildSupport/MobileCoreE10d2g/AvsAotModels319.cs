// NativeAOT-safe reader of AVS's own fixed JSON/USTX derivative. It is not a
// general USTX reader, and it does not replace the official Core renderer.
using System;
using System.IO;
using System.Linq;
using System.Collections.Generic;
using System.Text.Json;
using System.Text.Json.Serialization;
using OpenUtau.Core.Ustx;
using OpenUtau.Core.Util;

namespace OpenUtau.Core {
    public static class AvsMobileProject319 {
        static void Require(bool ok) { if (!ok) throw new InvalidDataException("Invalid AVS generated score"); }
        static void Fields(JsonElement e, params string[] keys) {
            Require(e.ValueKind == JsonValueKind.Object);
            var names = e.EnumerateObject().Select(p => p.Name).ToArray();
            Require(names.Length == keys.Length && names.ToHashSet(StringComparer.Ordinal).SetEquals(keys));
        }
        static JsonElement One(JsonElement e) { Require(e.ValueKind == JsonValueKind.Array && e.GetArrayLength() == 1); return e[0]; }
        static void Empty(JsonElement e) { Require(e.ValueKind == JsonValueKind.Array && e.GetArrayLength() == 0); }
        static string Str(JsonElement e, string key, int limit) {
            var s = e.GetProperty(key).GetString();
            if (string.IsNullOrEmpty(s) || s.Length > limit || s.Any(char.IsControl)) throw new InvalidDataException("Invalid score string " + key);
            return s;
        }
        static int Int(JsonElement e,string key,int min,int max) { int v=e.GetProperty(key).GetInt32();Require(v>=min&&v<=max);return v; }
        static float Float(JsonElement e,string key,float min,float max) { float v=e.GetProperty(key).GetSingle();Require(float.IsFinite(v)&&v>=min&&v<=max);return v; }
        // Called only by the managed compiler diagnostic (not by the native ABI).
        // Test actual pinned model constructors and the actual AVS score producer.
        public static void ManagedProbe(string root) {
            Directory.CreateDirectory(root);
            Environment.SetEnvironmentVariable("AVS_MOBILE_OPENUTAU_ROOT",root);
            System.Text.Encoding.RegisterProvider(System.Text.CodePagesEncodingProvider.Instance);
            Require(Convert.ToHexString(System.Security.Cryptography.SHA256.HashData(System.Text.Encoding.UTF8.GetBytes("abc")))=="BA7816BF8F01CFEA414140DE5DAE2223B00361A396177A9CB410FF61F20015AD");
            var prefs=new Preferences.SerializablePreferences { PlaybackDeviceIndex=7, AdditionalSingerPath="", NumRenderThreads=2 };
            var encoded=JsonSerializer.Serialize(prefs,AvsCoreJson319.Default.PreferencesModel);
            var decoded=JsonSerializer.Deserialize(encoded,AvsCoreJson319.Default.PreferencesModel);
            Require(decoded!=null && decoded.PlaybackDeviceIndex==7 && decoded.NumRenderThreads==2);
            prefs.PlaybackDeviceIndex=null;
            var nullRound=JsonSerializer.Deserialize(JsonSerializer.Serialize(prefs,AvsCoreJson319.Default.PreferencesModel),AvsCoreJson319.Default.PreferencesModel);
            Require(nullRound!=null && nullRound.PlaybackDeviceIndex==null);
            var presets=new NotePresets.SerializableNotePresets();
            var round=JsonSerializer.Deserialize(JsonSerializer.Serialize(presets,AvsCoreJson319.Default.NotePresetsModel),AvsCoreJson319.Default.NotePresetsModel);
            Require(round!=null && round.DefaultPortamento.PortamentoLength==80 && round.DefaultVibrato.VibratoPeriod==175);
            var plan=new[]{new AvsMobileScore311.Segment(120,60,"あ",90),new AvsMobileScore311.Segment(35,60,"R",0),new AvsMobileScore311.Segment(240,63,"い",100)};
            var opt=AvsMobileScore311.Options(false,"0:0,50:30,100:0",20,5.5,50);
            string score=AvsMobileScore311.CoreScore(plan,"avs-test",opt,Array.Empty<AvsMobileScore311.NoteOverride>());
            var project=Parse(score);
            var part=project.voiceParts!.Single();var notes=part.notes.ToArray();
            Require(project.tracks.Single().singer=="avs-test" && notes.Length==2 && notes[0].position==0 && notes[1].position==155 && notes[1].tone==63 && part.duration==875);
            Require(notes[0].pitch.data.Count==4 && notes[0].pitch.data[2].Y==3 && notes[0].phonemeExpressions.Single().value==90 && notes[1].vibrato.depth==20);
            // Test duplicate and unexpected fields with the very same parser.
            try { Parse(score.Replace("\"resolution\":480", "\"resolution\":480,\"resolution\":480")); }
            catch(InvalidDataException) { Console.WriteLine("AVS_OPENUTAU319_MANAGED_MODELS_OK");return; }
            throw new InvalidDataException("Duplicate generated score field admitted");
        }

        internal static UProject Parse(string text) {
            // The only caller supplies CoreScore output from a private job directory.
            using var doc=JsonDocument.Parse(text,new JsonDocumentOptions{MaxDepth=12});
            var r=doc.RootElement;
            Fields(r,"name","ustx_version","resolution","expressions","time_signatures","tempos","tracks","voice_parts","wave_parts");
            var version=new Version(Str(r,"ustx_version",16));
            Require(version==global::OpenUtau.Core.Format.Ustx.kUstxVersion && Int(r,"resolution",480,480)==480);
            Fields(r.GetProperty("expressions"));Empty(r.GetProperty("wave_parts"));
            var ts=One(r.GetProperty("time_signatures"));Fields(ts,"bar_position","beat_per_bar","beat_unit");
            Require(Int(ts,"bar_position",0,0)==0 && Int(ts,"beat_per_bar",4,4)==4 && Int(ts,"beat_unit",4,4)==4);
            var tempo=One(r.GetProperty("tempos"));Fields(tempo,"position","bpm");
            Require(Int(tempo,"position",0,0)==0 && Float(tempo,"bpm",120,120)==120);
            var t=One(r.GetProperty("tracks"));Fields(t,"singer","phonemizer","track_name","mute","solo","volume","pan");
            var track=new UTrack(Str(t,"track_name",128)) { singer=Str(t,"singer",1024), phonemizer=Str(t,"phonemizer",256), Mute=t.GetProperty("mute").GetBoolean(), Solo=t.GetProperty("solo").GetBoolean(), Volume=Float(t,"volume",0,0), Pan=Float(t,"pan",0,0) };
            Require(!track.Mute&&!track.Solo);
            var p=One(r.GetProperty("voice_parts"));Fields(p,"name","track_no","position","notes","duration","curves");Empty(p.GetProperty("curves"));
            var part=new UVoicePart {name=Str(p,"name",128),trackNo=Int(p,"track_no",0,0),position=Int(p,"position",0,0),duration=Int(p,"duration",490,29280)};
            var notes=p.GetProperty("notes");Require(notes.ValueKind==JsonValueKind.Array && notes.GetArrayLength() is >=1 and <=128);
            int end=0;
            foreach(var e in notes.EnumerateArray()) {
                Fields(e,"position","duration","tone","lyric","pitch","vibrato","phoneme_expressions","phoneme_overrides");
                var n=UNote.Create();n.position=Int(e,"position",0,28800);n.duration=Int(e,"duration",10,7680);n.tone=Int(e,"tone",24,96);n.lyric=Str(e,"lyric",32);
                Require(n.position>=end && n.lyric!="R" && n.lyric==n.lyric.Trim());end=checked(n.position+n.duration);Require(end<=28800 && end+480<=part.duration);
                var pitch=e.GetProperty("pitch");Fields(pitch,"data","snap_first");Require(!pitch.GetProperty("snap_first").GetBoolean());n.pitch.snapFirst=false;
                var points=pitch.GetProperty("data");Require(points.ValueKind==JsonValueKind.Array && points.GetArrayLength() is >=3 and <=17);
                float last=float.NegativeInfinity;foreach(var point in points.EnumerateArray()) {
                    Fields(point,"x","y","shape");float x=Float(point,"x",-40,8000),y=Float(point,"y",-20,20);
                    Require(x>last && Str(point,"shape",1)=="l");last=x;n.pitch.data.Add(new PitchPoint(x,y,PitchPointShape.l));
                }
                Require(n.pitch.data[0].X==-40 && n.pitch.data[1].X==0 && Math.Abs(last-n.duration*1000f/960)<0.01f);
                var v=e.GetProperty("vibrato");Fields(v,"length","period","depth","in","out","shift","drift","vol_link");
                n.vibrato.length=Float(v,"length",0,100);n.vibrato.period=Float(v,"period",125,334);n.vibrato.depth=Float(v,"depth",5,100);
                n.vibrato.@in=Float(v,"in",10,10);n.vibrato.@out=Float(v,"out",10,10);n.vibrato.shift=Float(v,"shift",0,0);n.vibrato.drift=Float(v,"drift",0,0);n.vibrato.volLink=Float(v,"vol_link",0,0);
                var exp=One(e.GetProperty("phoneme_expressions"));Fields(exp,"index","abbr","value");Require(Str(exp,"abbr",3)=="vol");
                n.phonemeExpressions.Add(new UExpression("vol") { index=Int(exp,"index",0,0),value=Float(exp,"value",1,100) });
                Empty(e.GetProperty("phoneme_overrides"));Require(part.notes.Add(n));
            }
            // Use Core's constructors, standard project defaults and existing
            // AfterLoad/Validate/Phonemizer/Worldline pipeline in the old host.
            return new UProject {name=Str(r,"name",128),ustxVersion=version,resolution=480,tracks=new List<UTrack>{track},voiceParts=new List<UVoicePart>{part},waveParts=new List<UWavePart>()};
        }
    }
}

namespace OpenUtau.Core.Util {
    // The old private Core preference and preset fields stay in their original
    // types. The generated serializers avoid reflection over Nullable<int> etc.
    [JsonSourceGenerationOptions(IncludeFields=true,WriteIndented=true,PropertyNameCaseInsensitive=true,GenerationMode=JsonSourceGenerationMode.Metadata)]
    [JsonSerializable(typeof(Preferences.SerializablePreferences),TypeInfoPropertyName="PreferencesModel")]
    [JsonSerializable(typeof(NotePresets.SerializableNotePresets),TypeInfoPropertyName="NotePresetsModel")]
    internal partial class AvsCoreJson319 : JsonSerializerContext { }
}
