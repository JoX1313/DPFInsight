#include "Signals.h"
#ifndef DPF_ELM_H
#define DPF_ELM_H
#include <stdint.h>
#include <stddef.h>
// Portable framing shared by BLE and TCP. 0 = partial, 1 = complete,
// -1 = malformed/oversize, -2 = adapter error, -3 = multiple replies.
typedef struct { char bytes[2049]; size_t count; int result; } ElmFrame;
int elm_feed(ElmFrame *f, const uint8_t *bytes, size_t count);
const char *elm_error_label(const ElmFrame *f);
const char *elm_payload(ElmFrame *f, const char *echo);
#endif
