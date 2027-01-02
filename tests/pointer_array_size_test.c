#include "../src/candidates/pointer_array_size.h"

#include <assert.h>

int main(void)
{
    bloodline_pointer_array32_view array = {0, 0, 0, 0};

    assert(bloodline_pointer_array_begin_candidate(&array) == 0);
    assert(bloodline_pointer_array_size_candidate(&array) == 0);

    array.begin_address = 0x12345678;
    assert(bloodline_pointer_array_begin_candidate(&array) == 0x12345678);

    array.begin_address = 0;
    array.end_address = 0x2000;
    assert(bloodline_pointer_array_size_candidate(&array) == 0);

    array.begin_address = 0x1000;
    array.end_address = 0x1010;
    array.allocation_end_address = 0x1020;
    assert(bloodline_pointer_array_size_candidate(&array) == 4);

    array.end_address = array.begin_address;
    assert(bloodline_pointer_array_size_candidate(&array) == 0);

    array.begin_address = 0x1000;
    array.end_address = 0x1011;
    assert(bloodline_pointer_array_size_candidate(&array) == 4);

    return 0;
}
