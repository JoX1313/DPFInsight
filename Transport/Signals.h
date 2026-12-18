#ifndef DPF_SIGNALS_H
#define DPF_SIGNALS_H
#include <stdint.h>
typedef struct {
    int valid;
    double first, second;
    int mask;
    int meanMinutes, meanKm;
} DPFResult;
// request = 0x01xx or 0x22xxxx. Accept CAF1, headers off, with or without spaces.
DPFResult dpf_decode(uint32_t request, const char *response);
int dpf_data_length(uint32_t request, const char *response);
int dpf_identity(uint32_t request, const char *response, char *out, int capacity);
int dpf_transition(int ecu, int tracking, int hotDecline, int reset, int interruptionsIncreased, int cool, int gap);
int dpf_uds(const char *s, uint8_t *out, int capacity);
int dpf_codes(uint32_t req, const char *s, uint16_t *codes, int capacity);
#endif
