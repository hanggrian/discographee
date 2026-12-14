#include "discographee/core.h"

#include "common.h"

#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>

static _Thread_local char dc_error_buffer[512];

void dc_set_error(const char *format, ...) {
    va_list args;
    va_start(args, format);
    vsnprintf(dc_error_buffer, sizeof dc_error_buffer, format, args);
    va_end(args);
}

const char *dc_last_error(void) {
    return dc_error_buffer;
}

void dc_free(char *ptr) {
    free(ptr);
}
