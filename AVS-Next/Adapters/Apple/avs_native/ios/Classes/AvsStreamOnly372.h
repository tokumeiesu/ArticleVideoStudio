#ifndef AVS_STREAM_ONLY372_H
#define AVS_STREAM_ONLY372_H
/* The publication worker owns network I/O. No file implies that a failed
 * or detached publication is fatal; completion requires drained EOS. */
static inline int avs372_input_ready(int phase) { return phase == 1; }
static inline int avs372_finish_state(int phase, int finishing) {
    if (phase < 0) return -1;
    if (phase == 2) return finishing ? 1 : -1;
    if (phase == 0 || phase == 1) return 0;
    return -1;
}
#endif
