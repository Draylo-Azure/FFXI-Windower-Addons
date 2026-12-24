#pragma once
#include <stdlib.h>
#ifdef _WIN32
#include <malloc.h>
static inline void* AllocateAlignedMemory(size_t s, size_t a) { return _aligned_malloc(s, a); }
static inline void FreeAlignedMemory(void* p) { _aligned_free(p); }
#else
static inline void* AllocateAlignedMemory(size_t s, size_t a) { return aligned_alloc(a, (s + a - 1) / a * a); }
static inline void FreeAlignedMemory(void* p) { free(p); }
#endif
