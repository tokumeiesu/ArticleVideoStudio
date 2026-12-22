/* Reuses the persistent isolated initialization/GIL pattern from the
 * Avalonia ApplePythonBridge339.c. Only the app's fixed dispatcher is used.
 * Do not finalize/reinitialize iOS CPython extension modules per request. */
#include <Python.h>
#include <pthread.h>
#include <stdlib.h>
#include <stdio.h>
#include <string.h>
#ifdef __APPLE__
#include <mach-o/dyld.h>
#endif
#ifndef AVS_PY_MINOR
#define AVS_PY_MINOR "3.15"
#endif
#define EXPORT __attribute__((visibility("default")))
static pthread_mutex_t gate=PTHREAD_MUTEX_INITIALIZER;
static int initialized,failed,session_used521;
static char *bound_home;
static int initialize(const char *home){
 if(initialized)return bound_home&&strcmp(home,bound_home)==0;
 if(failed||Py_IsInitialized())return 0;
 PyPreConfig pre;PyPreConfig_InitIsolatedConfig(&pre);pre.utf8_mode=1;
 PyStatus st=Py_PreInitialize(&pre);if(PyStatus_Exception(st)){failed=1;return 0;}
 PyConfig cfg;PyConfig_InitIsolatedConfig(&cfg);
 cfg.write_bytecode=0;cfg.site_import=0;cfg.install_signal_handlers=0;cfg.parse_argv=0;
 st=PyConfig_SetBytesString(&cfg,&cfg.home,home);
#ifdef __APPLE__
 char exe[4096];uint32_t capacity=sizeof(exe);
 if(_NSGetExecutablePath(exe,&capacity)!=0)st=PyStatus_Error("Executable path too long");
 if(!PyStatus_Exception(st))st=PyConfig_SetBytesString(&cfg,&cfg.program_name,exe);
 if(!PyStatus_Exception(st))st=PyConfig_SetBytesString(&cfg,&cfg.executable,exe);
#endif
 cfg.module_search_paths_set=1;
 const char *suffixes[]={"/lib/python" AVS_PY_MINOR,"/lib/python" AVS_PY_MINOR "/lib-dynload"};
 for(int i=0;i<2&&!PyStatus_Exception(st);i++){
   size_t n=strlen(home)+strlen(suffixes[i])+1;char *p=malloc(n);
   if(!p){st=PyStatus_NoMemory();break;}
   snprintf(p,n,"%s%s",home,suffixes[i]);wchar_t *w=Py_DecodeLocale(p,NULL);free(p);
   if(!w){st=PyStatus_Error("Invalid Python home");break;}
   st=PyWideStringList_Append(&cfg.module_search_paths,w);PyMem_RawFree(w);
 }
 if(!PyStatus_Exception(st))st=Py_InitializeFromConfig(&cfg);
 PyConfig_Clear(&cfg);
 if(PyStatus_Exception(st)){failed=1;return 0;}
 // Only the signed resource bundle can provide this exact path map.
#ifdef __APPLE__
 if(PyRun_SimpleString("import _avs_ios_torch_load505; _avs_ios_torch_load505.install()")!=0){failed=1;PyEval_SaveThread();return 0;}
#endif
 bound_home=strdup(home);if(!bound_home){failed=1;PyEval_SaveThread();return 0;}
 initialized=1;PyEval_SaveThread();return 1;
}
EXPORT unsigned avs_python_validation_abi(void){return 1;}
EXPORT void avs_python_free(char *p){free(p);}
static char *run_graph(const char *home,const char *source,const char *request,int session){
 if(!home||!*home||!source||!request||strlen(source)>200000||strlen(request)>12000000)return NULL;
 pthread_mutex_lock(&gate);char *out=NULL;
 if(!session_used521 && initialize(home)){
   /* Official backend mutates process-global Python state. Do not reuse
    * this interpreter after an attempted session, even on startup failure. */
   if(session)session_used521=1;
   PyGILState_STATE gil=PyGILState_Ensure();
   PyObject *globals=PyDict_New(),*exec=NULL,*arg=NULL,*result=NULL;
   if(globals&&PyDict_SetItemString(globals,"__builtins__",PyEval_GetBuiltins())==0){
      exec=PyRun_String(source,Py_file_input,globals,globals);
      if(exec){PyObject *fn=PyDict_GetItemString(globals,"dispatch");arg=PyUnicode_FromString(request);
         if(fn&&PyCallable_Check(fn)&&arg)result=PyObject_CallOneArg(fn,arg);
         if(result&&PyUnicode_Check(result)){const char *s=PyUnicode_AsUTF8(result);if(s&&strlen(s)<5242880)out=strdup(s);}
      }
   }
   if(PyErr_Occurred())PyErr_Print();
   Py_XDECREF(result);Py_XDECREF(arg);Py_XDECREF(exec);Py_XDECREF(globals);PyErr_Clear();PyGILState_Release(gil);
 }
 pthread_mutex_unlock(&gate);return out;
}

EXPORT char *avs_python_compile_graph(const char *home,const char *source,const char *request){return run_graph(home,source,request,0);}
EXPORT char *avs_python_run_session521(const char *home,const char *source,const char *request){return run_graph(home,source,request,1);}
