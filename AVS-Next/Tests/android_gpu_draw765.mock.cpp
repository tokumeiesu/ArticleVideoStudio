#include <cassert>
#include <cstdint>
#include <string>
#include <iostream>
using JNIEnv=void;using jobject=void*;using EGLint=int;using EGLDisplay=void*;using EGLContext=void*;using EGLSurface=void*;using EGLImageKHR=void*;using EGLConfig=void*;using EGLClientBuffer=void*;using ANativeWindow=int;using AHardwareBuffer=void;using GLuint=unsigned;using GLenum=unsigned;using GLint=int;using GLfloat=float;
constexpr auto EGL_NO_DISPLAY=nullptr;constexpr auto EGL_NO_CONTEXT=nullptr;constexpr auto EGL_NO_SURFACE=nullptr;constexpr auto EGL_NO_IMAGE_KHR=nullptr;
constexpr int EGL_DEFAULT_DISPLAY=0,EGL_OPENGL_ES_API=1,EGL_EXTENSIONS=2,EGL_SURFACE_TYPE=3,EGL_WINDOW_BIT=4,EGL_RENDERABLE_TYPE=5,EGL_OPENGL_ES2_BIT=6,EGL_RED_SIZE=7,EGL_GREEN_SIZE=8,EGL_BLUE_SIZE=9,EGL_ALPHA_SIZE=10,EGL_NONE=11,EGL_RECORDABLE_ANDROID=12,EGL_TRUE=1,EGL_NATIVE_VISUAL_ID=13,EGL_CONTEXT_CLIENT_VERSION=14,EGL_WIDTH=15,EGL_HEIGHT=16,EGL_IMAGE_PRESERVED_KHR=17,EGL_NATIVE_BUFFER_ANDROID=18;
constexpr int GL_COLOR_BUFFER_BIT=1,GL_NO_ERROR=0,GL_EXTENSIONS=1,GL_TEXTURE_2D=2,GL_TEXTURE_MIN_FILTER=3,GL_LINEAR=4,GL_TEXTURE_MAG_FILTER=5,GL_TEXTURE_WRAP_S=6,GL_CLAMP_TO_EDGE=7,GL_TEXTURE_WRAP_T=8,GL_VERTEX_SHADER=9,GL_FRAGMENT_SHADER=10,GL_LINK_STATUS=11,GL_TEXTURE0=12,GL_FLOAT=13,GL_FALSE=0,GL_TRIANGLE_STRIP=14;
int created=0,destroyed=0,programs=0,waits=0,imports=0,importDeleted=0,surfaces=0,surfaceDeleted=0,windows=0,windowReleased=0,swaps=0,shaderCompiles=0;
bool failSwap=false;void* config=(void*)1;
ANativeWindow* ANativeWindow_fromSurface(JNIEnv*,jobject){static int w;windows++;return &w;}
void ANativeWindow_release(ANativeWindow*){windowReleased++;}
int ANativeWindow_setBuffersGeometry(ANativeWindow*,int,int,int){return 0;}
EGLDisplay eglGetDisplay(int){return (void*)2;}
template<class...A> bool eglInitialize(A...){return true;}
template<class...A> bool eglBindAPI(A...){return true;}
const char* eglQueryString(EGLDisplay,int){return "EGL_ANDROID_image_native_buffer EGL_ANDROID_get_native_client_buffer EGL_KHR_image_base EGL_ANDROID_recordable EGL_ANDROID_presentation_time";}
int eglChooseConfig(EGLDisplay,const EGLint*,EGLConfig* cfg,int,EGLint* count){*cfg=config;*count=1;return 1;}
int eglGetConfigAttrib(EGLDisplay,EGLConfig,int,EGLint* v){*v=1;return 1;}
EGLContext eglCreateContext(EGLDisplay,EGLConfig,EGLContext,const EGLint*){created++;return (void*)3;}
EGLSurface eglCreateWindowSurface(EGLDisplay,EGLConfig,ANativeWindow*,const EGLint*){surfaces++;return(void*)4;}
template<class...A> bool eglMakeCurrent(A...){return true;}
template<class...A> void eglDestroySurface(A...){surfaceDeleted++;}
template<class...A> void eglDestroyContext(A...){destroyed++;}
int eglQuerySurface(EGLDisplay,EGLSurface,int,EGLint* v){*v=32;return 1;}
int eglSwapBuffers(EGLDisplay,EGLSurface){swaps++;return !failSwap;}
EGLClientBuffer fakeClient(AHardwareBuffer*){return (void*)5;}
EGLImageKHR fakeCreate(EGLDisplay,EGLContext,EGLint,EGLClientBuffer,const EGLint*){imports++;return(void*)6;}
void fakeDestroy(EGLDisplay,EGLImageKHR){importDeleted++;}
void fakeTarget(GLenum,EGLImageKHR){}
int fakePresent(EGLDisplay,EGLSurface,int64_t){return 1;}
using PFNEGLGETNATIVECLIENTBUFFERANDROIDPROC=decltype(&fakeClient);using PFNEGLCREATEIMAGEKHRPROC=decltype(&fakeCreate);using PFNEGLDESTROYIMAGEKHRPROC=decltype(&fakeDestroy);using PFNGLEGLIMAGETARGETTEXTURE2DOESPROC=decltype(&fakeTarget);using PFNEGLPRESENTATIONTIMEANDROIDPROC=decltype(&fakePresent);
void* eglGetProcAddress(const char* name){const std::string n(name);if(n=="eglGetNativeClientBufferANDROID")return (void*)&fakeClient;if(n=="eglCreateImageKHR")return (void*)&fakeCreate;if(n=="eglDestroyImageKHR")return (void*)&fakeDestroy;if(n=="glEGLImageTargetTexture2DOES")return (void*)&fakeTarget;if(n=="eglPresentationTimeANDROID")return (void*)&fakePresent;return nullptr;}
bool extension(const char* list,const char* name){return std::string(list).find(name)!=std::string::npos;}
GLuint shader(GLenum,const char*){return ++shaderCompiles;}
const char* glGetString(GLenum){return "GL_OES_EGL_image";}
int glGetError(){return GL_NO_ERROR;}
void glGenTextures(int,GLuint* t){*t=1;}
void glFinish(){waits++;}
GLuint glCreateProgram(){return ++programs;}
void glGetProgramiv(GLuint,GLenum,GLint* ok){*ok=1;}
int glGetUniformLocation(GLuint,const char*){return 0;}
#define STUB(name) template<class...A> void name(A...){}
STUB(glDeleteTextures) STUB(glViewport) STUB(glClearColor) STUB(glClear) STUB(glBindTexture) STUB(glTexParameteri) STUB(glAttachShader) STUB(glBindAttribLocation) STUB(glLinkProgram) STUB(glDeleteShader) STUB(glUseProgram) STUB(glActiveTexture) STUB(glUniform1i) STUB(glEnableVertexAttribArray) STUB(glVertexAttribPointer) STUB(glDrawArrays)
__PRODUCTION_DRAW__
int main(){
 {Draw d;
  auto frame=[&](){bool ok=d.run(nullptr,(void*)10,123,32,32);d.finish(!ok);return ok;};
  for(int i=0;i<3;i++)assert(frame());
  assert(created==1&&programs==1&&shaderCompiles==2&&waits==3);
  assert(imports==3&&importDeleted==3&&surfaces==3&&surfaceDeleted==3&&windows==3&&windowReleased==3);
  failSwap=true;assert(!frame());assert(destroyed==1&&waits==4);
  failSwap=false;assert(frame());assert(created==2&&programs==2);
  config=(void*)42;assert(frame());assert(created==3&&destroyed==2&&programs==3);
 }
 assert(destroyed==3&&imports==importDeleted&&surfaces==surfaceDeleted&&windows==windowReleased&&waits==6);
 std::cout<<"PASS: production Draw, context/shader reuse, per-frame releases, failure reset and config reset (mock EGL)"<<std::endl;
}
