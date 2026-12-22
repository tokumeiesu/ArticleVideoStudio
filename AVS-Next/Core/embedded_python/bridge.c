/* Validation-only embedded CPython host. Not an inference backend.
 * Only bundled trusted workflow.py source may be passed by the adapter.
 * Single call at a time, same thread initializes and finalizes CPython.
 */
#include <Python.h>
#include <stdlib.h>
#include <string.h>
#include <stdio.h>
#if defined(_WIN32)
#define AVS_EXPORT __declspec(dllexport)
#else
#define AVS_EXPORT __attribute__((visibility("default")))
#endif
static char *copy_string(const char *s) {
    size_t n = strlen(s)+1; char *p = malloc(n); if(p) memcpy(p,s,n); return p;
}
AVS_EXPORT void avs_python_free(char *p) { free(p); }
AVS_EXPORT unsigned avs_python_validation_abi(void) { return 1; }
AVS_EXPORT char *avs_python_compile_graph(const char *home,const char *source,const char *request) {
    if(!home || !*home || !source || !request || strlen(source)>128000 || strlen(request)>12000000 || Py_IsInitialized()) return NULL;
#ifdef AVS_PRIVATE_HOME
    PyPreConfig pre; PyPreConfig_InitIsolatedConfig(&pre); pre.utf8_mode=1;
    if(PyStatus_Exception(Py_PreInitialize(&pre))) return NULL;
#endif
    PyConfig c; PyConfig_InitIsolatedConfig(&c); c.site_import=0; c.write_bytecode=0; c.install_signal_handlers=0;
    PyStatus status=PyConfig_SetBytesString(&c,&c.home,home);
    #ifdef AVS_PRIVATE_HOME
    /* Keep the app-owned standalone host isolated from any system site or stdlib. */
    if(!PyStatus_Exception(status)) {
        c.module_search_paths_set=1;
        const char *suffixes[]={"/lib/python" AVS_PY_MINOR,"/lib/python" AVS_PY_MINOR "/lib-dynload"};
        for(int i=0;i<2 && !PyStatus_Exception(status);i++) {
            size_t n=strlen(home)+strlen(suffixes[i])+1;char *path=malloc(n);
            if(!path){status=PyStatus_NoMemory();break;}
            snprintf(path,n,"%s%s",home,suffixes[i]);wchar_t *wide=Py_DecodeLocale(path,NULL);free(path);
            if(!wide){status=PyStatus_Error("Invalid Python home");break;}
            status=PyWideStringList_Append(&c.module_search_paths,wide);PyMem_RawFree(wide);
        }
    }
#endif
    if(!PyStatus_Exception(status)) status=Py_InitializeFromConfig(&c);
    PyConfig_Clear(&c);
    if(PyStatus_Exception(status)) { if(Py_IsInitialized()) Py_FinalizeEx(); return NULL; }
    char *out=NULL;
    PyObject *globals=PyDict_New(); PyObject *exec=NULL,*arg=NULL,*result=NULL;
    if(globals && PyDict_SetItemString(globals,"__builtins__",PyEval_GetBuiltins())==0) {
        exec=PyRun_String(source,Py_file_input,globals,globals);
        if(exec) {
            PyObject *fn=PyDict_GetItemString(globals,"dispatch");
            arg=PyUnicode_FromString(request);
            if(fn && PyCallable_Check(fn) && arg) result=PyObject_CallOneArg(fn,arg);
            if(result && PyUnicode_Check(result)) {const char *s=PyUnicode_AsUTF8(result); if(s && strlen(s)<5242880) out=copy_string(s);}
        }
    }
    #ifdef AVS_PRIVATE_HOME
    if(PyErr_Occurred()) PyErr_Print();
#endif
    Py_XDECREF(result); Py_XDECREF(arg); Py_XDECREF(exec); Py_XDECREF(globals); PyErr_Clear();
    if(Py_FinalizeEx()<0) {free(out); return NULL;} return out;
}
