/* Native fixture for the upstream synchronous nt_devices callback ABI.
 * No physical camera, SDL or model inference is implemented here. */
#include <stdint.h>
#include <stdbool.h>
#include <stdio.h>
#include <string.h>
static int refs,mode,calls;
void SDL_SetMainReady(void){}
bool SDL_InitSubSystem(uint32_t flags){if(flags!=0x14000)return false;++refs;return true;}
void SDL_QuitSubSystem(uint32_t flags){if(flags==0x14000)--refs;}
void fixture_mode(int value){mode=value;}
int fixture_refs(void){return refs;}
int fixture_calls(void){return calls;}
int nt_devices(void(*callback)(int,const char*,void*),void* context,char* error,int size){
    ++calls;
    if(refs!=1||mode==2){snprintf(error,(size_t)size,"fixture enumeration failure");return 0;}
    if(mode==1)return 1;
    char name[128]="USB Camera";
    callback(1,name,context);
    strcpy(name,"Integrated Camera");callback(mode==3?1:0,name,context);
    memset(name,0,sizeof name); /* pointers are borrowed only for the callback */
    return 1;
}
