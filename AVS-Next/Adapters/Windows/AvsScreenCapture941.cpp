
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <dwmapi.h>
#include <cstdio>
#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <algorithm>
#include <fcntl.h>
#include <io.h>

constexpr int width=768,height=432;
struct Surface {
  HDC dc=nullptr;
  HBITMAP bitmap=nullptr;
  HGDIOBJ previous=nullptr;
  unsigned char* bytes=nullptr;
  int w=0,h=0;
  ~Surface(){reset();}
  void reset(){
    if(dc&&previous)SelectObject(dc,previous);
    if(bitmap)DeleteObject(bitmap);
    if(dc)DeleteDC(dc);
    dc=nullptr;bitmap=nullptr;previous=nullptr;bytes=nullptr;
  }
  bool resize(HDC reference,int x,int y){
    if(dc&&bytes&&x==w&&y==h)return true;
    reset();w=x;h=y;
    BITMAPINFO bi{};bi.bmiHeader.biSize=sizeof(BITMAPINFOHEADER);
    bi.bmiHeader.biWidth=x;bi.bmiHeader.biHeight=-y;bi.bmiHeader.biPlanes=1;
    bi.bmiHeader.biBitCount=32;bi.bmiHeader.biCompression=BI_RGB;
    void* bits=nullptr;
    dc=CreateCompatibleDC(reference);
    bitmap=CreateDIBSection(reference,&bi,DIB_RGB_COLORS,&bits,nullptr,0);
    bytes=static_cast<unsigned char*>(bits);
    if(!dc||!bitmap||!bytes)return false;
    previous=SelectObject(dc,bitmap);return previous&&previous!=HGDI_ERROR;
  }
};
int wmain(int argc,wchar_t** argv){
  if(argc!=3)return 2;
  const auto h=wcstoull(argv[1],nullptr,10);
  const auto expected=wcstoul(argv[2],nullptr,10);
  HWND target=reinterpret_cast<HWND>(static_cast<uintptr_t>(h));
  const bool desktop=h==0&&expected==0;
  if(!desktop&&(!target||!expected||expected==GetCurrentProcessId()))return 2;
  SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2);
  _setmode(_fileno(stdout),_O_BINARY);
  HDC screen=GetDC(nullptr);
  if(!screen)return 3;
  Surface out,win;
  int status=0;
  if(!out.resize(screen,width,height)){ReleaseDC(nullptr,screen);return 4;}
  while(true){
    const auto start=GetTickCount64();
    RECT box{};
    if(desktop){
      const auto x=GetSystemMetrics(SM_XVIRTUALSCREEN),y=GetSystemMetrics(SM_YVIRTUALSCREEN);
      box={x,y,x+GetSystemMetrics(SM_CXVIRTUALSCREEN),y+GetSystemMetrics(SM_CYVIRTUALSCREEN)};
    }else{
      DWORD pid=0,cloak=0, affinity=0;
      if(!GetWindowThreadProcessId(target,&pid)||pid!=expected||!IsWindowVisible(target)||IsIconic(target)||
         (SUCCEEDED(DwmGetWindowAttribute(target,DWMWA_CLOAKED,&cloak,sizeof(cloak)))&&cloak)||
         (GetWindowDisplayAffinity(target,&affinity)&&affinity!=WDA_NONE)||!GetWindowRect(target,&box)){status=5;break;}
    }
    const int w=box.right-box.left, h=box.bottom-box.top;
    if(w<=0||h<=0||w>12288||h>12288||static_cast<uint64_t>(w)*h>64000000){status=6;break;}
    std::memset(out.bytes,0,width*height*4);
    const double ratio=std::min(static_cast<double>(width)/w,static_cast<double>(height)/h);
    const int ow=std::max(1,static_cast<int>(w*ratio)),oh=std::max(1,static_cast<int>(h*ratio));
    SetStretchBltMode(out.dc,HALFTONE);SetBrushOrgEx(out.dc,0,0,nullptr);
    BOOL ok=FALSE;
    if(desktop){
      ok=StretchBlt(out.dc,(width-ow)/2,(height-oh)/2,ow,oh,screen,box.left,box.top,w,h,SRCCOPY|CAPTUREBLT);
    }else if(win.resize(screen,w,h)){
      // Print only the chosen window. Never substitute the desktop or a crop.
      std::memset(win.bytes,0,static_cast<size_t>(w)*h*4);
      DWORD_PTR responsive=0;
      if(!SendMessageTimeoutW(target,WM_NULL,0,0,SMTO_ABORTIFHUNG|SMTO_BLOCK,200,&responsive)){status=7;break;}
      if(PrintWindow(target,win.dc,2)){
        ok=StretchBlt(out.dc,(width-ow)/2,(height-oh)/2,ow,oh,win.dc,0,0,w,h,SRCCOPY);
      }
    }
    if(!ok){status=8;break;}
    GdiFlush();
    for(int i=0;i<width*height*4;i+=4){std::swap(out.bytes[i],out.bytes[i+2]);out.bytes[i+3]=255;}
    if(std::fwrite(out.bytes,1,width*height*4,stdout)!=width*height*4||std::fflush(stdout))break;
    const auto time=GetTickCount64()-start;
    if(time<33)Sleep(static_cast<DWORD>(33-time));
  }
  ReleaseDC(nullptr,screen);return status;
}
