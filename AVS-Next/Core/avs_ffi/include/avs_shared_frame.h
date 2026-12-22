#ifndef AVS_SHARED_FRAME_H
#define AVS_SHARED_FRAME_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
/* ABI v1 additive; Windows/Linux/Android only. Worker thread, serialize calls
 * on each owner. The pointer is opaque; release exactly once. Returned handle
 * is borrowed until close. Duplicate Linux fd before import, acquire AHB ref
 * if retained, or open/retain D3D resource before close. Finish receiver GPU
 * use before releasing its own imported resource. Do not close borrowed handle.
 * UINTPTR_MAX = invalid, fd 0 is valid. Reply/error JSON uses avs_next_free. */
typedef struct AvsSharedFrame AvsSharedFrame;
AvsSharedFrame *avs_next_gpu_shared_open(const char *request, char **error);
char *avs_next_gpu_shared_info(const AvsSharedFrame *frame);
uintptr_t avs_next_gpu_shared_native_handle(const AvsSharedFrame *frame);
void avs_next_gpu_shared_close(AvsSharedFrame *frame);
#ifdef __cplusplus
}
#endif
#endif
