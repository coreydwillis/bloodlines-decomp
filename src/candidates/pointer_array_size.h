#ifndef BLOODLINE_POINTER_ARRAY_SIZE_H
#define BLOODLINE_POINTER_ARRAY_SIZE_H

#include <stdint.h>
#include <stddef.h>

/* A 32-bit view matching fields read by the Polish target's array helpers. */
typedef struct bloodline_pointer_array32_view {
    uint32_t reserved;
    uint32_t begin_address;
    uint32_t end_address;
    uint32_t allocation_end_address;
} bloodline_pointer_array32_view;

_Static_assert(offsetof(bloodline_pointer_array32_view, begin_address) == 4,
    "begin address must match target offset +4");
_Static_assert(offsetof(bloodline_pointer_array32_view, end_address) == 8,
    "end address must match target offset +8");
_Static_assert(offsetof(bloodline_pointer_array32_view, allocation_end_address) == 12,
    "allocation-end address must match target offset +0xC");

/* Candidate behavior for Polish 0x004020F0. This is not recovered source. */
uint32_t bloodline_pointer_array_size_candidate(
    const bloodline_pointer_array32_view *array);

/* Candidate behavior for Polish 0x004020D0. This is not recovered source. */
uint32_t bloodline_pointer_array_begin_candidate(
    const bloodline_pointer_array32_view *array);

#endif
