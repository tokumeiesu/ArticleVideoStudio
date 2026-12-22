// JNI adapter only: Core owns the RGBA destination and decoder lifetime.
#include <jni.h>
#include <stdint.h>
#include <stddef.h>
#include <stdlib.h>
#include <string.h>
#ifndef AVS_JNI_CLASS
#error AVS_JNI_CLASS must be the generated runner class path
#endif
static JavaVM* vm;
static jclass reader;
static jmethodID open_id,open_at_id,read_id,close_id;
struct Env {
    JNIEnv* e=nullptr; bool attached=false;
    Env(){if(!vm)return;int r=vm->GetEnv(reinterpret_cast<void**>(&e),JNI_VERSION_1_6);if(r==JNI_EDETACHED){
#ifdef __ANDROID__
        attached=vm->AttachCurrentThread(&e,nullptr)==JNI_OK;
#else
        attached=vm->AttachCurrentThread(reinterpret_cast<void**>(&e),nullptr)==JNI_OK;
#endif
        if(!attached)e=nullptr;
    }else if(r!=JNI_OK)e=nullptr;}
    ~Env(){if(attached)vm->DetachCurrentThread();}
};
static bool failed(JNIEnv* e){if(!e->ExceptionCheck())return false;e->ExceptionClear();return true;}
extern "C" JNIEXPORT jint JNICALL JNI_OnLoad(JavaVM* v,void*){
    JNIEnv* e=nullptr;if(v->GetEnv(reinterpret_cast<void**>(&e),JNI_VERSION_1_6)!=JNI_OK)return JNI_ERR;
    jclass local=e->FindClass(AVS_JNI_CLASS);if(failed(e)||!local)return JNI_ERR;
    open_id=e->GetStaticMethodID(local,"open","([BII)L" AVS_JNI_CLASS ";");
    if(failed(e)||!open_id)return JNI_ERR;
    open_at_id=e->GetStaticMethodID(local,"openAt","([BIIJ)L" AVS_JNI_CLASS ";");if(failed(e))open_at_id=nullptr;
    read_id=e->GetMethodID(local,"read","(Ljava/nio/ByteBuffer;)J");if(failed(e)||!read_id)return JNI_ERR;
    close_id=e->GetMethodID(local,"close","()V");if(failed(e)||!close_id)return JNI_ERR;
    reader=static_cast<jclass>(e->NewGlobalRef(local));if(failed(e)||!reader)return JNI_ERR;
    vm=v;return JNI_VERSION_1_6;
}
static void* open_reader(const char* path,uint32_t w,uint32_t h,uint64_t seek){
    Env env;JNIEnv* e=env.e;if(!e||!path||!reader||!w||!h||uint64_t(w)*h>8500000)return nullptr;
    size_t len=strlen(path);if(!len||len>32768)return nullptr;
    jbyteArray bytes=e->NewByteArray(static_cast<jsize>(len));if(failed(e)||!bytes)return nullptr;
    e->SetByteArrayRegion(bytes,0,static_cast<jsize>(len),reinterpret_cast<const jbyte*>(path));
    if(failed(e)){e->DeleteLocalRef(bytes);return nullptr;}
    jobject local=seek?(open_at_id?e->CallStaticObjectMethod(reader,open_at_id,bytes,jint(w),jint(h),jlong(seek)):nullptr):e->CallStaticObjectMethod(reader,open_id,bytes,jint(w),jint(h));e->DeleteLocalRef(bytes);
    if(failed(e)||!local)return nullptr;
    jobject global=e->NewGlobalRef(local);if(failed(e)||!global){e->CallVoidMethod(local,close_id);failed(e);global=nullptr;}
    e->DeleteLocalRef(local);return global;
}
extern "C" __attribute__((visibility("default"))) void* avs_next_android_direct_open(const char* path,uint32_t w,uint32_t h){return open_reader(path,w,h,0);}
extern "C" __attribute__((visibility("default"))) void* avs_next_android_direct_open_at(const char* path,uint32_t w,uint32_t h,uint64_t seek){if(seek>3600000000000ULL)return nullptr;return open_reader(path,w,h,seek);}
extern "C" __attribute__((visibility("default"))) int avs_next_android_direct_read(void* handle,uint8_t* dst,size_t len,uint64_t* pts){
    Env env;JNIEnv* e=env.e;if(!e||!handle||!pts||(!dst&&len)||(dst&&(!len||len>34000000)))return -1;
    jobject buffer=dst?e->NewDirectByteBuffer(dst,jlong(len)):nullptr;if(failed(e)||(dst&&!buffer))return -1;
    jlong value=e->CallLongMethod(static_cast<jobject>(handle),read_id,buffer);bool error=failed(e);if(buffer)e->DeleteLocalRef(buffer);
    if(error)return -1;if(value<0)return 0;*pts=uint64_t(value);return 1;
}
extern "C" __attribute__((visibility("default"))) void avs_next_android_direct_close(void* handle){
    Env env;JNIEnv* e=env.e;if(!e||!handle)return;jobject ref=static_cast<jobject>(handle);e->CallVoidMethod(ref,close_id);failed(e);e->DeleteGlobalRef(ref);
}
