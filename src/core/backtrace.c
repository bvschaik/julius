#include "backtrace.h"

#ifdef HAVE_BACKTRACE

#include "core/log.h"

#include <execinfo.h>

void backtrace_print(void)
{
    void *array[100];
    int size = backtrace(array, 100);

    char **stack = backtrace_symbols(array, size);

    for (int i = 0; i < size; i++) {
        log_info("", stack[i], 0);
    }
}

#else
void backtrace_print(void) {}
#endif
