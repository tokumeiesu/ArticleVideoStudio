// Compiled inside the pinned OpenUtau Mobile Core, with its own legacy Worldline ABI.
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
    public static class AvsMobileCoreHostE10d2g {
        sealed class Pump : SynchronizationContext {
            readonly BlockingCollection<Action> queue = new();
            public override void Post(SendOrPostCallback d, object? state) => queue.Add(() => d(state));
            public void Step() { if(queue.TryTake(out var action, 25)) action(); }
        }
        static readonly BlockingCollection<Action> Jobs=new();
        static readonly object Gate=new();
        static TaskCompletionSource<bool>? initialized;
        static string? privateRoot;
        static Pump? pump;
        static Exception? fatal;
        static Task Start(string root){
            root=Path.GetFullPath(root);
            lock(Gate){
                if(initialized!=null){if(privateRoot!=root)throw new InvalidOperationException("OpenUtau root changed");return initialized.Task;}
                privateRoot=root;var ready=new TaskCompletionSource<bool>(TaskCreationOptions.RunContinuationsAsynchronously);initialized=ready;
                new Thread(()=>{
                    try {
                        Directory.CreateDirectory(root);
                        Environment.SetEnvironmentVariable("AVS_MOBILE_OPENUTAU_ROOT",root);
                        Encoding.RegisterProvider(CodePagesEncodingProvider.Instance);
                        var owner=new Pump();pump=owner;SynchronizationContext.SetSynchronizationContext(owner);
                        var doc=DocManager.Inst;doc.PostOnUIThread=a=>owner.Post(_=>a(),null);
                        Preferences.Default.PreRender=false;Preferences.Default.NumRenderThreads=Math.Max(1,Math.Min(4,Environment.ProcessorCount/2));Preferences.Default.AdditionalSingerPath=string.Empty;Preferences.Default.DefaultRenderer=string.Empty;
                        doc.Initialize(Thread.CurrentThread,TaskScheduler.FromCurrentSynchronizationContext());ToolsManager.Inst.Initialize();SingerManager.Inst.Initialize();
                        ready.TrySetResult(true);
                        while(true){if(Jobs.TryTake(out var job,25))job();else owner.Step();}
                    }catch(Exception ex){lock(Gate){fatal=ex;ready.TrySetException(ex);while(Jobs.TryTake(out var job))job();}}
                }){IsBackground=true,Name="AVS OpenUtau Core owner"}.Start();return ready.Task;
            }
        }
        static async Task<T> Invoke<T>(string root,Func<T> action,CancellationToken token){
            await Start(root).ConfigureAwait(false);token.ThrowIfCancellationRequested();
            var tcs=new TaskCompletionSource<T>(TaskCreationOptions.RunContinuationsAsynchronously);
            lock(Gate){if(fatal!=null)throw new InvalidOperationException("Core owner failed",fatal);Jobs.Add(()=>{try{if(fatal!=null)throw new InvalidOperationException("Core owner failed",fatal);token.ThrowIfCancellationRequested();tcs.TrySetResult(action());}catch(OperationCanceledException){tcs.TrySetCanceled(token);}catch(Exception ex){tcs.TrySetException(ex);}});}
            return await tcs.Task.ConfigureAwait(false);
        }
        public static Task<string> ListAsync(string root,CancellationToken token)=>Invoke(root,()=>{
            SingerManager.Inst.SearchAllSingers();
            using var buffer=new MemoryStream();using(var json=new Utf8JsonWriter(buffer)){
                json.WriteStartObject();json.WriteStartArray("singers");foreach(var singer in SingerManager.Inst.Singers.Values.Where(s=>s.Found&&s.SingerType==USingerType.Classic)){json.WriteStartObject();json.WriteString("id",singer.Id);json.WriteString("name",singer.Name);json.WriteEndObject();}json.WriteEndArray();
                json.WriteStartArray("phonemizers");foreach(var f in DocManager.Inst.PhonemizerFactories.Where(f=>f!=null)){json.WriteStartObject();json.WriteString("id",f.type.FullName);json.WriteString("tag",f.tag);json.WriteString("name",f.name);json.WriteEndObject();}json.WriteEndArray();json.WriteEndObject();}return Encoding.UTF8.GetString(buffer.ToArray());
        },token);
        public static Task<bool> RenderAsync(string root,string score,string output,CancellationToken token)=>Invoke(root,()=>{
            if(new FileInfo(score).Length>8*1024*1024)throw new InvalidDataException("Score size limit");
            var project=Yaml.DefaultDeserializer.Deserialize<UProject>(File.ReadAllText(score,Encoding.UTF8));
            if(project.ustxVersion!=global::OpenUtau.Core.Format.Ustx.kUstxVersion||project.resolution!=480||project.tracks.Count!=1||project.voiceParts?.Count!=1||project.waveParts?.Count!=0)throw new InvalidDataException("Unsupported AVS derivative");
            var track=project.tracks[0];var singerId=track.singer;var phonemizerName=track.phonemizer;
            if(!SingerManager.Inst.Singers.TryGetValue(singerId,out var singer)||!singer.Found||singer.SingerType!=USingerType.Classic)throw new InvalidDataException("Classic singer missing");
            var doc=DocManager.Inst;if(!doc.PhonemizerFactories.Any(f=>f!=null&&f.type.FullName==phonemizerName))throw new InvalidDataException("Phonemizer missing");
            track.RendererSettings.renderer=Renderers.WORLDLINER;global::OpenUtau.Core.Format.Ustx.AddDefaultExpressions(project);project.FilePath=score;project.AfterLoad();
            if(track.Singer?.Id!=singerId||track.Phonemizer.GetType().FullName!=phonemizerName)throw new InvalidDataException("Singer/phonemizer fallback rejected");
            try {
                doc.ExecuteCmd(new LoadProjectNotification(project));project.ValidateFull();
                var part=(UVoicePart)project.parts[0];var timer=Stopwatch.StartNew();
                while(!part.PhonemesUpToDate){token.ThrowIfCancellationRequested();if(timer.Elapsed>TimeSpan.FromMinutes(2))throw new TimeoutException("Phonemization timeout");pump!.Step();}
                if(part.renderPhrases.Count==0||part.notes.Any(n=>n.Error||n.OverlapError))throw new InvalidDataException("Phonemization errors or no render phrases");
                var task=AvsCoreRenderR128.RenderAsync(project,output,token);while(!task.IsCompleted)pump!.Step();task.GetAwaiter().GetResult();token.ThrowIfCancellationRequested();return true;
            }finally{SingerManager.Inst.ReleaseSingersNotInUse(new UProject());doc.ExecuteCmd(new LoadProjectNotification(new UProject()));}
        },token);
    }
}
