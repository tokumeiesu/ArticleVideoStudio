// Experimental D3D12 -> D3D11 -> Flutter external texture consumer.
// The producer has completed its GPU copy before the NT handle is borrowed.
#include "AvsGpuPreview381.h"
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>
#include <flutter/texture_registrar.h>
#include <d3d11_1.h>
#include <wrl/client.h>
#include <map>
#include <memory>
#include <mutex>
#include <variant>
using Microsoft::WRL::ComPtr;
namespace {
using V=flutter::EncodableValue;using Map=flutter::EncodableMap;
int64_t number(const Map& m,const char* key){auto i=m.find(V(key));if(i==m.end())return -1;if(auto p=std::get_if<int32_t>(&i->second))return *p;if(auto p=std::get_if<int64_t>(&i->second))return *p;return -1;}
struct Entry {
 std::mutex lock;ComPtr<ID3D11Texture2D> current,staged;FlutterDesktopGpuSurfaceDescriptor descriptor{};std::unique_ptr<flutter::TextureVariant> texture;
 const FlutterDesktopGpuSurfaceDescriptor* frame(){std::lock_guard<std::mutex> guard(lock);if(!current)return nullptr;D3D11_TEXTURE2D_DESC d{};current->GetDesc(&d);current->AddRef();descriptor={};descriptor.struct_size=sizeof(descriptor);descriptor.handle=current.Get();descriptor.width=descriptor.visible_width=d.Width;descriptor.height=descriptor.visible_height=d.Height;descriptor.format=kFlutterDesktopPixelFormatRGBA8888;descriptor.release_context=current.Get();descriptor.release_callback=[](void* p){static_cast<ID3D11Texture2D*>(p)->Release();};return &descriptor;}
};
class Preview final:public flutter::Plugin {
 flutter::PluginRegistrarWindows* registrar_;flutter::TextureRegistrar* textures_;std::unique_ptr<flutter::MethodChannel<V>> channel_;ComPtr<ID3D11Device1> device_;LUID adapter_luid_{};std::map<int64_t,std::shared_ptr<Entry>> entries_;
 bool initialize(){if(device_)return true;ComPtr<IDXGIAdapter> adapter;if(!registrar_->GetGraphicsAdapter(adapter.GetAddressOf())||!adapter)return false;ComPtr<ID3D11Device> base;HRESULT hr=D3D11CreateDevice(adapter.Get(),D3D_DRIVER_TYPE_UNKNOWN,nullptr,D3D11_CREATE_DEVICE_BGRA_SUPPORT,nullptr,0,D3D11_SDK_VERSION,base.GetAddressOf(),nullptr,nullptr);DXGI_ADAPTER_DESC desc{};if(FAILED(hr)||!base||FAILED(adapter->GetDesc(&desc))||FAILED(base.As(&device_)))return false;adapter_luid_=desc.AdapterLuid;return true;}
 void close(int64_t id){auto it=entries_.find(id);if(it==entries_.end())return;auto entry=it->second;entries_.erase(it);textures_->UnregisterTexture(id,[entry](){/* keep callback target alive through raster unregister */});}
 public:explicit Preview(flutter::PluginRegistrarWindows* r):registrar_(r),textures_(r->texture_registrar()){
  channel_=std::make_unique<flutter::MethodChannel<V>>(r->messenger(),"avs.gpu.preview381",&flutter::StandardMethodCodec::GetInstance());channel_->SetMethodCallHandler([this](const auto& call,auto result){
   const auto& method=call.method_name();if(method=="create"){
    if(entries_.size()>=4||!initialize()){result->Error("unsupported","D3D11 adapter unavailable");return;}
    auto entry=std::make_shared<Entry>();auto* ptr=entry.get();entry->texture=std::make_unique<flutter::TextureVariant>(flutter::GpuSurfaceTexture(kFlutterDesktopGpuSurfaceTypeD3d11Texture2D,[ptr](size_t,size_t){return ptr->frame();}));int64_t id=textures_->RegisterTexture(entry->texture.get());if(id<0){result->Error("register","GPU texture registration failed");return;}entries_[id]=entry;result->Success(V(id));return;
   }
   if(method=="adapter764"){
    if(!initialize()){result->Error("unsupported","D3D11 adapter unavailable");return;}
    result->Success(V(flutter::EncodableList{V(static_cast<int64_t>(adapter_luid_.LowPart)),V(static_cast<int64_t>(static_cast<uint32_t>(adapter_luid_.HighPart)))}));return;
   }
   auto args=std::get_if<Map>(call.arguments());if(!args){result->Error("args");return;}const auto id=number(*args,"id");auto i=entries_.find(id);if(i==entries_.end()){if(method=="close")result->Success(V(true));else result->Error("closed");return;}
   auto entry=i->second;if(method=="close"){close(id);result->Success(V(true));return;}
   if(method=="stage"){
    auto raw=number(*args,"handle"),w=number(*args,"width"),h=number(*args,"height");if(raw<=0||w<1||h<1||w>4096||h>4096||w*h>4194304){result->Success(V(false));return;}
    if(number(*args,"adapterLow764")!=static_cast<int64_t>(adapter_luid_.LowPart)||
       number(*args,"adapterHigh764")!=static_cast<int64_t>(static_cast<uint32_t>(adapter_luid_.HighPart))){result->Success(V(false));return;}
    ComPtr<ID3D11Texture2D> resource;HRESULT hr=device_->OpenSharedResource1(reinterpret_cast<HANDLE>(static_cast<uintptr_t>(raw)),IID_PPV_ARGS(resource.GetAddressOf()));if(FAILED(hr)||!resource){result->Success(V(false));return;}
    D3D11_TEXTURE2D_DESC d{};resource->GetDesc(&d);if(d.Width!=static_cast<UINT>(w)||d.Height!=static_cast<UINT>(h)||d.Format!=DXGI_FORMAT_R8G8B8A8_UNORM||d.SampleDesc.Count!=1||d.ArraySize!=1||d.MipLevels!=1){result->Success(V(false));return;}
    {std::lock_guard<std::mutex> guard(entry->lock);if(entry->staged){result->Success(V(false));return;}entry->staged=std::move(resource);}result->Success(V(true));return;
   }
   if(method=="discard"){std::lock_guard<std::mutex> guard(entry->lock);entry->staged.Reset();result->Success(V(true));return;}
   if(method=="commit"){{std::lock_guard<std::mutex> guard(entry->lock);if(!entry->staged){result->Success(V(false));return;}entry->current=std::move(entry->staged);}result->Success(V(textures_->MarkTextureFrameAvailable(id)));return;}
   result->NotImplemented();
  });
 }
 ~Preview()override{channel_->SetMethodCallHandler(nullptr);while(!entries_.empty())close(entries_.begin()->first);}
};
}
void RegisterAvsGpuPreview381(FlutterDesktopPluginRegistrarRef raw){auto* registrar=flutter::PluginRegistrarManager::GetInstance()->GetRegistrar<flutter::PluginRegistrarWindows>(raw);registrar->AddPlugin(std::make_unique<Preview>(registrar));}
