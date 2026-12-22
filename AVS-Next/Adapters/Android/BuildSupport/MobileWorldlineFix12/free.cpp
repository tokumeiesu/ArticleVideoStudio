// Match the allocator and request layout in the pinned pointer-returning ABI.
#include <cstddef>
#include "worldline/worldline.h"
#include "world/codec.h"
static_assert(sizeof(SynthRequest) == 144);
static_assert(offsetof(SynthRequest, sample) == 8);
static_assert(offsetof(SynthRequest, frq) == 24);
static_assert(offsetof(SynthRequest, con_vel) == 40);
static_assert(offsetof(SynthRequest, pitch_bend) == 112);
static_assert(offsetof(SynthRequest, flag_Mv) == 140);
extern "C" __attribute__((visibility("default"))) void AvsMobFreeDouble(double* p) { delete[] p; }
extern "C" __attribute__((visibility("default"))) void AvsMobFreeFloat(float* p) { delete[] p; }
extern "C" __attribute__((visibility("default"))) int AvsMobBapSize(int fs) { return GetNumberOfAperiodicities(fs); }
