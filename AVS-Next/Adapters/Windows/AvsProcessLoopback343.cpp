// Windows-only adapter. stdout is exclusively PCM16 LE, 48 kHz, stereo.
// API contract: Microsoft Application Loopback sample (ActivateAudioInterfaceAsync).
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <tlhelp32.h>
#include <mmdeviceapi.h>
#include <audioclient.h>
#include <audioclientactivationparams.h>
#include <wrl.h>
#include <wrl/implements.h>
#include <cstdio>
#include <cstring>
#include <cwchar>
#include <cerrno>
#include <vector>
#include <unordered_map>
using namespace Microsoft::WRL;

struct Handle {
    HANDLE value;
    explicit Handle(HANDLE h):value(h){}
    ~Handle(){if(value && value!=INVALID_HANDLE_VALUE) CloseHandle(value);}
    Handle(const Handle&)=delete;
    Handle& operator=(const Handle&)=delete;
};
struct Apartment {
    HRESULT hr=CoInitializeEx(nullptr,COINIT_MULTITHREADED);
    ~Apartment(){if(SUCCEEDED(hr))CoUninitialize();}
};
class Activation final: public RuntimeClass<RuntimeClassFlags<ClassicCom>, FtmBase, IActivateAudioInterfaceCompletionHandler> {
public:
    Handle done{CreateEventW(nullptr,TRUE,FALSE,nullptr)};
    HRESULT result=E_PENDING;
    ComPtr<IAudioClient> client;
    STDMETHOD(ActivateCompleted)(IActivateAudioInterfaceAsyncOperation* op) override {
        HRESULT activated=E_FAIL;
        ComPtr<IUnknown> object;
        result=op->GetActivateResult(&activated,object.GetAddressOf());
        if(SUCCEEDED(result)) result=activated;
        if(SUCCEEDED(result)) result=object ? object.As(&client) : E_POINTER;
        SetEvent(done.value);
        return S_OK;
    }
};
static int error(const char* stage,HRESULT hr){std::fprintf(stderr,"%s: 0x%08lX\n",stage,static_cast<unsigned long>(hr));return 1;}
static DWORD parse(const wchar_t* s){
    if(!s||!*s)return 0;
    for(auto p=s;*p;++p)if(*p<L'0'||*p>L'9')return 0;
    wchar_t* end=nullptr;errno=0;auto v=std::wcstoul(s,&end,10);
    return !errno&&end&&!*end&&v>0 ? static_cast<DWORD>(v):0;
}
// Fail closed if the chosen process tree includes the AVS owner. In particular,
// selecting the shell that launched AVS must not feed our own mix back into itself.
static bool safeTree(DWORD target,DWORD owner){
    Handle snapshot{CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS,0)};
    if(snapshot.value==INVALID_HANDLE_VALUE)return false;
    PROCESSENTRY32W row{};row.dwSize=sizeof(row);
    if(!Process32FirstW(snapshot.value,&row))return false;
    std::unordered_map<DWORD,DWORD> parents;
    do {parents[row.th32ProcessID]=row.th32ParentProcessID;} while(Process32NextW(snapshot.value,&row));
    if(!parents.count(owner)||!parents.count(target))return false;
    for(size_t n=0;n<=parents.size();++n){
        if(owner==target)return false;
        auto found=parents.find(owner);
        if(found==parents.end()||found->second==0)return true;
        if(found->second==owner)return false;
        owner=found->second;
    }
    return false;
}
static bool output(HANDLE out,const BYTE* bytes,DWORD count){
    while(count){DWORD written=0;if(!WriteFile(out,bytes,count,&written,nullptr)||written==0)return false;bytes+=written;count-=written;}return true;
}
int wmain(int argc,wchar_t** argv){
    if(argc!=3)return error("expected target PID and owner PID",E_INVALIDARG);
    const DWORD targetPid=parse(argv[1]),ownerPid=parse(argv[2]);
    if(!targetPid||!ownerPid||targetPid==ownerPid||targetPid==GetCurrentProcessId())return error("invalid target",E_INVALIDARG);
    Handle target{OpenProcess(SYNCHRONIZE,FALSE,targetPid)},owner{OpenProcess(SYNCHRONIZE,FALSE,ownerPid)};
    if(!target.value||!owner.value)return error("process handle",HRESULT_FROM_WIN32(GetLastError()));
    if(WaitForSingleObject(target.value,0)!=WAIT_TIMEOUT||WaitForSingleObject(owner.value,0)!=WAIT_TIMEOUT)return error("process ended",E_ABORT);
    if(!safeTree(targetPid,ownerPid))return error("unsafe process tree",E_ACCESSDENIED);
    Apartment apartment;if(FAILED(apartment.hr))return error("COM",apartment.hr);
    auto activation=Make<Activation>();if(!activation||!activation->done.value)return error("activation event",E_OUTOFMEMORY);
    AUDIOCLIENT_ACTIVATION_PARAMS params{};
    params.ActivationType=AUDIOCLIENT_ACTIVATION_TYPE_PROCESS_LOOPBACK;
    params.ProcessLoopbackParams.TargetProcessId=targetPid;
    params.ProcessLoopbackParams.ProcessLoopbackMode=PROCESS_LOOPBACK_MODE_INCLUDE_TARGET_PROCESS_TREE;
    PROPVARIANT prop{};prop.vt=VT_BLOB;prop.blob.cbSize=sizeof(params);prop.blob.pBlobData=reinterpret_cast<BYTE*>(&params);
    ComPtr<IActivateAudioInterfaceAsyncOperation> operation;
    HRESULT hr=ActivateAudioInterfaceAsync(VIRTUAL_AUDIO_DEVICE_PROCESS_LOOPBACK,__uuidof(IAudioClient),&prop,activation.Get(),operation.GetAddressOf());
    if(FAILED(hr))return error("process loopback activation",hr);
    HANDLE waitActivation[]={activation->done.value,target.value,owner.value};
    if(WaitForMultipleObjects(3,waitActivation,FALSE,8000)!=WAIT_OBJECT_0)return error("activation timeout or process ended",E_ABORT);
    if(FAILED(activation->result)||!activation->client)return error("activation result",activation->result);
    auto client=activation->client;
    WAVEFORMATEX format{};format.wFormatTag=WAVE_FORMAT_PCM;format.nChannels=2;format.nSamplesPerSec=48000;
    format.wBitsPerSample=16;format.nBlockAlign=4;format.nAvgBytesPerSec=192000;
    hr=client->Initialize(AUDCLNT_SHAREMODE_SHARED,AUDCLNT_STREAMFLAGS_LOOPBACK|AUDCLNT_STREAMFLAGS_EVENTCALLBACK|AUDCLNT_STREAMFLAGS_AUTOCONVERTPCM,0,0,&format,nullptr);
    if(FAILED(hr))return error("initialize 48k stereo",hr);
    Handle ready{CreateEventW(nullptr,FALSE,FALSE,nullptr)};if(!ready.value)return error("sample event",HRESULT_FROM_WIN32(GetLastError()));
    hr=client->SetEventHandle(ready.value);if(FAILED(hr))return error("set sample event",hr);
    ComPtr<IAudioCaptureClient> capture;hr=client->GetService(IID_PPV_ARGS(capture.GetAddressOf()));if(FAILED(hr))return error("capture service",hr);
    UINT32 capacity=0;hr=client->GetBufferSize(&capacity);if(FAILED(hr)||capacity==0||capacity>480000)return error("capture buffer size",FAILED(hr)?hr:E_UNEXPECTED);
    std::vector<BYTE> pcm(static_cast<size_t>(capacity)*4,0);
    const HANDLE out=GetStdHandle(STD_OUTPUT_HANDLE);if(!out||out==INVALID_HANDLE_VALUE)return error("stdout pipe",E_HANDLE);
    hr=client->Start();if(FAILED(hr))return error("start",hr);
    std::fprintf(stderr,"AVS_LOOPBACK_READY\n");std::fflush(stderr);
    HANDLE events[]={target.value,owner.value,ready.value};int status=0;
    for(;;){
        DWORD wait=WaitForMultipleObjects(3,events,FALSE,1000);
        if(wait==WAIT_OBJECT_0||wait==WAIT_OBJECT_0+1)break;
        if(wait!=WAIT_OBJECT_0+2&&wait!=WAIT_TIMEOUT){status=error("sample wait",E_FAIL);break;}
        for(;;){
            if(WaitForSingleObject(target.value,0)!=WAIT_TIMEOUT||WaitForSingleObject(owner.value,0)!=WAIT_TIMEOUT)goto finish;
            UINT32 next=0;hr=capture->GetNextPacketSize(&next);if(FAILED(hr)){status=error("next packet",hr);goto finish;}if(!next)break;
            BYTE* data=nullptr;UINT32 frames=0;DWORD flags=0;
            hr=capture->GetBuffer(&data,&frames,&flags,nullptr,nullptr);if(FAILED(hr)){status=error("get packet",hr);goto finish;}
            bool valid=frames<=capacity&&((flags&AUDCLNT_BUFFERFLAGS_SILENT)||data||!frames);
            if(valid&&frames){if(flags&AUDCLNT_BUFFERFLAGS_SILENT)std::memset(pcm.data(),0,frames*4);else std::memcpy(pcm.data(),data,frames*4);}
            hr=capture->ReleaseBuffer(frames); // release OS packet before potentially blocking pipe write
            if(!valid||FAILED(hr)||!output(out,pcm.data(),frames*4)){status=error("PCM pipe or release",FAILED(hr)?hr:E_FAIL);goto finish;}
        }
    }
finish:
    client->Stop();return status;
}
