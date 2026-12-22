#ifndef AVS_OPENUTAU311_H
#define AVS_OPENUTAU311_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
/* Native host must supply these symbols. Source preparation does not do so.
 * Requests are UTF-8 JSON; caller owns all buffers. Response cap >= 256 KiB.
 * Return exact positive byte count or negative: -1 arguments, -2 failure,
 * -3 cancelled. Error buffer is NUL-terminated UTF-8 (may be truncated).
 * Call is synchronous, run on worker thread. Cancel is advisory. */
int32_t avs_openutau311_abi(void);
int32_t avs_openutau311_call(const void *request, int32_t request_length,
                           void *response, int32_t response_capacity,
                           void *error, int32_t error_capacity);
void avs_openutau311_cancel(void);
#ifdef __cplusplus
}
#endif
#endif
