// Compiles inside the reviewed, isolated OpenUtau.Core 0.1.565 checkout.
using System;
using System.Collections.Concurrent;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Text;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;
using OpenUtau.Classic;
using OpenUtau.Core.Format;
using OpenUtau.Core.Render;
using OpenUtau.Core.Ustx;
using OpenUtau.Core.Util;
namespace OpenUtau.Core {
    public static class AvsHeadlessR128a {
        // Phonemizer completion and render progress must execute on the owning thread.
        sealed class Pump : SynchronizationContext {
            readonly BlockingCollection<Action> queue = new();
            public override void Post(SendOrPostCallback d, object? state) => queue.Add(() => d(state));
            public void Step() { if(queue.TryTake(out var action, 25)) action(); }
        }
        public static void Run(string data, string score, string output) {
            // One private session per process; batch jobs reuse initialization.
            data=Path.GetFullPath(data);
            if(Environment.GetEnvironmentVariable("AVS_OPENUTAU_PRIVATE_ROOT")!=data || PathManager.Inst.DataPath!=data)
                throw new InvalidOperationException("Private OpenUtau path override missing");
            var pump=new Pump(); SynchronizationContext.SetSynchronizationContext(pump);
            var doc=DocManager.Inst;
            doc.PostOnUIThread=a=>pump.Post(_=>a(),null);
            // No user plugins, external tools or arbitrary preferences in the private directory.
            Preferences.Default.PreRender=false;
            Preferences.Default.NumRenderThreads=Math.Max(1,Math.Min(8,Environment.ProcessorCount-1));
            Preferences.Default.AdditionalSingerPath=string.Empty;
            Preferences.Default.DefaultRenderer=string.Empty;
            doc.Initialize(Thread.CurrentThread,TaskScheduler.FromCurrentSynchronizationContext());
            ToolsManager.Inst.Initialize(); SingerManager.Inst.Initialize();
            if(score=="--list") {
                var result=JsonSerializer.Serialize(new { singers=SingerManager.Inst.Singers.Values.Where(s=>s.Found&&s.SingerType==USingerType.Classic).Select(s=>new {id=s.Id,name=s.Name}).ToArray(),phonemizers=doc.PhonemizerFactories.Select(f=>f.type.FullName).ToArray() });
                using var f=new FileStream(output,FileMode.CreateNew); using var w=new StreamWriter(f);w.Write(result);return;
            }
            if(score=="--batch595") {
                // The Python worker creates this bounded manifest and all private output directories.
                if(new FileInfo(output).Length>1024*1024)throw new InvalidDataException("Batch manifest size");
                var jobs=JsonSerializer.Deserialize<string[][]>(File.ReadAllText(output,Encoding.UTF8));
                if(jobs==null||jobs.Length<1||jobs.Length>1024)throw new InvalidDataException("Batch size");
                foreach(var job in jobs) {
                    if(job==null||job.Length!=2||!Path.IsPathRooted(job[0])||!Path.IsPathRooted(job[1]))throw new InvalidDataException("Batch job paths");
                    RenderOne(doc,pump,job[0],job[1]);
                }
                return;
            }
            RenderOne(doc,pump,score,output);
        }
        private static void RenderOne(DocManager doc,Pump pump,string score,string output) {
            // Input is the private derivative produced by MidiR128a, not arbitrary user USTX.
            if(new FileInfo(score).Length>8*1024*1024)throw new InvalidDataException("Score size limit");
            var project=Yaml.DefaultDeserializer.Deserialize<UProject>(File.ReadAllText(score,Encoding.UTF8));
            if(project.ustxVersion!=OpenUtau.Core.Format.Ustx.kUstxVersion||project.resolution!=480||project.tracks.Count!=1||project.voiceParts?.Count!=1||project.waveParts?.Count!=0)throw new InvalidDataException("Unsupported derivative");
            var track=project.tracks[0]; var singerId=track.singer; var phonemizerName=track.phonemizer;
            if(!SingerManager.Inst.Singers.TryGetValue(singerId,out var singer)||!singer.Found||singer.SingerType!=USingerType.Classic)throw new InvalidDataException("Classic singer not found: "+singerId);
            if(!doc.PhonemizerFactories.Any(f=>f.type.FullName==phonemizerName))throw new InvalidDataException("Phonemizer not found: "+phonemizerName);
            track.RendererSettings.renderer=Renderers.WORLDLINER;
            OpenUtau.Core.Format.Ustx.AddDefaultExpressions(project);project.FilePath=score;project.AfterLoad();
            if(track.Singer?.Id!=singerId||track.Phonemizer.GetType().FullName!=phonemizerName)throw new InvalidDataException("Silent singer/phonemizer fallback rejected");
            doc.ExecuteCmd(new LoadProjectNotification(project));project.ValidateFull();
            var part=(UVoicePart)project.parts[0];var timer=Stopwatch.StartNew();
            while(!part.PhonemesUpToDate){if(timer.Elapsed>TimeSpan.FromMinutes(2))throw new TimeoutException("Phonemization timeout");pump.Step();}
            if(part.renderPhrases.Count==0||part.notes.Any(n=>n.Error||n.OverlapError))throw new InvalidDataException("Phonemization produced errors or no render phrases");
            var task=AvsCoreRenderR128.RenderAsync(project,output,CancellationToken.None);
            while(!task.IsCompleted)pump.Step();task.GetAwaiter().GetResult();
        }
    }
}
