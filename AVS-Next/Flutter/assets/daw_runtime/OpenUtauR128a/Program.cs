using OpenUtau.Core;
using System;
using System.IO;
if(args.Length!=3){Console.Error.WriteLine("Usage: AvsOpenUtauHost privateData input.ustx|--list|--batch595 output");return 2;}
try {
    var data=Path.GetFullPath(args[0]);
    if(!Directory.Exists(data)||(args[1]!="--batch595"&&File.Exists(args[2])))throw new IOException("Private data missing or output exists");
    Directory.CreateDirectory(Path.Combine(data,"Cache"));
    Environment.SetEnvironmentVariable("AVS_OPENUTAU_PRIVATE_ROOT",data);
    System.Text.Encoding.RegisterProvider(System.Text.CodePagesEncodingProvider.Instance);
    AvsHeadlessR128a.Run(data,args[1],Path.GetFullPath(args[2]));return 0;
}catch(Exception e){
    // AggregateException from RenderRequests often hides the actual native/phonemizer failure.
    void Causes(Exception error){if(error is AggregateException many){foreach(var inner in many.Flatten().InnerExceptions)Causes(inner);return;}if(error.InnerException!=null){Causes(error.InnerException);return;}Console.Error.WriteLine("AVS_ROOT_CAUSE "+error.GetType().FullName+": "+error.Message);}
    Causes(e);Console.Error.WriteLine(e);return 1;
}
