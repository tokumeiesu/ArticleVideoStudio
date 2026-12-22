// Extracted from Foundation05.39 StudioPianoSingingE10d2a.
using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Globalization;
using System.Text;
using System.Text.Json;
namespace OpenUtau.Core {
internal static class AvsMobileScore311 {
    internal sealed record Segment(int Length,int Pitch,string Lyric,int Intensity,int NoteId=0,NoteExpression773? Expression=null);
    internal sealed record NoteExpression773(int PeriodMs,int DepthCents,int TailPercent,(int At,int Cents)[] Curve){
        internal bool HasPitch=>Curve.Any(p=>p.Cents!=0);
    }
    internal sealed record SingingOptions(bool vcv,double[][] curve,double vibrato_depth,double vibrato_hz,double vibrato_tail);
    internal static SingingOptions Options(bool vcv,string text,double depth,double hz,double tail){
        if(text.Length>512)throw new InvalidDataException("ピッチカーブが長すぎます");
        var points=text.Split(',',StringSplitOptions.TrimEntries).Select(pair=>{
            var part=pair.Split(':',StringSplitOptions.TrimEntries);
            if(part.Length!=2||!double.TryParse(part[0],NumberStyles.Float,CultureInfo.InvariantCulture,out double x)||!double.TryParse(part[1],NumberStyles.Float,CultureInfo.InvariantCulture,out double y)||!double.IsFinite(x)||!double.IsFinite(y)||x<0||x>100||Math.Abs(y)>200)throw new InvalidDataException("ピッチカーブは 0:0,50:100,100:0 の形式（%:cent）");return new[]{x,y};}).ToArray();
        if(points.Length<2||points.Length>16||points[0][0]!=0||points[^1][0]!=100||points.Zip(points.Skip(1),(a,b)=>a[0]<b[0]).Any(ok=>!ok))throw new InvalidDataException("カーブは0〜100%の昇順、2〜16点");
        if(!double.IsFinite(depth)||!double.IsFinite(hz)||!double.IsFinite(tail)||depth<0||depth>100||hz<3||hz>8||tail<0||tail>100)throw new InvalidDataException("ビブラート設定範囲外");
        return new(vcv,points,depth,hz,tail);
    }
    internal sealed record NoteOverride(int index,SingingOptions options,string alias);
    internal const string CorePhonemizer="OpenUtau.Plugin.Builtin.JapaneseVCVPhonemizer";
    internal static string CoreScore(Segment[] plan,string singer,SingingOptions options,NoteOverride[] overrides,string phonemizer=CorePhonemizer){
        if(string.IsNullOrWhiteSpace(singer)||plan.Length is <1 or >2048)throw new InvalidDataException("Core score/singer limit");
        var byIndex=new Dictionary<int,NoteOverride>();
        foreach(var item in overrides){if(item.index<0||item.index>=plan.Length||plan[item.index].Lyric=="R"||!byIndex.TryAdd(item.index,item))throw new InvalidDataException("Core note override index");if(!string.IsNullOrEmpty(item.alias))throw new InvalidDataException("正式Coreでは個別alias強制指定は未対応です。空欄にしてください");}
        void Validate(SingingOptions opt){
            if(opt.curve.Length is <2 or >16||opt.curve.Any(p=>p.Length!=2)||opt.curve[0][0]!=0||opt.curve[^1][0]!=100||opt.curve.Any(p=>!double.IsFinite(p[0])||!double.IsFinite(p[1])||p[0]<0||p[0]>100||Math.Abs(p[1])>200)||opt.curve.Zip(opt.curve.Skip(1),(x,y)=>x[0]>=y[0]).Any(x=>x)||!double.IsFinite(opt.vibrato_depth)||opt.vibrato_depth<0||opt.vibrato_depth>100||!double.IsFinite(opt.vibrato_hz)||opt.vibrato_hz<3||opt.vibrato_hz>8||!double.IsFinite(opt.vibrato_tail)||opt.vibrato_tail<0||opt.vibrato_tail>100)throw new InvalidDataException("Core tuning range");
        }
        Validate(options);if(string.IsNullOrWhiteSpace(phonemizer))throw new InvalidDataException("Phonemizer missing");int pos=0,count=0;
        using var stream=new MemoryStream();using var w=new Utf8JsonWriter(stream);
        w.WriteStartObject();w.WriteString("name","AVS Mobile Core");w.WriteString("ustx_version","0.7");w.WriteNumber("resolution",480);w.WriteStartObject("expressions");w.WriteEndObject();w.WriteStartArray("time_signatures");w.WriteStartObject();w.WriteNumber("bar_position",0);w.WriteNumber("beat_per_bar",4);w.WriteNumber("beat_unit",4);w.WriteEndObject();w.WriteEndArray();w.WriteStartArray("tempos");w.WriteStartObject();w.WriteNumber("position",0);w.WriteNumber("bpm",120);w.WriteEndObject();w.WriteEndArray();
        w.WriteStartArray("tracks");w.WriteStartObject();w.WriteString("singer",singer);w.WriteString("phonemizer",phonemizer);w.WriteString("track_name","AVS vocal");w.WriteBoolean("mute",false);w.WriteBoolean("solo",false);w.WriteNumber("volume",0);w.WriteNumber("pan",0);w.WriteEndObject();w.WriteEndArray();
        w.WriteStartArray("voice_parts");w.WriteStartObject();w.WriteString("name","AVS vocal");w.WriteNumber("track_no",0);w.WriteNumber("position",0);w.WriteStartArray("notes");
        for(int i=0;i<plan.Length;i++){
            var n=plan[i];if(n.Length is <1 or >7680||n.Pitch is <24 or >96||n.Lyric.Length is <1 or >32||n.Lyric.Any(char.IsControl)||n.Lyric!="R"&&(n.Intensity is <1 or >100))throw new InvalidDataException("Core note range");
            if(n.Lyric!="R"){
                if(n.Length<10)throw new InvalidDataException("正式Coreでは10 tick未満の音符は使用できません");
                var opt=byIndex.TryGetValue(i,out var item)?item.options:options;Validate(opt);
                // USTX pitch: x milliseconds, y in 10-cent units. Include a pre-onset anchor.
                count++;w.WriteStartObject();w.WriteNumber("position",pos);w.WriteNumber("duration",n.Length);w.WriteNumber("tone",n.Pitch);w.WriteString("lyric",n.Lyric);
                w.WriteStartObject("pitch");w.WriteStartArray("data");void Point(double x,double y){w.WriteStartObject();w.WriteNumber("x",x);w.WriteNumber("y",y);w.WriteString("shape","l");w.WriteEndObject();}var expression=n.Expression;
                if(expression?.HasPitch==true){foreach(var point in expression.Curve)Point(point.At/1000d*n.Length*1000/960,point.Cents/10d);}
                else {Point(-40,opt.curve[0][1]/10);foreach(var p in opt.curve)Point(p[0]/100*n.Length*1000/960,p[1]/10);}w.WriteEndArray();w.WriteBoolean("snap_first",false);w.WriteEndObject();
                w.WriteStartObject("vibrato");bool exact=expression!=null&&expression.DepthCents!=0&&expression.TailPercent!=0;
                w.WriteNumber("length",exact?expression!.TailPercent:opt.vibrato_depth==0?0:opt.vibrato_tail);w.WriteNumber("period",exact?expression!.PeriodMs:1000/opt.vibrato_hz);w.WriteNumber("depth",exact?expression!.DepthCents:Math.Max(5,opt.vibrato_depth));w.WriteNumber("in",exact?20:10);w.WriteNumber("out",exact?20:10);w.WriteNumber("shift",0);w.WriteNumber("drift",0);w.WriteNumber("vol_link",0);w.WriteEndObject();w.WriteStartArray("phoneme_expressions");w.WriteStartObject();w.WriteNumber("index",0);w.WriteString("abbr","vol");w.WriteNumber("value",n.Intensity);w.WriteEndObject();w.WriteEndArray();w.WriteStartArray("phoneme_overrides");w.WriteEndArray();w.WriteEndObject();
            }
            pos=checked(pos+n.Length);if(pos>288000)throw new InvalidDataException("Core score duration limit");
        }
        if(count==0)throw new InvalidDataException("Core score has no notes");w.WriteEndArray();w.WriteNumber("duration",pos+480);w.WriteStartArray("curves");w.WriteEndArray();w.WriteEndObject();w.WriteEndArray();w.WriteStartArray("wave_parts");w.WriteEndArray();w.WriteEndObject();w.Flush();return System.Text.Encoding.UTF8.GetString(stream.ToArray());
    }
}
}
