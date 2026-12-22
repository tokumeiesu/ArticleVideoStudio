// Consume the completed Vulkan AHardwareBuffer with EGL and render to Flutter's
// SurfaceProducer. No CPU pixel mapping. API 24 load-safe: extension functions
// are resolved dynamically and the Kotlin caller gates API 26+.
#include <jni.h>
#include <android/native_window_jni.h>
#include <android/hardware_buffer.h>
#include <EGL/egl.h>
#include <EGL/eglext.h>
#include <GLES2/gl2.h>
#include <GLES2/gl2ext.h>
#include <dlfcn.h>
#include <cstdint>
#include <cstring>
#include <string>
#ifndef EGL_NATIVE_BUFFER_ANDROID
#define EGL_NATIVE_BUFFER_ANDROID 0x3140
#endif
#ifndef EGL_RECORDABLE_ANDROID
#define EGL_RECORDABLE_ANDROID 0x3142
#endif
namespace {
struct Abi {
 void* lib=dlopen("libavs_ffi.so",RTLD_NOW|RTLD_LOCAL);
 using Open=void*(*)(const char*,char**);using Handle=uintptr_t(*)(const void*);using Close=void(*)(void*);using Free=void(*)(char*);
 Open open=lib?reinterpret_cast<Open>(dlsym(lib,"avs_next_gpu_shared_open")):nullptr;
 Handle handle=lib?reinterpret_cast<Handle>(dlsym(lib,"avs_next_gpu_shared_native_handle")):nullptr;
 Close close=lib?reinterpret_cast<Close>(dlsym(lib,"avs_next_gpu_shared_close")):nullptr;
 Free free=lib?reinterpret_cast<Free>(dlsym(lib,"avs_next_free")):nullptr;
 bool ok()const{return open&&handle&&close&&free;}
};
Abi& abi(){static Abi a;return a;}
bool extension(const char* list,const char* name){if(!list)return false;const std::string s=std::string(" ")+list+" ";return s.find(std::string(" ")+name+" ")!=std::string::npos;}
GLuint shader(GLenum type,const char* src){GLuint s=glCreateShader(type);glShaderSource(s,1,&src,nullptr);glCompileShader(s);GLint ok=0;glGetShaderiv(s,GL_COMPILE_STATUS,&ok);if(!ok){glDeleteShader(s);return 0;}return s;}
struct Draw {
 ANativeWindow* window=nullptr;EGLDisplay display=EGL_NO_DISPLAY;EGLContext ctx=EGL_NO_CONTEXT;EGLSurface surface=EGL_NO_SURFACE;EGLImageKHR image=EGL_NO_IMAGE_KHR;
 PFNEGLDESTROYIMAGEKHRPROC destroyImage=nullptr;GLuint tex=0,program=0;
 EGLConfig contextConfig=nullptr;bool current=false,completed=false;
 Draw()=default;
 Draw(const Draw&)=delete;
 Draw& operator=(const Draw&)=delete;
 ~Draw(){finish(true);}
 void forgetContext(){
  if(ctx!=EGL_NO_CONTEXT)eglDestroyContext(display,ctx);
  ctx=EGL_NO_CONTEXT;contextConfig=nullptr;program=0;
 }
 // AHB, EGLImage, imported texture and Flutter surface are per-frame. The
 // preview worker retains only its context and linked shader, never a frame.
 void finish(bool resetContext){
  if(current){if(!completed)glFinish();if(tex)glDeleteTextures(1,&tex);}
  if(image!=EGL_NO_IMAGE_KHR&&destroyImage)destroyImage(display,image);
  tex=0;image=EGL_NO_IMAGE_KHR;destroyImage=nullptr;
  if(current)eglMakeCurrent(display,EGL_NO_SURFACE,EGL_NO_SURFACE,EGL_NO_CONTEXT);
  current=false;completed=false;
  if(surface!=EGL_NO_SURFACE)eglDestroySurface(display,surface);
  surface=EGL_NO_SURFACE;
  if(window)ANativeWindow_release(window);
  window=nullptr;
  if(resetContext)forgetContext();
  // The default EGL display is also used by Flutter; never terminate it.
 }
 bool run(JNIEnv* env,jobject javaSurface,uintptr_t buffer,int w,int h,int64_t pts=-1){
  const bool encoder=pts>=0;
  if((!buffer&&!encoder)||buffer==UINTPTR_MAX||w<1||h<1||w>4096||h>4096)return false;
  window=ANativeWindow_fromSurface(env,javaSurface);if(!window)return false;
  const EGLDisplay next=eglGetDisplay(EGL_DEFAULT_DISPLAY);
  if(next!=display){forgetContext();display=next;}
  if(display==EGL_NO_DISPLAY||!eglInitialize(display,nullptr,nullptr)||!eglBindAPI(EGL_OPENGL_ES_API))return false;
  const char* ext=eglQueryString(display,EGL_EXTENSIONS);if(!extension(ext,"EGL_ANDROID_image_native_buffer")||!extension(ext,"EGL_ANDROID_get_native_client_buffer")||!extension(ext,"EGL_KHR_image_base"))return false;
  auto client=reinterpret_cast<PFNEGLGETNATIVECLIENTBUFFERANDROIDPROC>(eglGetProcAddress("eglGetNativeClientBufferANDROID"));auto create=reinterpret_cast<PFNEGLCREATEIMAGEKHRPROC>(eglGetProcAddress("eglCreateImageKHR"));destroyImage=reinterpret_cast<PFNEGLDESTROYIMAGEKHRPROC>(eglGetProcAddress("eglDestroyImageKHR"));auto target=reinterpret_cast<PFNGLEGLIMAGETARGETTEXTURE2DOESPROC>(eglGetProcAddress("glEGLImageTargetTexture2DOES"));if(!client||!create||!destroyImage||!target)return false;
  const EGLint cfgAttrs[]={EGL_SURFACE_TYPE,EGL_WINDOW_BIT,EGL_RENDERABLE_TYPE,EGL_OPENGL_ES2_BIT,EGL_RED_SIZE,8,EGL_GREEN_SIZE,8,EGL_BLUE_SIZE,8,EGL_ALPHA_SIZE,8,EGL_NONE};
  const EGLint recordAttrs[]={EGL_SURFACE_TYPE,EGL_WINDOW_BIT,EGL_RENDERABLE_TYPE,EGL_OPENGL_ES2_BIT,EGL_RED_SIZE,8,EGL_GREEN_SIZE,8,EGL_BLUE_SIZE,8,EGL_RECORDABLE_ANDROID,EGL_TRUE,EGL_NONE};
  auto presentation=reinterpret_cast<PFNEGLPRESENTATIONTIMEANDROIDPROC>(eglGetProcAddress("eglPresentationTimeANDROID"));
  if(encoder&&(!extension(ext,"EGL_ANDROID_recordable")||!extension(ext,"EGL_ANDROID_presentation_time")||!presentation))return false;
  EGLConfig cfg;EGLint count=0,visual=0;if(!eglChooseConfig(display,encoder?recordAttrs:cfgAttrs,&cfg,1,&count)||count!=1||!eglGetConfigAttrib(display,cfg,EGL_NATIVE_VISUAL_ID,&visual))return false;
  // Codec input surface has its own fixed geometry and pixel format.
  if(!encoder&&ANativeWindow_setBuffersGeometry(window,w,h,visual)!=0)return false;
  if(contextConfig!=cfg)forgetContext();
  if(ctx==EGL_NO_CONTEXT){
   const EGLint contextAttrs[]={EGL_CONTEXT_CLIENT_VERSION,2,EGL_NONE};
   ctx=eglCreateContext(display,cfg,EGL_NO_CONTEXT,contextAttrs);
   if(ctx==EGL_NO_CONTEXT)return false;contextConfig=cfg;
  }
  surface=eglCreateWindowSurface(display,cfg,window,nullptr);if(surface==EGL_NO_SURFACE||!eglMakeCurrent(display,surface,surface,ctx))return false;current=true;
  if(encoder){EGLint sw=0,sh=0;if(!eglQuerySurface(display,surface,EGL_WIDTH,&sw)||!eglQuerySurface(display,surface,EGL_HEIGHT,&sh)||sw!=w||sh!=h)return false;}
  if(!buffer){glViewport(0,0,w,h);glClearColor(0,0,0,1);glClear(GL_COLOR_BUFFER_BIT);glFinish();completed=true;return glGetError()==GL_NO_ERROR&&presentation(display,surface,pts*1000)==EGL_TRUE&&eglSwapBuffers(display,surface)==EGL_TRUE;}
  if(!extension(reinterpret_cast<const char*>(glGetString(GL_EXTENSIONS)),"GL_OES_EGL_image"))return false;
  EGLClientBuffer cb=client(reinterpret_cast<AHardwareBuffer*>(buffer));if(!cb)return false;const EGLint attrs[]={EGL_IMAGE_PRESERVED_KHR,EGL_TRUE,EGL_NONE};image=create(display,EGL_NO_CONTEXT,EGL_NATIVE_BUFFER_ANDROID,cb,attrs);if(image==EGL_NO_IMAGE_KHR)return false;
  glGenTextures(1,&tex);glBindTexture(GL_TEXTURE_2D,tex);target(GL_TEXTURE_2D,image);glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_MIN_FILTER,GL_LINEAR);glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_MAG_FILTER,GL_LINEAR);glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_WRAP_S,GL_CLAMP_TO_EDGE);glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_WRAP_T,GL_CLAMP_TO_EDGE);if(glGetError()!=GL_NO_ERROR)return false;
  if(!program){
   const auto vs=shader(GL_VERTEX_SHADER,"attribute vec2 p; attribute vec2 uv; varying vec2 v; void main(){gl_Position=vec4(p,0.,1.);v=uv;}");
   const auto fs=shader(GL_FRAGMENT_SHADER,"precision mediump float; varying vec2 v; uniform sampler2D src; void main(){gl_FragColor=texture2D(src,v);}");
   if(vs&&fs){
    program=glCreateProgram();glAttachShader(program,vs);glAttachShader(program,fs);glBindAttribLocation(program,0,"p");glBindAttribLocation(program,1,"uv");glLinkProgram(program);
   }
   if(vs)glDeleteShader(vs);if(fs)glDeleteShader(fs);
   GLint ok=0;if(program)glGetProgramiv(program,GL_LINK_STATUS,&ok);
   if(!ok)return false;
  }
  // Vulkan row zero is the top row; GLES window origin is bottom left.
  const GLfloat vertices[]={-1,-1,0,1, 1,-1,1,1, -1,1,0,0, 1,1,1,0};
  glViewport(0,0,w,h);glUseProgram(program);glActiveTexture(GL_TEXTURE0);glBindTexture(GL_TEXTURE_2D,tex);glUniform1i(glGetUniformLocation(program,"src"),0);glEnableVertexAttribArray(0);glEnableVertexAttribArray(1);glVertexAttribPointer(0,2,GL_FLOAT,GL_FALSE,4*sizeof(GLfloat),vertices);glVertexAttribPointer(1,2,GL_FLOAT,GL_FALSE,4*sizeof(GLfloat),vertices+2);glDrawArrays(GL_TRIANGLE_STRIP,0,4);glFinish();completed=true;if(glGetError()!=GL_NO_ERROR)return false;
  if(encoder&&presentation(display,surface,pts*1000)!=EGL_TRUE)return false;
  return eglSwapBuffers(display,surface)==EGL_TRUE;
 }
};
jlong open(JNIEnv* env,jobject,jbyteArray bytes){if(!bytes||!abi().ok())return 0;const auto n=env->GetArrayLength(bytes);if(n<=0||n>2*1024*1024)return 0;std::string s(static_cast<size_t>(n),'\0');env->GetByteArrayRegion(bytes,0,n,reinterpret_cast<jbyte*>(&s[0]));if(env->ExceptionCheck()||s.find('\0')!=std::string::npos)return 0;char* err=nullptr;void* owner=abi().open(s.c_str(),&err);if(err)abi().free(err);return reinterpret_cast<jlong>(owner);}
jboolean draw(JNIEnv* env,jobject,jlong owner,jobject surface,jint w,jint h){if(!owner||!surface||!abi().ok())return JNI_FALSE;static thread_local Draw preview;
 const bool ok=preview.run(env,surface,abi().handle(reinterpret_cast<void*>(owner)),w,h);
 preview.finish(!ok);return ok?JNI_TRUE:JNI_FALSE;}
jboolean drawEncoder(JNIEnv* env,jobject,jlong owner,jobject surface,jint w,jint h,jlong pts){
 if(!surface||pts<0||pts>INT64_MAX/1000||!abi().ok())return JNI_FALSE;
 const uintptr_t buffer=owner?abi().handle(reinterpret_cast<void*>(owner)):0;
 if(owner&&!buffer)return JNI_FALSE;Draw d;return d.run(env,surface,buffer,w,h,pts)?JNI_TRUE:JNI_FALSE;
}
void close(JNIEnv*,jobject,jlong owner){if(owner&&abi().ok())abi().close(reinterpret_cast<void*>(owner));}
}
extern "C" JNIEXPORT jint JNICALL JNI_OnLoad(JavaVM* vm,void*){JNIEnv* env=nullptr;if(vm->GetEnv(reinterpret_cast<void**>(&env),JNI_VERSION_1_6)!=JNI_OK)return JNI_ERR;jclass cls=env->FindClass(AVS_JNI_CLASS);if(!cls)return JNI_ERR;JNINativeMethod methods[]={{const_cast<char*>("open"),const_cast<char*>("([B)J"),reinterpret_cast<void*>(open)},{const_cast<char*>("draw"),const_cast<char*>("(JLandroid/view/Surface;II)Z"),reinterpret_cast<void*>(draw)},{const_cast<char*>("drawEncoder"),const_cast<char*>("(JLandroid/view/Surface;IIJ)Z"),reinterpret_cast<void*>(drawEncoder)},{const_cast<char*>("close"),const_cast<char*>("(J)V"),reinterpret_cast<void*>(close)}};return env->RegisterNatives(cls,methods,4)==JNI_OK?JNI_VERSION_1_6:JNI_ERR;}
