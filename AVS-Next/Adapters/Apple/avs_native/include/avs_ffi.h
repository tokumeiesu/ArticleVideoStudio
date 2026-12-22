#ifndef AVS_FFI_H
#define AVS_FFI_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
uint32_t avs_next_abi_version(void);
void* avs_next_open(void);
void avs_next_close(void* engine);
char* avs_next_call(void* engine, const char* request);
void avs_next_free(char* reply);
/* Native PhotoCraft brush: straight RGBA8; mask may be NULL (or width*height Gray8 bytes).
 * length = width*height*4 for base and out. Free the JSON reply with avs_next_free. */
char* avs_next_photocraft_advanced935(const char*, uint32_t, uint32_t, const uint8_t*, const uint8_t*, uint8_t*, uint32_t);
char* avs_next_photocraft_presets934(void);
char* avs_next_photocraft_paint934(const char* request, uint32_t width, uint32_t height, const uint8_t* base, const uint8_t* mask, uint8_t* out, uint32_t length);
/* Additive v1 PCM snapshot. Open off audio callback; error JSON freed with avs_next_free.
 * Caller serializes engine during open and each session during pull/close.
 * out must hold frames*2 aligned float samples, frames in 1..4096. 48kHz stereo.
 * Return frames delivered (0=end), -1 invalid argument, -2 failure; short blocks zero padded.
 * Close after consumer stops. Snapshot independent from subsequent edits. */
void* avs_next_pcm_open(const void* engine, int64_t start, int64_t duration, char** error);
void* avs_next_pcm_open_repeat(const void* engine, int64_t start, int64_t end, char** error);
int32_t avs_next_pcm_pull(void* session, float* out, uint32_t frames);
/* External lane preview, non-repeat only; finish in-place with exact prepared count.
 * No other pull or mixer update between prepare and finish. Close on processor failure. */
int32_t avs_next_pcm_prepare_lane(void* session, const char* lane_id, float* out, uint32_t frames);
int32_t avs_next_pcm_stage_lane(void* session, const float* wet, uint32_t frames);
int32_t avs_next_pcm_finish_lane(void* session, float* io, uint32_t frames);
/* Staged buses: select before first ordinary pull, non-repeat. Stage lane blocks
 * first if needed. begin returns frames, prepare returns RETURN 1..32 / BUS
 * 33..64 (0=all stages committed), commit/finish return exact frame count.
 * No ordinary pull/mix update until finished; close on processing failure. */
int32_t avs_next_pcm_begin_bus(void* session, uint32_t frames);
int32_t avs_next_pcm_prepare_bus(void* session, float* out, uint32_t frames);
int32_t avs_next_pcm_commit_bus(void* session, uint32_t id, const float* wet, uint32_t frames);
int32_t avs_next_pcm_finish_bus(void* session, float* out, uint32_t frames);
void avs_next_pcm_close(void* session);
/* JSON controls and meters: worker thread, serial with pull; free replies using avs_next_free. */
char* avs_next_pcm_mix(void* session, const char* settings_json);
char* avs_next_pcm_meters(const void* session);
/* GPU still frame; caller owns width*height*4 bytes; free reply. */
char* avs_next_gpu_frame(const char* request, uint8_t* out, uint32_t capacity);
/* Private initialized output; discard all bytes unless reply ok=true. */
uint64_t avs_next_capture_open(const char* id);
int32_t avs_next_capture_push(const char* id, uint64_t token, uint64_t pts_us, const uint8_t* rgba, uint32_t len);
int32_t avs_next_capture_push_pcm(const char* id, uint64_t token, uint64_t pts_us, const uint8_t* pcm, uint32_t len);
void avs_next_capture_close(const char* id, uint64_t token);
/* Immutable process-local straight RGBA8 768x432; release after use. */
uint64_t avs_next_puppet_raster_insert(const uint8_t* rgba, uint32_t len);
uint64_t avs_next_puppet_raster_insert_sized(const uint8_t* rgba, uint32_t len, uint32_t width, uint32_t height);
void avs_next_puppet_raster_release(uint64_t token);
uint64_t avs_next_puppet_mesh_texture653(const uint8_t* rgba, uint32_t len, uint32_t width, uint32_t height);
uint64_t avs_next_puppet_mesh_frame653(const uint8_t* json, uint32_t len);
uint64_t avs_next_puppet_mesh_frame656(const uint8_t* bytes, uint32_t len);
uint64_t avs_next_puppet_mesh_frame657(const uint8_t* bytes, uint32_t len);
uint64_t avs_next_puppet_mesh_topology658(const uint8_t* bytes, uint32_t len);
uint64_t avs_next_puppet_mesh_dynamic658(const uint8_t* bytes, uint32_t len);
uint64_t avs_next_puppet_mesh_affine659(const uint8_t* bytes, uint32_t len);
int32_t avs_next_depth_skin672(const float* points, uint32_t n, const float* sources, uint32_t m, uint32_t k, uint32_t linear, float* out);
int32_t avs_next_physics_batch639(const float* input, uint32_t count, const uint32_t* flags, float* out);
/* Persistent Connected Physics state; flags[2..4] are a nonzero u32 token in two u16 words; output is four floats per driver. */
int32_t avs_next_physics_batch742(const float* input, uint32_t count, const uint32_t* flags, float* out);
int32_t avs_next_path_physics_batch740(const float* input, uint32_t count, float* out);
int32_t avs_next_path_physics_batch741(const float* input, uint32_t count, float* out);
int32_t avs_next_inp2_bc7_decode(const uint8_t* data, uint32_t len, uint32_t width, uint32_t height, uint8_t* out, uint32_t capacity);
void avs_next_puppet_mesh_release653(uint64_t token);
char* avs_next_gpu_frame_private(const char* request, uint8_t* out, uint32_t capacity);
void avs_next_gpu_release(void);
/* Apple only: list/start/poll/stop/cancel (0..4); free JSON with avs_next_free. */
#if defined(__APPLE__)
char* avs_next_apple_midi(int32_t op, uint32_t source);
#endif
#ifdef __cplusplus
}
#endif
#endif
