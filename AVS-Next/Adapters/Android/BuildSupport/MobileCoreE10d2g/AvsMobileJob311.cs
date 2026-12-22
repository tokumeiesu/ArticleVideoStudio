// Next managed entry point. Called by a future platform runtime host, not a GUI.
// The renderer and scheduler are the exact Foundation mobile Core implementation.
using System;
using System.IO;
using System.Linq;
using System.Collections.Generic;
using System.Reflection;
using System.Text;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;
using NAudio.Wave;
namespace OpenUtau.Core {
public static class AvsMobileJob311 {
    static readonly SemaphoreSlim Gate = new(1,1);
    const int MaxPlan = 131072;
    static string? testedRoot;
    static string FullDirectory(string root) {
        if(!Path.IsPathFullyQualified(root))throw new InvalidDataException("Private absolute root required");
        root=Path.GetFullPath(root);
        Directory.CreateDirectory(root);
        for(var d=new DirectoryInfo(root);d!=null;d=d.Parent)
            if((d.Attributes & FileAttributes.ReparsePoint)!=0)throw new InvalidDataException("Linked private root");
        return root;
    }
    static Assembly? builtin;
    public static void RegisterBuiltin(Assembly assembly) {
        if(assembly.GetName().Name!="OpenUtau.Plugin.Builtin")throw new InvalidDataException("Unexpected built-in assembly");
        builtin=assembly;
    }
    static void LoadBuiltin() { if(builtin==null)builtin=Assembly.Load("OpenUtau.Plugin.Builtin"); }
    // Use the same fixed registry as the old adapter. A caller cannot request an arbitrary plugin.
    static readonly string[] Preferred={"JapaneseVCVPhonemizer","JapaneseCVVCPhonemizer","JapanesePresampPhonemizer","JapaneseCVPhonemizer","DefaultPhonemizer"};
    static string Id(JsonElement x)=>x.ValueKind==JsonValueKind.String?x.GetString()??"":x.GetProperty("id").GetString()??"";
    static bool AllowedPhonemizer(string id)=> (id.StartsWith("OpenUtau.Plugin.Builtin.",StringComparison.Ordinal)||id=="OpenUtau.Core.DefaultPhonemizer"||id=="OpenUtau.Core.Phonemizer.DefaultPhonemizer")&&Preferred.Any(n=>id.EndsWith("."+n,StringComparison.Ordinal));
    static void Fields(JsonElement e,params string[] names) {
        if(e.ValueKind!=JsonValueKind.Object)throw new InvalidDataException("Expected object");
        var fields=e.EnumerateObject().Select(x=>x.Name).ToArray();
        if(fields.Length!=names.Length||!fields.ToHashSet(StringComparer.Ordinal).SetEquals(names))throw new InvalidDataException("Unexpected fields");
    }
    static AvsMobileScore311.NoteExpression773 Expression773(JsonElement e){
        bool curve=e.TryGetProperty("curve",out var points);
        var names=new[]{"startCents","endCents","depthCents","periodMs","lengthPercent"};
        Fields(e,curve?names.Append("curve").ToArray():names);
        int Value(JsonElement obj,string name,int min,int max){
            int n=obj.GetProperty(name).GetInt32();
            if(n<min||n>max)throw new InvalidDataException("Vocal expression range: "+name);
            return n;
        }
        int start=Value(e,"startCents",-200,200),end=Value(e,"endCents",-200,200),
            depth=Value(e,"depthCents",0,100),period=Value(e,"periodMs",80,500),tail=Value(e,"lengthPercent",0,100);
        var knots=new List<(int At,int Cents)>();
        if(curve){
            if(points.ValueKind!=JsonValueKind.Array||points.GetArrayLength() is <2 or >64)throw new InvalidDataException("Vocal curve size");
            int prior=-1;
            foreach(var point in points.EnumerateArray()){
                Fields(point,"at","cents");
                int at=Value(point,"at",0,1000),cents=Value(point,"cents",-200,200);
                if(at<=prior)throw new InvalidDataException("Vocal curve order");
                knots.Add((at,cents));prior=at;
            }
            if(knots[0]!=(0,start)||knots[^1]!=(1000,end))throw new InvalidDataException("Vocal curve endpoints");
        }else{knots.Add((0,start));knots.Add((1000,end));}
        return new(period,depth,tail,knots.ToArray());
    }
    internal static AvsMobileScore311.Segment[] ParsePlan(string json) {
        if(Encoding.UTF8.GetByteCount(json)>MaxPlan)throw new InvalidDataException("Plan size limit");
        using var doc=JsonDocument.Parse(json,new JsonDocumentOptions{MaxDepth=8});
        var root=doc.RootElement;
        if(root.ValueKind!=JsonValueKind.Array||root.GetArrayLength() is <1 or >128)throw new InvalidDataException("Plan count limit");
        var list=new List<AvsMobileScore311.Segment>();int total=0;
        foreach(var e in root.EnumerateArray()) {
            bool edited=e.TryGetProperty("Expression",out var expression);
            if(edited)Fields(e,"Length","Pitch","Lyric","Intensity","Expression");
            else Fields(e,"Length","Pitch","Lyric","Intensity");
            int length=e.GetProperty("Length").GetInt32(),pitch=e.GetProperty("Pitch").GetInt32(),intensity=e.GetProperty("Intensity").GetInt32();
            string lyric=e.GetProperty("Lyric").GetString()??"";
            if(length is <1 or >7680||pitch is <24 or >96||lyric.Length is <1 or >32||lyric!=lyric.Trim()||lyric.Any(char.IsControl)|| (lyric=="R"?intensity!=0:length<10||intensity is <1 or >100||lyric.Equals("R",StringComparison.OrdinalIgnoreCase)))throw new InvalidDataException("Invalid vocal segment");
            total=checked(total+length);if(total>28800)throw new InvalidDataException("30-second limit");
            if(edited&&lyric=="R")throw new InvalidDataException("Rest cannot carry vocal expression");
            list.Add(new(length,pitch,lyric,intensity,0,edited?Expression773(expression):null));
        }
        if(!list.Any(n=>n.Lyric!="R"))throw new InvalidDataException("No voiced notes");
        return list.ToArray();
    }
    static void CheckWave(string path) {
        var info=new FileInfo(path);
        if(!info.Exists||(info.Attributes&FileAttributes.ReparsePoint)!=0||info.Length>44100L*4*32+65536)throw new InvalidDataException("Wave limit");
        using var reader=new WaveFileReader(path);
        if(reader.WaveFormat.Encoding!=WaveFormatEncoding.Pcm||reader.WaveFormat.SampleRate!=44100||reader.WaveFormat.BitsPerSample!=16||reader.WaveFormat.Channels!=2||reader.Length<4||reader.Length%4!=0||reader.Length>44100L*4*32)throw new InvalidDataException("Wave format");
        byte[] data=new byte[8192];bool signal=false;long total=0;int n;
        while((n=reader.Read(data,0,data.Length))>0) {total+=n;for(int i=0;i<n;i++)signal|=data[i]!=0;}
        if(total!=reader.Length||!signal)throw new InvalidDataException("Silent/truncated wave");
    }
    public static async Task<string> ListAsync(string root,CancellationToken ct) {
        await Gate.WaitAsync(ct).ConfigureAwait(false);
        try{LoadBuiltin();return await AvsMobileCoreHostE10d2g.ListAsync(FullDirectory(root),ct).ConfigureAwait(false);}finally{Gate.Release();}
    }
    // Real renderer self-test (the synthetic sample is only a test input, never a fallback output).
    // Mirrors Foundation StudioMobileCoreBridge384's one-note preparation test.
    public static async Task ProbeAsync(string root,CancellationToken ct) {
        await Gate.WaitAsync(ct).ConfigureAwait(false);
        string? bank=null,job=null;
        try {
            testedRoot=null;root=FullDirectory(root);LoadBuiltin();
            // Exercise the real Bionic/Apple .NET crypto provider before opening the singer.
            if(Convert.ToHexString(System.Security.Cryptography.SHA256.HashData(Encoding.UTF8.GetBytes("abc")))!="BA7816BF8F01CFEA414140DE5DAE2223B00361A396177A9CB410FF61F20015AD")throw new InvalidDataException("SHA-256 self-test failed");
            var singers=FullDirectory(Path.Combine(root,"Singers"));
            bank=Path.Combine(singers,"avs-probe-"+Guid.NewGuid().ToString("N"));Directory.CreateDirectory(bank);
            File.WriteAllText(Path.Combine(bank,"character.txt"),"name=AVS synthetic test\n",Encoding.UTF8);
            File.WriteAllText(Path.Combine(bank,"oto.ini"),"a.wav=- あ,0,30,-450,50,10\na.wav=あ,0,30,-450,50,10\n",Encoding.UTF8);
            using(var w=new WaveFileWriter(Path.Combine(bank,"a.wav"),new WaveFormat(44100,16,1))) {
                var samples=new byte[88200];for(int i=0;i<44100;i++){short x=(short)(Math.Sin(2*Math.PI*261.6256*i/44100)*10000);samples[i*2]=(byte)x;samples[i*2+1]=(byte)(x>>8);}w.Write(samples,0,samples.Length);
            }
            job=Path.Combine(root,"avs-probe-job-"+Guid.NewGuid().ToString("N"));Directory.CreateDirectory(job);
            using var registry=JsonDocument.Parse(await AvsMobileCoreHostE10d2g.ListAsync(root,ct).ConfigureAwait(false));
            var r=registry.RootElement;
            var ids=r.GetProperty("singers").EnumerateArray().Where(x=>x.GetProperty("name").GetString()=="AVS synthetic test").Select(Id).ToArray();
            if(ids.Length!=1)throw new InvalidDataException("Synthetic probe singer missing or ambiguous");
            var phon=r.GetProperty("phonemizers").EnumerateArray().Select(Id).Where(AllowedPhonemizer).ToArray();
            var plan=new[]{new AvsMobileScore311.Segment(960,60,"あ",100)};
            var opt=AvsMobileScore311.Options(false,"0:0,50:30,100:0",20,5.5,50);
            var errors=new List<string>();int attempt=0;bool success=false;
            foreach(var p in Preferred.SelectMany(preferred=>phon.Where(x=>x.EndsWith("."+preferred,StringComparison.Ordinal))).Distinct()) {
                ct.ThrowIfCancellationRequested();int i=++attempt;
                string ustx=Path.Combine(job,$"score-{i}.ustx"),wave=Path.Combine(job,$"result-{i}.wav");
                try {
                    await File.WriteAllTextAsync(ustx,AvsMobileScore311.CoreScore(plan,ids[0],opt,Array.Empty<AvsMobileScore311.NoteOverride>(),p),ct).ConfigureAwait(false);
                    if(!await AvsMobileCoreHostE10d2g.RenderAsync(root,ustx,wave,ct).ConfigureAwait(false))throw new InvalidDataException("No render result");
                    CheckWave(wave);ct.ThrowIfCancellationRequested();success=true;break;
                }catch(InvalidDataException e) when(!ct.IsCancellationRequested){errors.Add(p+": "+e.Message);}
            }
            if(!success)throw new InvalidDataException("Worldline probe failed: "+string.Join("; ",errors));
            testedRoot=root;
        }finally {
            try{if(bank!=null&&Directory.Exists(bank))Directory.Delete(bank,true);if(job!=null&&Directory.Exists(job))Directory.Delete(job,true);}finally{Gate.Release();}
        }
    }
    // Caller supplies the selected Classic singer and built-in phonemizer from ListAsync.
    // No arbitrary user USTX, plugin download, external resampler or fallback voice.
    public static async Task RenderPlanAsync(string root,string planJson,string singer,string phonemizer,string output,CancellationToken ct) {
        var plan=ParsePlan(planJson);
        if(string.IsNullOrWhiteSpace(singer)||singer.Length>1024||!AllowedPhonemizer(phonemizer))throw new InvalidDataException("Invalid singer/phonemizer");
        await Gate.WaitAsync(ct).ConfigureAwait(false);
        string? job=null;
        try {
            root=FullDirectory(root);if(testedRoot!=root)throw new InvalidOperationException("Run the real Worldline probe first");LoadBuiltin();
            output=Path.GetFullPath(output);
            // Publication is restricted to the private host root, and never overwrites.
            string exports=FullDirectory(Path.Combine(root,"Exports"));
            if(Path.GetDirectoryName(output)!=exports||Path.GetExtension(output)!=".wav"||File.Exists(output)||Directory.Exists(output))throw new InvalidDataException("Invalid private output path");
            using var registry=JsonDocument.Parse(await AvsMobileCoreHostE10d2g.ListAsync(root,ct).ConfigureAwait(false));
            var r=registry.RootElement;
            if(!r.GetProperty("singers").EnumerateArray().Any(x=>Id(x)==singer&&x.GetProperty("name").GetString()!="AVS synthetic test")||!r.GetProperty("phonemizers").EnumerateArray().Any(x=>Id(x)==phonemizer))throw new InvalidDataException("Selected voice or phonemizer missing");
            job=Path.Combine(root,"avs-job-"+Guid.NewGuid().ToString("N"));Directory.CreateDirectory(job);
            string ustx=Path.Combine(job,"score.ustx"),wave=Path.Combine(job,"result.wav");
            // Default pitch/vibrato mirrors the old preparation test. The plan
            // retains exact lyric, intensity, position and pitch including rests.
            var opt=AvsMobileScore311.Options(false,"0:0,100:0",0,5.5,0);
            string score=AvsMobileScore311.CoreScore(plan,singer,opt,Array.Empty<AvsMobileScore311.NoteOverride>(),phonemizer);
            await File.WriteAllTextAsync(ustx,score,ct).ConfigureAwait(false);
            if(!await AvsMobileCoreHostE10d2g.RenderAsync(root,ustx,wave,ct).ConfigureAwait(false))throw new InvalidDataException("OpenUtau render failed");
            CheckWave(wave);ct.ThrowIfCancellationRequested();File.Move(wave,output);
        } finally {try{if(job!=null&&Directory.Exists(job))Directory.Delete(job,true);}finally{Gate.Release();}}
    }
}
}
