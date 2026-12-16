#include "../Transport/ELM.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <string.h>

// Every two-chunk split of a simulated adapter response must decode identically.
static void sample(uint32_t req,const char *cmd,const char *reply,double expected) {
    size_t n=strlen(reply);
    for(size_t split=0;split<=n;split++) {
        ElmFrame frame={0};
        const uint8_t *bytes=(const uint8_t *)reply;
        elm_feed(&frame,bytes,split);
        assert(elm_feed(&frame,bytes+split,n-split)==1);
        DPFResult r=dpf_decode(req,elm_payload(&frame,cmd));
        assert(r.valid && fabs(r.first-expected)<0.00001);
    }
}
int main(void) {
    sample(0x221ABD,"221ABD","221ABD\r62 1A BD 10 00 00 00\r>",268435456.0*0.00000011921);
    sample(0x221ABF,"221ABF","621ABF2800\r>",80);
    sample(0x221AC1,"221AC1","621AC101F4\r>",5);
    sample(0x221AC9,"221AC9","621AC902\r>",2);
    sample(0x22179C,"22179C","7F 22 78\r62 17 9C 0E 2F\r>",90);
    sample(0x22115E,"22115E","62115E00002094\r>",139);
    sample(0x222609,"222609","62260904A3\r>",11.87);
    assert(!dpf_decode(0x221ABD,"621ABDFFFF").valid);
    assert(!dpf_decode(0x221ABD,"621ABDFFFFFFFF").valid);
    assert(!dpf_decode(0x22179C,"62179C0000").valid);
    assert(!dpf_decode(0x221ABF,"621ABF0000").valid);
    assert(!dpf_decode(0x221AC1,"621AC9FFFF").valid);
    assert(!dpf_decode(0x221AC9,"621AC9FF").valid);
    assert(!dpf_decode(0x22115E,"62115EFFFFFFFF").valid);
    puts("Additional channel and split-frame tests OK");
}
