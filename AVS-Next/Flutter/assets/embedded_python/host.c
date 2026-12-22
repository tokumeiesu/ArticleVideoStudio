/* Isolated per-job host using the existing validation C ABI. No script path from caller. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "sources.h"
extern char *avs_python_compile_graph(const char *, const char *, const char *);
extern void avs_python_free(char *);
int main(int argc,char **argv){
 if(argc!=3)return 2;
 const char *source=!strcmp(argv[2],"probe")?probe_source:!strcmp(argv[2],"compile")?workflow_source:(!strcmp(argv[2],"dependencies")||!strcmp(argv[2],"execution"))?dependency_source:NULL;
 if(!source)return 2;
 const size_t cap=12000000;char *request=malloc(cap+1);if(!request)return 3;
 size_t n=fread(request,1,cap,stdin);if(ferror(stdin)||fgetc(stdin)!=EOF||memchr(request,0,n)){free(request);return 4;}request[n]=0;
 char *out=avs_python_compile_graph(argv[1],source,request);free(request);if(!out)return 5;
 puts(out);avs_python_free(out);return 0;
}
