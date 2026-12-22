// Developer smoke: an actual D3D12 compositor frame must open on D3D11
// after the producer closes its handle. CPU readback here is for assertion only.
#include <windows.h>
#include <d3d11_1.h>
#include <dxgi1_2.h>
#include <wrl/client.h>
#include <iostream>
#include <string>
#include <stdexcept>
using Microsoft::WRL::ComPtr;
static void need(bool yes,const char* message){if(!yes)throw std::runtime_error(message);}
static std::string json_path(std::wstring_view path){
 int n=WideCharToMultiByte(CP_UTF8,WC_ERR_INVALID_CHARS,path.data(),(int)path.size(),nullptr,0,nullptr,nullptr);
 need(n>0,"UTF-8 path");std::string u(n,' ');WideCharToMultiByte(CP_UTF8,WC_ERR_INVALID_CHARS,path.data(),(int)path.size(),u.data(),n,nullptr,nullptr);
 std::string result;for(char c:u){if(c=='\\'||c=='"')result+='\\';result+=c;}return result;
}
int wmain(int argc,wchar_t** argv){
 try{
  need(argc==3,"usage: gpu-smoke avs_ffi.dll fixture.png");
  auto lib=LoadLibraryW(argv[1]);need(lib!=nullptr,"load AVS native library");
  using Open=void*(*)(const char*,char**);using Handle=uintptr_t(*)(const void*);
  using Info=char*(*)(const void*);using Close=void(*)(void*);using Free=void(*)(char*);
  auto open=reinterpret_cast<Open>(GetProcAddress(lib,"avs_next_gpu_shared_open"));
  auto handle=reinterpret_cast<Handle>(GetProcAddress(lib,"avs_next_gpu_shared_native_handle"));
  auto info=reinterpret_cast<Info>(GetProcAddress(lib,"avs_next_gpu_shared_info"));
  auto close=reinterpret_cast<Close>(GetProcAddress(lib,"avs_next_gpu_shared_close"));
  auto release=reinterpret_cast<Free>(GetProcAddress(lib,"avs_next_free"));
  need(open&&handle&&info&&close&&release,"AVS shared ABI");
  ComPtr<IDXGIFactory1> factory;need(SUCCEEDED(CreateDXGIFactory1(IID_PPV_ARGS(&factory))),"DXGI factory");
  ComPtr<IDXGIAdapter1> adapter;
  for(UINT i=0;factory->EnumAdapters1(i,&adapter)==S_OK;++i){
   DXGI_ADAPTER_DESC1 d{};adapter->GetDesc1(&d);
   if(d.VendorId==0x10de&&!(d.Flags&DXGI_ADAPTER_FLAG_SOFTWARE))break;
   adapter.Reset();
  }
  need(adapter.Get()!=nullptr,"NVIDIA hardware DXGI adapter");
  DXGI_ADAPTER_DESC1 desc{};need(SUCCEEDED(adapter->GetDesc1(&desc)),"DXGI descriptor");
  std::wcout<<L"Hardware: "<<desc.Description<<std::endl;
  const uint32_t lo=desc.AdapterLuid.LowPart,hi=static_cast<uint32_t>(desc.AdapterLuid.HighPart);
  auto request=[&](uint32_t a,uint32_t b){
   return std::string("{\"width\":65,\"height\":33,\"layers\":[{\"path\":\"")+json_path(argv[2])+"\",\"transform\":{\"x\":0,\"y\":0,\"scale\":1,\"rotation\":0,\"opacity\":1}}],\"adapter_luid764\":["+std::to_string(a)+","+std::to_string(b)+"]}";
  };
  char *err=nullptr;void* no=open(request(UINT32_MAX,UINT32_MAX).c_str(),&err);
  need(!no&&err&&std::string(err).find("preview consumer")!=std::string::npos,"foreign adapter must not render");
  release(err);err=nullptr;
  void* owner=open(request(lo,hi).c_str(),&err);
  if(!owner&&err){std::cerr<<err<<std::endl;release(err);}
  need(owner!=nullptr,"matching adapter rendered");
  char* meta=info(owner);need(meta!=nullptr,"metadata");std::string json(meta);release(meta);
  std::cout<<json<<std::endl;
  need(json.find("\"cpu_readback\":false")!=std::string::npos&&json.find("\"zero_copy\":false")!=std::string::npos&&json.find("\"gpu_copies\":1")!=std::string::npos,"native transfer contract");
  need(json.find("\"adapter_luid\":["+std::to_string(lo)+","+std::to_string(hi)+"]")!=std::string::npos,"producer and consumer LUID equality");
  ComPtr<ID3D11Device> base;ComPtr<ID3D11DeviceContext> ctx;
  need(SUCCEEDED(D3D11CreateDevice(adapter.Get(),D3D_DRIVER_TYPE_UNKNOWN,nullptr,D3D11_CREATE_DEVICE_BGRA_SUPPORT,nullptr,0,D3D11_SDK_VERSION,&base,nullptr,&ctx)),"D3D11 device");
  ComPtr<ID3D11Device1> device;need(SUCCEEDED(base.As(&device)),"D3D11.1 device");
  ComPtr<ID3D11Texture2D> texture;auto hr=device->OpenSharedResource1(reinterpret_cast<HANDLE>(handle(owner)),IID_PPV_ARGS(&texture));close(owner);
  if(FAILED(hr))std::cerr<<"D3D11 import HRESULT 0x"<<std::hex<<static_cast<uint32_t>(hr)<<std::dec<<std::endl;
  need(SUCCEEDED(hr)&&texture.Get()!=nullptr,"D3D11 imported real D3D12 texture");
  D3D11_TEXTURE2D_DESC sd{};texture->GetDesc(&sd);need(sd.Width==65&&sd.Height==33&&sd.Format==DXGI_FORMAT_R8G8B8A8_UNORM,"imported format");
  sd.Usage=D3D11_USAGE_STAGING;sd.CPUAccessFlags=D3D11_CPU_ACCESS_READ;sd.BindFlags=0;sd.MiscFlags=0;
  ComPtr<ID3D11Texture2D> staging;need(SUCCEEDED(device->CreateTexture2D(&sd,nullptr,&staging)),"validation staging texture");
  ctx->CopyResource(staging.Get(),texture.Get());
  D3D11_MAPPED_SUBRESOURCE mapped{};
  need(SUCCEEDED(ctx->Map(staging.Get(),0,D3D11_MAP_READ,0,&mapped)),"validation map");
  auto* center=static_cast<uint8_t*>(mapped.pData)+16*mapped.RowPitch+32*4;
  const bool pixels=center[0]==52&&center[1]==96&&center[2]==180&&center[3]==255;
  ctx->Unmap(staging.Get(),0);
  need(pixels,"known fixture center");
  std::cout<<"PASS matched GPU, rejected wrong LUID, imported texture after owner close, exact RGBA"<<std::endl;
  return 0;
 }catch(const std::exception& e){std::cerr<<e.what()<<std::endl;return 1;}
}

