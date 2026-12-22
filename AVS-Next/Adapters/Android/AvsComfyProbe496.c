/* JNI adapter for the app-owned disposable Python probe service only. */
#include <jni.h>
#include <stdlib.h>
#include <string.h>
#ifndef AVS_JNI_CLASS
#error AVS_JNI_CLASS required
#endif
extern char *avs_python_compile_graph(const char *,const char *,const char *);
extern void avs_python_free(char *);
static char *bytes(JNIEnv *env,jbyteArray a,jsize limit) {
    if (!a) return NULL;
    jsize n=(*env)->GetArrayLength(env,a);
    if(n<1||n>limit)return NULL;
    char *p=malloc((size_t)n+1);if(!p)return NULL;
    (*env)->GetByteArrayRegion(env,a,0,n,(jbyte*)p);
    if((*env)->ExceptionCheck(env)||memchr(p,0,n)){free(p);return NULL;}
    p[n]=0;return p;
}
static jbyteArray run(JNIEnv *env,jobject self,jbyteArray h,jbyteArray s,jbyteArray r) {
    (void)self;
    char *home=bytes(env,h,8192),*source=bytes(env,s,200000),*req=bytes(env,r,150000);
    char *out=home&&source&&req?avs_python_compile_graph(home,source,req):NULL;
    free(home);free(source);free(req);
    if(!out)return NULL;
    size_t n=strlen(out);jbyteArray result=NULL;
    if(n>0&&n<=150000){result=(*env)->NewByteArray(env,(jsize)n);if(result)(*env)->SetByteArrayRegion(env,result,0,(jsize)n,(jbyte*)out);}
    avs_python_free(out);return result;
}
JNIEXPORT jint JNICALL JNI_OnLoad(JavaVM *vm,void *reserved) {
    (void)reserved;JNIEnv *env=NULL;
    if((*vm)->GetEnv(vm,(void**)&env,JNI_VERSION_1_6)!=JNI_OK)return JNI_ERR;
    jclass c=(*env)->FindClass(env,AVS_JNI_CLASS);if(!c)return JNI_ERR;
    JNINativeMethod m={"runNative","([B[B[B)[B",(void*)run};
    if((*env)->RegisterNatives(env,c,&m,1)!=JNI_OK)return JNI_ERR;
    return JNI_VERSION_1_6;
}
