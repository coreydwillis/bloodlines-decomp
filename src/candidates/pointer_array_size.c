#include "pointer_array_size.h"

uint32_t bloodline_pointer_array_size_candidate(
    const bloodline_pointer_array32_view *array)
{
    if (array->begin_address == 0) {
        return 0;
    }

    return (array->end_address - array->begin_address) / sizeof(uint32_t);
}

uint32_t bloodline_pointer_array_begin_candidate(
    const bloodline_pointer_array32_view *array)
{
    return array->begin_address;
}
