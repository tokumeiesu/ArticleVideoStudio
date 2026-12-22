// NativeAOT library entry assembly. The legacy OpenUtau assemblies are rooted
// for reflection/serialization; the built-in assembly is statically referenced.
using System;
using System.Runtime.InteropServices;
using OpenUtau.Core;
public static class AvsOpenUtau312Exports {
    [UnmanagedCallersOnly(EntryPoint="avs_openutau311_abi")]
    public static int Abi()=>311;
    [UnmanagedCallersOnly(EntryPoint="avs_openutau311_cancel")]
    public static void Cancel(){try{AvsMobileInterop311.Cancel();}catch(Exception){}}
    [UnmanagedCallersOnly(EntryPoint="avs_openutau311_call")]
    public static int Call(IntPtr request,int requestLength,IntPtr response,int responseCapacity,IntPtr error,int errorCapacity){
        try {
            AvsMobileJob311.RegisterBuiltin(typeof(OpenUtau.Plugin.Builtin.JapaneseVCVPhonemizer).Assembly);
            return AvsMobileInterop311.CallManaged(request,requestLength,response,responseCapacity,error,errorCapacity);
        } catch(Exception){return -2;}
    }
}
