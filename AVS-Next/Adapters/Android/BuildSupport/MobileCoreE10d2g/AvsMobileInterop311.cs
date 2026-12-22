// Shared C ABI for a statically linked AOT host or a managed Android runtime host.
// This source alone does not load .NET into Flutter or build a native library.
using System;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.Json;
using System.Threading;
namespace OpenUtau.Core {
public static class AvsMobileInterop311 {
    const int Limit=256*1024;
    static readonly object Gate=new();
    static readonly UTF8Encoding Utf8=new(false,true);
    static CancellationTokenSource? active;
    static void Fields(JsonElement e,params string[] keys){
        if(e.ValueKind!=JsonValueKind.Object)throw new InvalidDataException("Request object required");
        var names=e.EnumerateObject().Select(p=>p.Name).ToArray();
        if(names.Length!=keys.Length||!names.ToHashSet(StringComparer.Ordinal).SetEquals(keys))throw new InvalidDataException("Request fields");
    }
    static string Str(JsonElement e,string key,int limit){
        string s=e.GetProperty(key).GetString()??"";
        if(s.Length<1||s.Length>limit||s.Any(char.IsControl))throw new InvalidDataException("Invalid field "+key);
        return s;
    }
    // Invoke on a non-UI thread. Native calls can continue until the old
    // synchronous WORLDLINE operation returns; cancellation never frees a live job.
    public static string Dispatch(string request){
        using var token=new CancellationTokenSource();
        lock(Gate){if(active!=null)throw new InvalidOperationException("OpenUtau job already active");active=token;}
        try {
            if(Utf8.GetByteCount(request)>Limit)throw new InvalidDataException("Request limit");
            using var doc=JsonDocument.Parse(request,new JsonDocumentOptions{MaxDepth=10});
            var r=doc.RootElement;string op=Str(r,"op",16),root=Str(r,"root",4096);
            switch(op){
                case "list":Fields(r,"op","root");var registry=AvsMobileJob311.ListAsync(root,token.Token).GetAwaiter().GetResult();token.Token.ThrowIfCancellationRequested();return registry;
                case "probe":Fields(r,"op","root");AvsMobileJob311.ProbeAsync(root,token.Token).GetAwaiter().GetResult();return "{\"ok\":true}";
                case "render":Fields(r,"op","root","plan","singer","phonemizer","output");
                    AvsMobileJob311.RenderPlanAsync(root,r.GetProperty("plan").GetRawText(),Str(r,"singer",1024),Str(r,"phonemizer",256),Str(r,"output",4096),token.Token).GetAwaiter().GetResult();return "{\"ok\":true}";
                default:throw new InvalidDataException("Unknown OpenUtau operation");
            }
        }finally{lock(Gate){if(ReferenceEquals(active,token))active=null;}}
    }
    public static void Cancel(){lock(Gate){active?.Cancel();}}
    [UnmanagedCallersOnly(EntryPoint="avs_openutau311_abi")]
    public static int Abi()=>311;
    [UnmanagedCallersOnly(EntryPoint="avs_openutau311_cancel")]
    public static void CancelNative(){try{Cancel();}catch(Exception){}}
    // Caller-owned buffers only. A positive return is exact UTF-8 byte count,
    // no terminating NUL. Negative means failure. Error payload is diagnostic only.
    // No two-pass call: rendering is never repeated to obtain output length.
    [UnmanagedCallersOnly(EntryPoint="avs_openutau311_call")]
    public static int Call(IntPtr request,int requestLength,IntPtr response,int responseCapacity,IntPtr error,int errorCapacity)=>CallManaged(request,requestLength,response,responseCapacity,error,errorCapacity);
    public static int CallManaged(IntPtr request,int requestLength,IntPtr response,int responseCapacity,IntPtr error,int errorCapacity){
        if(request==IntPtr.Zero||response==IntPtr.Zero||error==IntPtr.Zero||requestLength<1||requestLength>Limit||responseCapacity<Limit||responseCapacity>Limit*2||errorCapacity<2||errorCapacity>8192)return -1;
        try{
            Marshal.WriteByte(error,0,0);
            byte[] input=new byte[requestLength];Marshal.Copy(request,input,0,input.Length);
            var bytes=Utf8.GetBytes(Dispatch(Utf8.GetString(input)));
            if(bytes.Length<1||bytes.Length>Limit||bytes.Length>responseCapacity)throw new InvalidDataException("Response limit");
            Marshal.Copy(bytes,0,response,bytes.Length);return bytes.Length;
        }catch(Exception e){
            try{var message=e.GetType().Name+": "+e.Message;var bytes=Encoding.UTF8.GetBytes(message.Length>1000?message.Substring(0,1000):message);var count=Math.Min(errorCapacity-1,bytes.Length);Marshal.Copy(bytes,0,error,count);Marshal.WriteByte(error,count,0);}catch(Exception){}
            return e is OperationCanceledException?-3:-2;
        }
    }
}
}
