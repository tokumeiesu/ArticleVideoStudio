// Compile into an isolated, reviewed OpenUtau.Core 0.1.565 source build.
// This is an adapter, not a replacement synthesizer or standalone host.
using System;
using System.IO;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using NAudio.Wave;
using OpenUtau.Core.Render;
using OpenUtau.Core.SignalChain;
using OpenUtau.Core.Ustx;
namespace OpenUtau.Core {
    public static class AvsCoreRenderR128 {
        private static readonly SemaphoreSlim Gate = new(1,1);
        // Host must initialize DocManager, singers, trusted phonemizers/resamplers,
        // load/validate a private UProject and await all phonemization first.
        // Never call on the UI thread; host owns the scheduler and project lifetime.
        public static async Task RenderAsync(UProject project, string output, CancellationToken token) {
            await Gate.WaitAsync(token).ConfigureAwait(false);
            try {
                await Task.Run(() => Render(project,output,token),CancellationToken.None).ConfigureAwait(false);
            } finally { Gate.Release(); }
        }
        private static void Render(UProject project,string output,CancellationToken token) {
            token.ThrowIfCancellationRequested();
            var scheduler=DocManager.Inst.MainScheduler??throw new InvalidOperationException("OpenUtau host is not initialized");
            if(project.tracks.Count!=1||project.parts.Count!=1||project.parts[0] is not UVoicePart part||part.notes.Count==0||!part.PhonemesUpToDate||part.renderPhrases.Count==0||part.notes.Any(n=>n.Error||n.OverlapError)||project.tracks[0].Singer?.Found!=true||project.tracks[0].RendererSettings.Renderer==null||project.tracks[0].Muted)throw new InvalidOperationException("Voice project not ready");
            var duration=project.timeAxis.TickPosToMsPos(project.EndTick);
            if(double.IsNaN(duration)||double.IsInfinity(duration)||duration<=0||duration>610000)throw new InvalidOperationException("Duration limit");
            output=Path.GetFullPath(output);if(File.Exists(output))throw new IOException("Output exists");
            string temp=output+"."+Guid.NewGuid().ToString("N")+".tmp";
            CancellationTokenSource? engineCancellation=null;
            try {
                // 0.1.565 installs its own CTS. Do not release gate while the
                // synchronous native render is still running. Cancellation is
                // checked again after rendering; no claim of live interruption.
                var mix=new RenderEngine(project).RenderMixdown(scheduler,ref engineCancellation,wait:true).Item1;
                token.ThrowIfCancellationRequested();
                var provider=new ExportAdapter(mix);
                var buffer=new float[8192];long count=0;bool signal=false;float gain533=1;
                using(var stream=new FileStream(temp,FileMode.CreateNew,FileAccess.Write,FileShare.None))
                using(var writer=new WaveFileWriter(stream, new WaveFormat(44100,16,2))) {
                    int n;while((n=provider.Read(buffer,0,buffer.Length))>0){
                        token.ThrowIfCancellationRequested();count+=n;if(n%2!=0||count>44100L*2*620)throw new InvalidDataException("Output sample limit");
                        for(int i=0;i<n;i+=2){float l=buffer[i],r=buffer[i+1];if(float.IsNaN(l)||float.IsInfinity(l)||float.IsNaN(r)||float.IsInfinity(r))throw new InvalidDataException("Invalid PCM");signal|=Math.Max(Math.Abs(l),Math.Abs(r))>1f/32768;float peak=Math.Max(Math.Abs(l),Math.Abs(r));float target=peak>.89125094f?.89125094f/peak:1;gain533=target<gain533?target:Math.Min(target,gain533+(1-gain533)*.000283406f);buffer[i]=l*gain533;buffer[i+1]=r*gain533;}
                        writer.WriteSamples(buffer,0,n);
                    }
                    if(!signal||count==0)throw new InvalidDataException("No vocal signal");
                }
                token.ThrowIfCancellationRequested();File.Move(temp,output);
            } finally { engineCancellation?.Dispose();if(File.Exists(temp))File.Delete(temp); }
        }
    }
}
