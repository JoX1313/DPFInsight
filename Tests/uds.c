#include "../Transport/Signals.h"
#include <assert.h>
#include <stdio.h>
int main(void){
 uint8_t out[64];
 assert(dpf_uds("59 02 FF",out,64)==3);
 assert(dpf_uds("5902FF20020009",out,64)==7 && out[3]==0x20 && out[6]==9);
 assert(dpf_uds("00B 0: 59 02 FF 20 02 00 1: 09 04 01 00 08 55 55",out,64)==11);
 assert(dpf_uds("59 02 FF 20",out,64)<0);
 assert(dpf_uds("7F 19 31",out,64)<0);
 assert(dpf_uds("59 02 00",out,64)<0);
 assert(dpf_uds("59 02 50",out,64)<0);
 assert(dpf_uds("59 02 FF",out,2)<0);
 puts("UDS checks passed");
}
