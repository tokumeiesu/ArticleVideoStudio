#pragma once
/* AVS expects UTF-8 at its FFI boundary, even though ORT uses UTF-16 paths on Win32. */
#ifdef _WIN32
#include <windows.h>
#include <wchar.h>
#include <stdlib.h>
typedef volatile LONG avs_aivis_atomic825;
#define AVS_AIVIS_ATOMIC_INIT825 0
static int avs_aivis_test_set825(avs_aivis_atomic825 *value) { return InterlockedExchange(value,1)!=0; }
static void avs_aivis_clear825(avs_aivis_atomic825 *value) { InterlockedExchange(value,0); }
#include <sys/stat.h>
#define AVS_AIVIS_EXPORT __declspec(dllexport)
static wchar_t *avs_aivis_wide825(const char *text) {
    if (!text || !*text) return NULL;
    int n = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, text, -1, NULL, 0);
    if (n < 2 || n > 32767) return NULL;
    wchar_t *wide = calloc((size_t)n, sizeof(wchar_t));
    if (wide && !MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, text, -1, wide, n)) {
        free(wide); wide = NULL;
    }
    return wide;
}
static void *avs_aivis_open825(const char *path) {
    /* The adapter supplies an explicit absolute drive path, never DLL-name search. */
    wchar_t *wide = avs_aivis_wide825(path);
    if (!wide) return NULL;
    size_t n = wcslen(wide);
    int drive = n >= 3 && ((wide[0]>=L'A'&&wide[0]<=L'Z')||(wide[0]>=L'a'&&wide[0]<=L'z'))
        && wide[1]==L':' && (wide[2]==L'\\'||wide[2]==L'/');
    HMODULE module=drive?LoadLibraryExW(wide, NULL, LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR | LOAD_LIBRARY_SEARCH_SYSTEM32):NULL;
    free(wide); return (void *)module;
}
static FARPROC avs_aivis_symbol825(void *handle,const char *symbol) {
    return GetProcAddress((HMODULE)handle,symbol);
}
static void avs_aivis_close825(void *handle) { FreeLibrary((HMODULE)handle); }
static int avs_aivis_model_ok825(const char *path) {
    wchar_t *wide=avs_aivis_wide825(path);
    if(!wide)return 0;
    struct _stat64 st;
    int ok=_wstat64(wide,&st)==0 && (st.st_mode&_S_IFMT)==_S_IFREG && st.st_size>=32;
    free(wide);return ok;
}
#ifdef ORT_API_VERSION
static OrtStatus *avs_aivis_model_session825(const OrtApi *a,const OrtEnv *env,const char *path,
    const OrtSessionOptions *options,OrtSession **out) {
    wchar_t *wide=avs_aivis_wide825(path);
    if(!wide)return a->CreateStatus(ORT_INVALID_ARGUMENT,"invalid UTF-8 model path");
    OrtStatus *status=a->CreateSession(env,wide,options,out);
    free(wide);return status;
}
#endif
#else
#include <dlfcn.h>
#include <sys/stat.h>
#include <stdatomic.h>
typedef atomic_flag avs_aivis_atomic825;
#define AVS_AIVIS_ATOMIC_INIT825 ATOMIC_FLAG_INIT
#define avs_aivis_test_set825 atomic_flag_test_and_set
#define avs_aivis_clear825 atomic_flag_clear
#define AVS_AIVIS_EXPORT __attribute__((visibility("default")))
#define avs_aivis_open825(path) dlopen(path,RTLD_NOW|RTLD_LOCAL)
#define avs_aivis_symbol825 dlsym
#define avs_aivis_close825 dlclose
#define avs_aivis_model_session825(a,env,path,opt,session) (a)->CreateSession((env),(path),(opt),(session))
static int avs_aivis_model_ok825(const char *model) {
    struct stat st;return model&&stat(model,&st)==0&&S_ISREG(st.st_mode)&&st.st_size>=32;
}
#endif
