/* Port of AndroidSpeechAdapterE10d / StudioAppleVoice342, fixed CORE 0.16.4.
 * ABI declarations match the legacy bindings and official 0.16.4 header.
 * One model session at a time. ONNX Runtime is a library-owned singleton. */
#include <stdint.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdlib.h>
#include <string.h>
#include <stdatomic.h>
#if defined(__ANDROID__) || defined(__APPLE__)
#include <sys/stat.h>
#endif
#ifdef __ANDROID__
#include <stdio.h>
#endif
#if defined(__APPLE__) && defined(AVS_VOICE_LINKED_ORT)
#include <os/proc.h>
#endif
#define API __attribute__((visibility("default")))
typedef struct {const char *filename;} OrtOptions;
typedef struct {int32_t mode;uint16_t threads;} InitOptions;
typedef struct {bool upspeak;} SynthesisOptions;
extern const char *voicevox_get_version(void);
#ifdef AVS_VOICE_LINKED_ORT
extern int32_t voicevox_onnxruntime_init_once(const void **);
#else
extern int32_t voicevox_onnxruntime_load_once(OrtOptions,const void **);
#endif
extern int32_t voicevox_open_jtalk_rc_new(const char *,void **);
extern void voicevox_open_jtalk_rc_delete(void *);
extern int32_t voicevox_synthesizer_new(const void *,const void *,InitOptions,void **);
extern void voicevox_synthesizer_delete(void *);
extern int32_t voicevox_voice_model_file_open(const char *,void **);
extern void voicevox_voice_model_file_delete(void *);
extern int32_t voicevox_synthesizer_load_voice_model(const void *,const void *);
extern char *voicevox_voice_model_file_create_metas_json(const void *);
extern int32_t voicevox_synthesizer_create_audio_query(const void *,const char *,uint32_t,char **);
extern int32_t voicevox_synthesizer_synthesis(const void *,const char *,uint32_t,SynthesisOptions,uintptr_t *,uint8_t **);
extern void voicevox_json_free(char *);
extern void voicevox_wav_free(uint8_t *);
static atomic_flag busy=ATOMIC_FLAG_INIT;

typedef struct {void *jtalk,*synth,*model;} Session;
API int avs_voice275_abi(void){const char *v=voicevox_get_version();return v&&strcmp(v,"0.16.4")==0?275:0;}
API void avs_voice275_close(Session *s){if(!s)return;if(s->synth)voicevox_synthesizer_delete(s->synth);if(s->model)voicevox_voice_model_file_delete(s->model);if(s->jtalk)voicevox_open_jtalk_rc_delete(s->jtalk);free(s);atomic_flag_clear(&busy);}
API int avs_voice275_open(const char *dict,const char *model,int synth,Session **out){
 if(!out||!dict||!model||!dict[0]||!model[0]||(synth!=0&&synth!=1))return -1;
 *out=NULL;if(avs_voice275_abi()!=275)return -2;if(atomic_flag_test_and_set(&busy))return -3;
 Session *s=calloc(1,sizeof(*s));if(!s){atomic_flag_clear(&busy);return -4;}
 int rc=voicevox_voice_model_file_open(model,&s->model);if(rc||!s->model)goto fail;
 if(synth){const void *ort=NULL;
#ifdef AVS_VOICE_LINKED_ORT
 rc=voicevox_onnxruntime_init_once(&ort);
#else
 rc=voicevox_onnxruntime_load_once((OrtOptions){"libvoicevox_onnxruntime.so"},&ort);
#endif
 if(rc||!ort)goto fail;
 rc=voicevox_open_jtalk_rc_new(dict,&s->jtalk);if(rc||!s->jtalk)goto fail;
 rc=voicevox_synthesizer_new(ort,s->jtalk,(InitOptions){1,4},&s->synth);if(rc||!s->synth)goto fail;
 rc=voicevox_synthesizer_load_voice_model(s->synth,s->model);if(rc)goto fail;}
 *out=s;return 0;
 fail:avs_voice275_close(s);return rc?rc:-5;
}
API char *avs_voice275_metas(Session *s){return s&&s->model?voicevox_voice_model_file_create_metas_json(s->model):NULL;}
API void avs_voice275_json_free(char *p){if(p)voicevox_json_free(p);}
API void avs_voice275_wav_free(uint8_t *p){if(p)voicevox_wav_free(p);}
API int avs_voice275_query(Session *s,const char *text,uint32_t style,char **out){if(!s||!s->synth||!text||!out||!text[0]||strlen(text)>1600)return -1;*out=NULL;return voicevox_synthesizer_create_audio_query(s->synth,text,style,out);}
API int avs_voice275_synth(Session *s,const char *query,uint32_t style,uintptr_t *len,uint8_t **wav){
 if(!s||!s->synth||!query||!len||!wav||strlen(query)>1048576)return -1;
 *len=0;*wav=NULL;
 int rc=voicevox_synthesizer_synthesis(s->synth,query,style,(SynthesisOptions){true},len,wav);
 if(rc||!*wav||*len<44||*len>32*1024*1024||memcmp(*wav,"RIFF",4)||memcmp(*wav+8,"WAVE",4)){if(*wav)voicevox_wav_free(*wav);*wav=NULL;*len=0;return rc?rc:-6;}return 0;
}
