import AVFoundation
import CoreVideo
import CryptoKit
import Flutter
import MediaPipeTasksVision
import UIKit

// All capture state and inference live on one serial queue. Main-thread calls
// never block on camera startup or inference, and responses return on main.
public final class AvsNijiTracker705: NSObject, FlutterPlugin, AVCaptureVideoDataOutputSampleBufferDelegate {
    private let queue=DispatchQueue(label:"avs.niji.ios705")
    private var channel:FlutterMethodChannel?
    private var observers:[NSObjectProtocol]=[]
    private var capture:AVCaptureSession?
    private var output:AVCaptureVideoDataOutput?
    private var landmarker:AvsNijiDelegate706<FaceLandmarker>?
    private var pending:FlutterResult?
    private var generation=0
    private var lastTime = -1
    private var flip=false
    private var angle707=0
    private var revision707=0
    private var failure:String?
    private var latest:Frame?
    private struct Frame {
        let signals:[String:Double], w:Int,h:Int,video:[UInt8],wire:[UInt8],backend:String
        func packet(_ mode:Int,_ revision:Int)->[String:Any] {
            ["active":true,"signals":signals,"width":w,"height":h,"mode":mode,"revision":revision,"backend706":backend,
             "rgba":FlutterStandardTypedData(bytes:Data(AvsNijiMath705.compose(video,wire,mode)))]
        }
    }
    public static func register(with registrar:FlutterPluginRegistrar) {
        let instance=AvsNijiTracker705()
        let channel=FlutterMethodChannel(name:"avs.niji.mobile703",binaryMessenger:registrar.messenger())
        instance.channel=channel;registrar.addMethodCallDelegate(instance,channel:channel)
        // OS lifecycle guard independent of the Flutter session owner.
        for name in [UIApplication.didEnterBackgroundNotification,UIApplication.willTerminateNotification] {
            instance.observers.append(NotificationCenter.default.addObserver(forName:name,object:nil,queue:nil){[weak instance] _ in
                guard let instance=instance else{return};instance.queue.async{instance.stop("Application inactive")}
            })
        }
        for name in [AVCaptureSession.runtimeErrorNotification,AVCaptureSession.wasInterruptedNotification] {
            instance.observers.append(NotificationCenter.default.addObserver(forName:name,object:nil,queue:nil){[weak instance] note in
                guard let instance=instance,let session=note.object as? AVCaptureSession else{return}
                instance.queue.async{if instance.capture === session {instance.stop("Camera interrupted")}}
            })
        }
    }
    deinit { for observer in observers {NotificationCenter.default.removeObserver(observer)} }
    public func detachFromEngine(for registrar:FlutterPluginRegistrar) {
        channel?.setMethodCallHandler(nil);channel=nil
        queue.async{self.stop("Engine detached")}
    }
    private func respond(_ result:@escaping FlutterResult,_ value:Any?) {DispatchQueue.main.async{result(value)}}
    private func err(_ s:String)->FlutterError {FlutterError(code:"NIJI",message:s,details:nil)}
    private func devices()->[AVCaptureDevice] {
        Array(AVCaptureDevice.DiscoverySession(deviceTypes:[.builtInWideAngleCamera],mediaType:.video,position:.unspecified).devices.sorted{$0.uniqueID<$1.uniqueID}.prefix(64))
    }
    private func name(_ d:AVCaptureDevice)->String {
        // Include the stable ID so equal localized names cannot select another device.
        "\(d.localizedName) (\(d.uniqueID))"
    }
    // Read the active window's interface orientation on main, never on the capture queue.
    private func screenAngle707()->Int? {
        let scenes=UIApplication.shared.connectedScenes.compactMap{$0 as? UIWindowScene}.filter{$0.activationState == .foregroundActive || $0.activationState == .foregroundInactive}
        guard let scene=scenes.first(where:{$0.windows.contains(where:{$0.isKeyWindow})}) ?? scenes.first else{return nil}
        switch scene.interfaceOrientation {case .portrait:return 0;case .portraitUpsideDown:return 180;case .landscapeLeft:return 90;case .landscapeRight:return 270;default:return nil}
    }
    public func handle(_ call:FlutterMethodCall,result:@escaping FlutterResult) {
        let args=call.arguments as? [String:Any] ?? [:]
        let foreground=UIApplication.shared.applicationState != .background
        let screen707=screenAngle707()
        queue.async {
            switch call.method {
            case "list":
                guard self.capture==nil,self.pending==nil else {self.respond(result,self.err("Camera busy"));return}
                self.respond(result,self.devices().enumerated().map{["index":$0.offset,"name":self.name($0.element)] as [String:Any]})
            case "start":
                guard foreground,self.capture==nil,self.pending==nil,
                      let index=args["device"] as? Int,let name=args["name"] as? String,let flip=args["flip"] as? Bool else {self.respond(result,self.err("Camera busy or invalid request"));return}
                let list=self.devices()
                guard list.indices.contains(index),self.name(list[index])==name else {self.respond(result,self.err("Camera list changed; refresh"));return}
                self.generation+=1;let token=self.generation;self.pending=result;self.failure=nil;self.angle707=screen707 ?? 0;self.revision707=0
                let id=list[index].uniqueID
                let launch:(Bool)->Void = { allowed in self.queue.async {
                    guard self.generation==token,self.pending != nil else{return}
                    if allowed {self.launch(id:id,flip:flip)} else {self.stop("Camera permission denied")}
                }}
                switch AVCaptureDevice.authorizationStatus(for:.video) {
                case .authorized: launch(true)
                case .notDetermined: DispatchQueue.main.async{AVCaptureDevice.requestAccess(for:.video,completionHandler:launch)}
                default: launch(false)
                }
            case "stop": self.stop(nil);self.respond(result,true)
            case "poll":
                guard let mode=args["mode"] as? Int,(0...3).contains(mode),let revision=args["revision"] as? Int,revision>=0 else {self.respond(result,self.err("Invalid preview mode"));return}
                guard self.capture != nil else {var packet:[String:Any]=["active":false];if let error=self.failure {packet["error"]=error};self.respond(result,packet);return}
                if let angle=screen707,angle != self.angle707 {self.angle707=angle;self.revision707+=1;self.latest=nil}
                let frame=self.latest;self.latest=nil
                var packet=frame?.packet(mode,revision) ?? ["active":true]
                packet["orientation707"]=self.revision707
                self.respond(result,packet)
            default:self.respond(result,FlutterMethodNotImplemented)
            }
        }
    }
    private func launch(id:String,flip:Bool) {
        do {
            guard let device=devices().first(where:{$0.uniqueID==id}) else {stop("Camera disappeared");return}
            guard let url=Bundle.main.url(forResource:"avs_niji705_face_landmarker",withExtension:"task") else {stop("Packaged face model missing");return}
            let bytes=try Data(contentsOf:url)
            guard bytes.count==3758596,SHA256.hash(data:bytes).map({String(format:"%02x",$0)}).joined()=="64184e229b263107bc2b804c6625db1341ff2bb731874b0bcc2fe6544e0bc9ff" else {stop("Face model checksum mismatch");return}
            let runner=AvsNijiDelegate706<FaceLandmarker>{gpu in
                let options=FaceLandmarkerOptions();options.baseOptions.modelAssetPath=url.path
                options.baseOptions.delegate = gpu ? .gpu : .cpu
                options.runningMode = .video;options.numFaces=1;options.outputFaceBlendshapes=true
                return try FaceLandmarker(options:options)
            }
            landmarker=runner;try runner.start()
            let session=AVCaptureSession();session.beginConfiguration();session.sessionPreset = .vga640x480
            let input=try AVCaptureDeviceInput(device:device)
            guard session.canAddInput(input) else {session.commitConfiguration();stop("Camera input unavailable");return}
            session.addInput(input)
            let video=AVCaptureVideoDataOutput();video.alwaysDiscardsLateVideoFrames=true;video.videoSettings=[kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_32BGRA]
            guard session.canAddOutput(video) else {session.commitConfiguration();stop("Camera output unavailable");return}
            session.addOutput(video)
            // Fixed, unmirrored portrait source. Software rotates/flips the same buffer for inference and preview.
            guard let connection=video.connection(with:.video),connection.isVideoOrientationSupported else {session.commitConfiguration();stop("Camera orientation unsupported");return}
            connection.videoOrientation = .portrait
            if connection.isVideoMirroringSupported {connection.automaticallyAdjustsVideoMirroring=false;connection.isVideoMirrored=false}
            session.commitConfiguration()
            self.flip=flip;lastTime = -1;latest=nil;capture=session;output=video
            video.setSampleBufferDelegate(self,queue:queue);session.startRunning()
            guard session.isRunning else {stop("Camera start failed");return}
            if let result=pending {pending=nil;respond(result,true)}
        }catch {stop(error.localizedDescription)}
    }
    private func stop(_ reason:String?) {
        generation+=1;failure=reason;latest=nil
        output?.setSampleBufferDelegate(nil,queue:nil);output=nil;capture?.stopRunning();capture=nil;landmarker?.close();landmarker=nil;lastTime = -1
        if let result=pending {pending=nil;respond(result,err(reason ?? "Camera start cancelled"))}
    }
    private func oriented707(_ source:CVPixelBuffer)throws->CVPixelBuffer {
        if angle707==0 && !flip{return source}
        let w=CVPixelBufferGetWidth(source),h=CVPixelBufferGetHeight(source)
        func invalid()->NSError {NSError(domain:"AVS.Niji707",code:1,userInfo:[NSLocalizedDescriptionKey:"Camera orientation buffer unavailable"])}
        guard (1...4096).contains(w),(1...4096).contains(h),CVPixelBufferGetPixelFormatType(source)==kCVPixelFormatType_32BGRA else{throw invalid()}
        let (dw,dh)=AvsNijiRotation707.size(w,h,angle707)
        var out:CVPixelBuffer?
        guard CVPixelBufferCreate(kCFAllocatorDefault,dw,dh,kCVPixelFormatType_32BGRA,nil,&out)==kCVReturnSuccess,let dest=out else{throw invalid()}
        guard CVPixelBufferLockBaseAddress(source,.readOnly)==kCVReturnSuccess else{throw invalid()}
        defer{CVPixelBufferUnlockBaseAddress(source,.readOnly)}
        guard CVPixelBufferLockBaseAddress(dest,[])==kCVReturnSuccess else{throw invalid()}
        defer{CVPixelBufferUnlockBaseAddress(dest,[])}
        let sp=CVPixelBufferGetBytesPerRow(source),dp=CVPixelBufferGetBytesPerRow(dest)
        guard sp%4==0,dp%4==0,let sb=CVPixelBufferGetBaseAddress(source),let db=CVPixelBufferGetBaseAddress(dest),AvsNijiRotation707.copy(sb.assumingMemoryBound(to:UInt32.self),db.assumingMemoryBound(to:UInt32.self),width:w,height:h,sourceStride:sp/4,destinationStride:dp/4,angle:angle707,flip:flip) else{throw invalid()}
        return dest
    }
    public func captureOutput(_ output:AVCaptureOutput,didOutput sampleBuffer:CMSampleBuffer,from connection:AVCaptureConnection) {
        guard output === self.output,let engine=landmarker,let source=CMSampleBufferGetImageBuffer(sampleBuffer) else{return}
        let seconds=ProcessInfo.processInfo.systemUptime
        let time=Int(seconds*1000)
        guard lastTime<0 || time-lastTime>=100 else{return};lastTime=time
        do {
            let buffer=try oriented707(source)
            let image=try MPImage(pixelBuffer:buffer)
            let result=try engine.infer{try $0.detect(videoFrame:image,timestampInMilliseconds:time)}
            let points=result.faceLandmarks.first?.map{SIMD3<Double>(Double($0.x),Double($0.y),Double($0.z))} ?? []
            var signals=AvsNijiMath705.pose(points)
            if !points.isEmpty,let categories=result.faceBlendshapes.first?.categories {
                for c in categories.prefix(64) {if let label=c.categoryName,!label.isEmpty,label.count<=140,c.score.isFinite {signals["Blendshape:\(label)"]=Double(c.score)}}
            }
            let sw=CVPixelBufferGetWidth(buffer),sh=CVPixelBufferGetHeight(buffer)
            guard sw>0,sh>0,sw<=4096,sh<=4096,CVPixelBufferGetPixelFormatType(buffer)==kCVPixelFormatType_32BGRA else{return}
            let scale=min(1,320.0/Double(sw),240.0/Double(sh)),w=max(1,Int(Double(sw)*scale)),h=max(1,Int(Double(sh)*scale))
            guard CVPixelBufferLockBaseAddress(buffer,.readOnly)==kCVReturnSuccess else{return}
            defer{CVPixelBufferUnlockBaseAddress(buffer,.readOnly)}
            guard let base=CVPixelBufferGetBaseAddress(buffer) else{return}
            let pitch=CVPixelBufferGetBytesPerRow(buffer);guard pitch>=sw*4 else{return}
            let src=base.assumingMemoryBound(to:UInt8.self);var rgba=[UInt8](repeating:255,count:w*h*4)
            for y in 0..<h {for x in 0..<w {let s=(y*sh/h)*pitch+(x*sw/w)*4,d=(y*w+x)*4;rgba[d]=src[s+2];rgba[d+1]=src[s+1];rgba[d+2]=src[s]}}
            latest=Frame(signals:signals,w:w,h:h,video:rgba,wire:AvsNijiMath705.wire(w,h,points),backend:engine.backend)
        }catch {stop(error.localizedDescription)}
    }
}
